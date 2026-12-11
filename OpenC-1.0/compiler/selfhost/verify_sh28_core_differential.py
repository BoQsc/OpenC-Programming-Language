"""Bounded SH-28 same-binary native CLI / typed-IR differential matrix gate.

Reuses every NATIVE_PLAN/MANIFEST entry. No required source is silently filtered.
Only a main-result trailer is added to executable scripts; declarations and main
bodies remain intact. Multi-module inputs are NOT flattened into a new language.
Raw child output, source hashes, effects, adapter limitations and unknowns are
retained in report.json. A partial selection is always identified as partial.
"""
from __future__ import annotations

import argparse
import base64
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / "conformance/fixtures"
DATA = ROOT / "tests/sh28_core_differential"
MAIN = re.compile(rb"\b(i32|void)\s+main\s*\(\s*\)\s*\{")
DIAGNOSTIC = re.compile(rb"(?m)^error\[((?:SH28|OPENC)-[A-Z0-9-]+)\][^\r\n]*(?:\r?\n)?")
WARNING = re.compile(rb"(?m)^warning\[(OPENC-[A-Z0-9-]+)\][^\r\n]*(?:\r?\n)?")
SOURCE_EXCERPT = rb"  \| [^\r\n]*\r?\n  \| [ \t]*\^~*(?: phase=\d+)?(?:\r?\n|$)"
SOURCE_POSITION = rb" byte=\d+ length=\d+ line=\d+ column=\d+"
CELL_LOCATION = rb"[^\r\n]+:\d+:\d+: source=0 cell=true" + SOURCE_POSITION + rb"(?:\r?\n|$)"
HELP_LOCATION = (rb"help: [^\r\n]* source=\d+(?: (?:cell|generated)=true)?" + SOURCE_POSITION +
                 rb"(?: path=[^\r\n]+)?(?:\r?\n|$)|help: [^\r\n]*\r?\n" + CELL_LOCATION)
CALL_LOCATION = (rb"called from source=\d+(?: (?:cell|generated)=true)?" + SOURCE_POSITION +
                 rb"(?: path=[^\r\n]+)?(?:\r?\n|$)|called from\r?\n" + CELL_LOCATION)
DIAGNOSTIC_HEADER = re.compile(rb"(?m)^(?:error\[(?:SH28|OPENC)-[A-Z0-9-]+\]|warning\[OPENC-[A-Z0-9-]+\])[^\r\n]*(?:\r?\n|$)")
HEADER_LOCATION = re.compile(rb"\bsource=\d+(?: (?:cell|generated)=true)?" + SOURCE_POSITION)
BUILD_ERRORS = (b"ACCEPTANCE_ERROR", b"SEMANTIC_ERROR", b"OPENC-BACKEND-SYNTAX", b"PARSE_ERROR", b"LEX_ERROR", b"ERROR ")
DIAGNOSTIC_PHASES = {item["rule"]: item["phase"] for item in json.loads(
    (ROOT / "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json").read_text())["rules"]}
RAW_DIRECTORY = None
RAW_LOCK = threading.Lock()


def diagnostic_phase(rule, producer=None):
    if rule in DIAGNOSTIC_PHASES:
        return DIAGNOSTIC_PHASES[rule]
    for family, phase in (("LEX", "lexical"), ("SYNTAX", "syntax"), ("SOURCE", "source"), ("MODULE", "name")):
        if rule.startswith("OPENC-" + family + "-"):
            return phase
    if producer == "parser":
        return "syntax"
    return "unknown"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def write_json(path, value):
    """Stream complete evidence and atomically retain the last checkpoint."""
    temporary = path.with_name(path.name + ".tmp")
    try:
        with temporary.open("w", encoding="utf-8") as stream:
            json.dump(value, stream, indent=2)
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def artifact(path):
    data = path.read_bytes()
    return {"path": str(path), "bytes": len(data), "sha256": sha(data)}


def raw(data):
    if RAW_DIRECTORY is not None and len(data) >= 4096:
        return store_raw(data, RAW_DIRECTORY)
    return {"text": data.decode("utf-8", "replace"), "base64": base64.b64encode(data).decode()}


def store_raw(data, directory):
    directory.mkdir(parents=True, exist_ok=True)
    digest = sha(data)
    path = directory/(digest+'.bin')
    with RAW_LOCK:
        if path.exists():
            if path.read_bytes() != data:
                raise ValueError('raw observation destination was modified')
        else:
            with path.open('xb') as stream:
                stream.write(data)
    return {'artifact': {'path': str(path), 'bytes': len(data), 'sha256': digest},
            'text_excerpt': data[:256].decode('utf-8', 'replace')}


def unraw(record, key):
    value = record[key]
    if 'base64' in value:
        return base64.b64decode(value['base64'])
    expected = value['artifact']
    data = Path(expected['path']).read_bytes()
    if len(data) != expected['bytes'] or sha(data) != expected['sha256']:
        raise ValueError('raw observation identity changed: '+expected['path'])
    return data


def spool_raw_observations(value, directory):
    if isinstance(value, dict):
        if 'base64' in value and 'text' in value:
            data = base64.b64decode(value['base64'], validate=True)
            if len(data) >= 4096:
                return store_raw(data, directory)
            return value
        for key in value:
            value[key] = spool_raw_observations(value[key], directory)
    elif isinstance(value, list):
        for index, item in enumerate(value):
            value[index] = spool_raw_observations(item, directory)
    return value


def raw_observations_intact(value):
    if isinstance(value, dict):
        if 'artifact' in value and 'text_excerpt' in value:
            try:
                unraw({'value': value}, 'value')
            except (OSError, ValueError):
                return False
        return all(raw_observations_intact(item) for item in value.values())
    if isinstance(value, list):
        return all(raw_observations_intact(item) for item in value)
    return True


def child(argv, cwd, timeout, stdin=b"", environment=None):
    """Kill the entire Windows process tree on timeout, retain partial output."""
    started = time.monotonic()
    argv = [str(x) for x in argv]
    options = {}
    if environment:
        options['env'] = dict(os.environ, **environment)
    if os.name == "nt":
        options["creationflags"] = subprocess.CREATE_NO_WINDOW
    try:
        p = subprocess.Popen(argv, cwd=cwd, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, **options)
    except OSError as error:
        return {"argv": argv, "cwd": str(cwd), "code": None, "timed_out": False,
                "launch_error": str(error), "stdout": raw(b""), "stderr": raw(b"")}
    timed_out = False
    try:
        out, err = p.communicate(stdin, timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        if os.name == "nt":
            try:
                subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"],
                               capture_output=True, timeout=5, creationflags=subprocess.CREATE_NO_WINDOW)
            except (OSError, subprocess.TimeoutExpired):
                pass
        p.kill()
        try:
            out, err = p.communicate(timeout=5)
        except subprocess.TimeoutExpired:
            # A detached descendant may hold a pipe; do not wait indefinitely.
            p.stdout.close(); p.stderr.close()
            out, err = b"", b"pipe remained open after process-tree termination"
    return {"argv": argv, "cwd": str(cwd), "code": p.returncode,
            "timed_out": timed_out, "seconds": round(time.monotonic() - started, 4),
            "stdout": raw(out), "stderr": raw(err)}


def broken(record):
    return record.get("timed_out") or record.get("launch_error") or record["code"] is None


def effects(directory):
    return {p.relative_to(directory).as_posix(): {"bytes": p.stat().st_size, "sha256": sha(p.read_bytes())}
            for p in sorted(directory.rglob("*")) if p.is_file()}


def script_phase(record):
    if broken(record):
        return "timeout-or-launch-error"
    diagnostics = DIAGNOSTIC.findall(unraw(record, "stderr"))
    codes = {code.decode() for code in diagnostics}
    codes.update(item.decode() for item in re.findall(rb"\brule=(OPENC-[A-Z0-9-]+)", unraw(record, "stderr")))
    if codes & {"SH28-SYNTAX", "SH28-MODULE-SYNTAX"}:
        phases = {diagnostic_phase(code, "parser") for code in codes if code.startswith("OPENC-")}
        return "semantic-rejection" if phases - {"source", "lexical", "syntax"} else "syntax-rejection"
    if codes & {"SH28-CHECK", "SH28-MODULE-CHECK"}:
        return "semantic-rejection"
    if "SH28-RUNTIME" in codes:
        return "runtime-fault"
    if "SH28-STEPS" in codes:
        return "step-budget"
    if codes and all(code.startswith("OPENC-") or code == "SH28-MODULE-CHECK" for code in codes):
        return "syntax-rejection" if any(code.startswith(("OPENC-SYNTAX-", "OPENC-LEX-", "OPENC-SOURCE-")) for code in codes) else "semantic-rejection"
    if codes:
        return "unsupported-or-infrastructure"
    if record["code"] == 70 and b"OpenC checked failure" in unraw(record, "stderr"):
        return "executor-checked-runtime-fault"
    if record["code"] in {70, 71} and b"OpenC target fault" in unraw(record, "stderr"):
        return "executor-target-fault"
    return "completed" if record["code"] == 0 else "process-failure"


def native_rejection_phase(record):
    combined = unraw(record, "stdout") + unraw(record, "stderr")
    if b"SEMANTIC_ERROR" in combined or b"ACCEPTANCE_ERROR" in combined or re.search(rb"ERROR \d+ (?:flow|type|ownership|unsafe|borrow) ", combined):
        return "semantic-rejection"
    if any(x in combined for x in (b"PARSE_ERROR", b"LEX_ERROR", b"SYNTAX_ERROR", b"SOURCE_ERROR")):
        return "syntax-rejection"
    return "unclassified-rejection"


def native_diagnostics(record):
    """Decode the native project/flow wire records without guessing rule IDs."""
    found = []
    output_lines = unraw(record, "stdout").splitlines()
    parser_observation = bool(output_lines and output_lines[0] == b"OPENC-PARSE-OBSERVATION 1")
    for line in (unraw(record, "stdout") + unraw(record, "stderr")).splitlines():
        fields = line.decode("utf-8", "replace").split()
        if len(fields) == 6 and fields[0] == "ACCEPTANCE_DETAIL":
            try:
                found.append(dict(kind="acceptance", category=fields[1], reason=fields[2],
                                  source=int(fields[3]), byte=int(fields[4]), length=int(fields[5])))
            except ValueError:
                pass
            continue
        if len(fields) == 4 and fields[0] == "ACCEPTANCE_ERROR":
            try:
                found.append(dict(kind="acceptance-count", category=fields[1], source=int(fields[2]), count=int(fields[3])))
            except ValueError:
                pass
            continue
        if len(fields) < 2 or fields[0] != "ERROR":
            continue
        try:
            if parser_observation and fields[1].startswith("OPENC-") and len(fields) == 6:
                rule, start, length, line_no, column = fields[1:]
                found.append(dict(rule=rule, byte=int(start), length=int(length), line=int(line_no),
                                  column=int(column), phase=diagnostic_phase(rule, "parser"),
                                  phase_basis="same-binary-parser-observation"))
            elif fields[1].startswith("OPENC-") and len(fields) >= 8:
                rule, module, source, start, length, line_no, column = fields[1:8]
                phase = diagnostic_phase(rule)
                found.append(dict(rule=rule, module=int(module), source=int(source), byte=int(start),
                                  length=int(length), line=int(line_no), column=int(column), phase=phase))
            elif len(fields) >= 8 and fields[3].startswith("OPENC-"):
                _, phase, rule, module, source, start, length = fields[1:8]
                found.append(dict(rule=rule, module=int(module), source=int(source), byte=int(start),
                                  length=int(length), phase=phase))
        except ValueError:
            continue
    return found


def locate_native_diagnostics(records, project_record, native_source, original_source):
    units = {}; source_units = {}
    for line in unraw(project_record, "stdout").splitlines():
        fields = line.split()
        if len(fields) == 4 and fields[0] == b"UNIT":
            try:
                unit_path = Path(bytes.fromhex(fields[3].decode()).decode()).resolve()
                units[(int(fields[1]), int(fields[2]))] = unit_path
                source_units[len(source_units)] = unit_path
            except (ValueError, UnicodeError):
                pass
    for item in records:
        origin = units.get((item.get("module"), item.get("source"))) if "module" in item else source_units.get(item.get("source"))
        if origin == native_source.resolve():
            origin = original_source.resolve()
        if origin and origin.is_file():
            item["source_key"] = origin.as_posix()
            if "byte" in item:
                logical = origin.read_bytes().removeprefix(b"\xef\xbb\xbf")
                before = logical[:item["byte"]].decode("utf-8", "replace")
                item.setdefault("line", before.count("\n") + 1)
                item.setdefault("column", len(before.rsplit("\n", 1)[-1]) + 1)
    return records


def script_diagnostics(record):
    found = []
    phases = {1: "name", 2: "type", 3: "flow", 4: "ownership", 5: "borrow", 6: "unsafe"}
    wire = unraw(record, "stderr")
    for match in DIAGNOSTIC.finditer(wire):
        rule = match[1].decode()
        parser_observation = rule == "SH28-MODULE-SYNTAX"
        details = match[0].decode("utf-8", "replace")
        after = match.end()
        help_location = re.compile(HELP_LOCATION).match(wire, after)
        if help_location and rule == "SH28-ACCEPTANCE":
            location = re.search(rb"source=\d+(?: (?:cell|generated)=true)?" + SOURCE_POSITION + rb"(?: path=[^\r\n]+)?", help_location[0])
            if location:
                details += " " + location[0].decode("utf-8", "replace")
            after = help_location.end()
        excerpt = re.compile(SOURCE_EXCERPT).match(wire, after)
        if excerpt and not re.search(r"\bphase=\d+", details):
            phase = re.search(rb"\^~* phase=(\d+)(?:\r?\n)?$", excerpt[0])
            if phase:
                details += " phase=" + phase[1].decode()
        if rule == "SH28-MODULE-SYNTAX":
            module_rule = re.search(r"\brule=(OPENC-[A-Z0-9-]+)", details)
            if not module_rule:
                continue
            item = {"rule": module_rule[1]}
            rule = module_rule[1]
            module_path = re.search(r"\]: (.*?) rule=", details)
            if module_path:
                item["path"] = module_path[1]
        elif rule == "SH28-ACCEPTANCE":
            detail = re.search(r"\bcategory=(\S+) reason=(\S+)", details)
            count = re.search(r"\]: (\S+) count=(\d+)", details)
            if detail:
                item = dict(kind="acceptance", category=detail[1], reason=detail[2])
            elif count:
                found.append(dict(kind="acceptance-count", category=count[1], count=int(count[2])))
                continue
            else:
                continue
        elif rule.startswith("OPENC-"):
            header = match[0].decode("utf-8", "replace").rstrip("\r\n")
            position = re.search(r" source=\d+(?: (?:cell|generated)=true)? byte=", header)
            carrier_text = header[:position.start()] if position else header
            carrier = re.search(r" \(([A-Za-z][A-Za-z0-9_-]*)/([A-Za-z][A-Za-z0-9_-]*)\)$", carrier_text)
            if rule == "OPENC-NAME-UNKNOWN-001" and carrier:
                item = dict(kind="acceptance", category=carrier[1], reason=carrier[2],
                            public_rule=rule, explicit_carrier=carrier[1] + "/" + carrier[2])
            else:
                item = {"rule": rule}
        else:
            continue
        item.update({key: int(value) for key, value in re.findall(
            r"\b(source|byte|length|line|column|phase)=(\d+)", details)})
        if "phase" in item:
            item["phase"] = phases.get(item["phase"], "unknown")
        elif "rule" in item:
            item["phase"] = diagnostic_phase(rule, "parser" if parser_observation else None)
            if parser_observation:
                item["phase_basis"] = "SH28-MODULE-SYNTAX-parser-protocol"
        item["generated"] = "generated=true" in details
        path = re.search(r"\bpath=(.*?)(?= (?:phase|source|byte|length|line|column)=|[\r\n]|$)", details)
        if path:
            item["path"] = path[1].strip()
        found.append(item)
    return found


def apply_parser_phase_evidence(records, parser_records):
    """Resolve an unknown phase only from the same actual source/rule/span.

    This interprets a parser protocol, never adds or renames a catalog rule.
    A spelling match alone is insufficient to identify the producer.
    """
    keys = ("rule", "source_key", "byte", "length", "line", "column")
    for item in records:
        if item.get("phase") == "unknown" and all(key in item for key in keys):
            evidence = next((candidate for candidate in parser_records
                if all(candidate.get(key) == item[key] for key in keys)), None)
            if evidence and evidence.get("phase_basis") == "same-binary-parser-observation":
                item["phase"] = evidence["phase"]
                item["phase_basis"] = evidence["phase_basis"]


def valid_warning_location(details):
    location = re.search(rb"\bsource=([^\r\n]+?) byte=(\d+) length=(\d+)(?= |[\r\n]|$)", details)
    if not location or not location[1].strip():
        return False
    try:
        location[1].decode("utf-8")
    except UnicodeDecodeError:
        return False
    start, length = int(location[2]), int(location[3])
    if start + length > 18446744073709551615:
        return False
    remaining = details[location.end():]
    if remaining.startswith((b" line=", b" column=")):
        coordinates = re.match(rb" line=([1-9]\d*) column=([1-9]\d*)(?= |[\r\n]|$)", remaining)
        if not coordinates:
            return False
    return True


def program_stderr(data):
    result = []
    cursor = 0
    for header in DIAGNOSTIC_HEADER.finditer(data):
        if header.start() < cursor:
            continue
        after = header.end()
        located = HEADER_LOCATION.search(header[0]) is not None
        continuation = re.compile(HELP_LOCATION).match(data, after) or re.compile(CELL_LOCATION).match(data, after)
        if continuation:
            after = continuation.end()
            located = True
        warning = header[0].startswith(b"warning[")
        if warning:
            located = valid_warning_location(header[0]) or bool(continuation and valid_warning_location(continuation[0]))
            if not located:
                continue
        prefix = data[cursor:header.start()]
        if warning and cursor == 0 and prefix in (b"\n", b"\r\n"):
            prefix = b""
        result.append(prefix)
        cursor = after
        if located:
            excerpt = re.compile(SOURCE_EXCERPT).match(data, cursor)
            if excerpt:
                cursor = excerpt.end()
        while True:
            call = re.compile(CALL_LOCATION).match(data, cursor)
            if not call:
                break
            cursor = call.end()
            excerpt = re.compile(SOURCE_EXCERPT).match(data, cursor)
            if excerpt:
                cursor = excerpt.end()
    result.append(data[cursor:])
    return b"".join(result)


def expected_warnings_only(data, allowed):
    return (DIAGNOSTIC.search(data) is None and
            all(match[1] in allowed for match in WARNING.finditer(data)) and
            not program_stderr(data).strip(b"\r\n"))


def warning_diagnostics(record, native_source, original_source, script_source):
    found = []
    for match in WARNING.finditer(unraw(record, "stderr")):
        details = match[0].decode("utf-8", "replace")
        item = {"rule": match[1].decode(), "phase": diagnostic_phase(match[1].decode())}
        item.update({key: int(value) for key, value in re.findall(
            r"\b(byte|length|line|column)=(\d+)", details)})
        path = re.search(r"\bpath=(.*?)(?= (?:phase|source|byte|length|line|column)=|[\r\n]|$)", details)
        if not path:
            path = re.search(r"\bsource=(.*?)(?= byte=)", details)
        origin = None
        if path and not path[1].isdigit():
            origin = Path(path[1]).resolve()
        elif re.search(r"\bsource=0\b", details):
            origin = script_source.resolve()
        if origin == native_source.resolve():
            origin = original_source.resolve()
        if origin and origin.is_file():
            item["source_key"] = origin.as_posix()
            before = origin.read_bytes().removeprefix(b"\xef\xbb\xbf")[:item.get("byte", 0)].decode("utf-8", "replace")
            item.setdefault("line", before.count("\n") + 1)
            item.setdefault("column", len(before.rsplit("\n", 1)[-1]) + 1)
        item["generated"] = "generated=true" in details
        found.append(item)
    return found


def acceptance_count_group(item):
    # acceptance_validate_function adds sh28_reachable_block.errors to the
    # functions aggregate. Preserve the actual flow category/reason in spans;
    # this relationship describes only which aggregate owns that detail.
    if item.get("category") == "flow" and item.get("reason") == "OPENC-STMT-UNREACHABLE-001":
        return "functions"
    return item.get("category")


def compare_warnings(native, script, expected_rule=""):
    result = (diagnostic_comparison(native, script, expected_rule) if native or script else
              {"native": [], "script": [], "status": "pass", "gaps": []})
    if expected_rule and (not native or not script or not (
            result.get("native_primary_matches_contract") and result.get("script_primary_matches_contract"))):
        result["status"] = "fail"
        result["span_and_phase_parity"] = False
        result["gaps"].append("warning-primary-does-not-match-contract")
    return result


def diagnostic_comparison(native_records, script_records, expected_rule):
    """Keep contract identity and actual native/VM parity as separate evidence."""
    keys = ("source_key", "byte", "length", "line", "column")
    def spans(records):
        return [{key: item.get(key) for key in keys + (("rule", "phase") if "rule" in item else ("category", "reason"))}
                for item in records if "byte" in item and not item.get("generated")]
    native_spans, vm_spans = spans(native_records), spans(script_records)
    def unique(records):
        result = []
        for item in records:
            if item not in result:
                result.append(item)
        return result
    native_unique, vm_unique = unique(native_spans), unique(vm_spans)
    def counts(records):
        result = Counter()
        for item in records:
            if item.get("kind") == "acceptance-count":
                result[item["category"]] += item["count"]
        return dict(result)
    native_counts, vm_counts = counts(native_records), counts(script_records)
    complete_spans = bool(native_unique and vm_unique) and all(all(value is not None and value != "unknown" for value in item.values()) for item in native_unique + vm_unique)
    all_records_parity = complete_spans and native_unique == vm_unique
    primary_parser_error = bool(native_unique) and native_unique[0].get("phase") in {"source", "lexical", "syntax"}
    primary_parity = complete_spans and native_unique[0] == vm_unique[0]
    # OPENC-DIAG-PRIMARY-001 fixes the earliest causal parser identity. Parser
    # recovery cascades may differ; retain them, do not require equal recovery.
    span_parity = primary_parity if primary_parser_error else all_records_parity
    native_detail_counts = Counter(acceptance_count_group(item) for item in native_records if item.get("kind") == "acceptance")
    unlocated = [name for name, count in native_counts.items() if count > native_detail_counts[name]]
    generated_count = sum(bool(item.get("generated")) for item in script_records)
    exact = span_parity and not generated_count and not unlocated and (not vm_counts or native_counts == vm_counts)
    native_rules = [item["rule"] for item in native_records if "rule" in item]
    vm_rules = [item["rule"] for item in script_records if "rule" in item]
    native_rule = not expected_rule or bool(native_rules) and native_rules[0] == expected_rule
    vm_rule = not expected_rule or bool(vm_rules) and vm_rules[0] == expected_rule
    issues = []
    for label, records, aggregate in (("native", native_records, native_counts), ("script", script_records, vm_counts)):
        details = Counter(acceptance_count_group(item) for item in records if item.get("kind") == "acceptance" and "byte" in item)
        for category, count in aggregate.items():
            if count > details[category]:
                issues.append(label + ":missing-detail-spans:" + category)
        if not any("byte" in item for item in records):
            issues.append(label + ":no-located-records")
        if any("byte" in item and not item.get("source_key") for item in records):
            issues.append(label + ":unmapped-source")
        for rule in sorted({item["rule"] for item in records if "rule" in item and item.get("phase") == "unknown"}):
            issues.append(label + ":unknown-phase:" + rule)
    if generated_count:
        issues.append("script:generated-locations")
    if vm_counts and native_counts != vm_counts:
        issues.append("acceptance-category-counts-differ")
    if native_unique != vm_unique and not (primary_parser_error and primary_parity):
        issues.append("ordered-unique-wire-identities-or-spans-differ")
    return {"native": native_records, "script": script_records, "span_and_phase_parity": exact,
            "gaps": issues,
            "native_acceptance_counts": native_counts, "script_acceptance_counts": vm_counts,
            "native_categories_without_complete_spans": unlocated,
            "generated_diagnostic_count": generated_count,
            "primary_span_parity": primary_parity, "all_unique_records_parity": all_records_parity,
            "native_duplicate_span_count": len(native_spans) - len(native_unique),
            "script_duplicate_span_count": len(vm_spans) - len(vm_unique),
            "comparison_contract": "primary-parser-identity-and-span" if primary_parser_error else "ordered-unique-shared-details-and-spans",
            "native_primary_matches_contract": bool(native_rule), "script_primary_matches_contract": bool(vm_rule),
            "core_rule_identity": "direct-match" if native_rule and vm_rule else "not-directly-matched; native catalog adapter reported separately",
            "status": "pass" if exact else "unproven" if not native_spans else "fail"}


def module_cycle_comparison(canonical, native, script, adapter, content, expected_rule):
    """Normalize only the known import stub's whole-source cycle attribution.

    The VM attributes a cyclic module to every member source; the native CLI
    attributes it to the original import-bearing sources. The added import-only
    source is harness-owned, not a fixture. Keep raw parity and all records, and
    independently require unchanged original diagnostics against the canonical
    project. No other generated diagnostic may be normalized.
    """
    raw_comparison = diagnostic_comparison(native, script, expected_rule)
    adapter_key = adapter.resolve().as_posix()
    original_native = [item for item in native if item.get("source_key") != adapter_key]
    original_script = [item for item in script if item.get("source_key") != adapter_key]
    generated = {side: [item for item in records if item.get("source_key") == adapter_key]
                 for side, records in (("native", native), ("script", script))}
    required = dict(rule="OPENC-MODULE-CYCLE-001", phase="name", source_key=adapter_key,
                    byte=0, length=len(content), line=1, column=1)
    shape_valid = content == b"import system.io;\n" and all(
        all(item.get(key) == value for key, value in required.items())
        for records in generated.values() for item in records)
    canonical_comparison = diagnostic_comparison(canonical, original_native, expected_rule)
    original_comparison = diagnostic_comparison(original_native, original_script, expected_rule)
    normalization = {
        "contract": "import-only-generated-source-whole-module-cycle-attribution",
        "generated_source": artifact(adapter), "required_identity_and_span": required,
        "generated_records": generated, "generated_record_shape_valid": shape_valid,
        "canonical_original_comparison": canonical_comparison,
        "raw_comparison": raw_comparison,
        "status": "pass" if shape_valid and canonical_comparison["status"] == "pass" and
                  original_comparison["status"] == "pass" else "fail"}
    if normalization["status"] != "pass":
        raw_comparison["status"] = "fail"
        raw_comparison["span_and_phase_parity"] = False
        raw_comparison["gaps"].append("generated-cycle-normalization-not-proven")
        return raw_comparison, normalization
    original_comparison["comparison_contract"] = "original-fixture-parity-with-explicit-generated-cycle-normalization"
    return original_comparison, normalization


def ir_entry_evidence(ir):
    """Conservative static call graph; no claim that a branch actually ran.

    A library merely present in the IR cannot supply coverage for main. All
    overloads sharing an emitted name remain candidates, since call records do
    not identify an overload. Retain the full-module inventory separately.
    """
    functions = {}
    for module in ir["modules"]:
        for function in module["functions"]:
            functions.setdefault(function["name"], []).append(function)
    pending = [ir["entry_module"] + "." + ir["entry_function"]]
    reached = set(); calls = set(); opcodes = set()
    while pending:
        name = pending.pop()
        if name in reached or name not in functions:
            continue
        reached.add(name)
        for function in functions[name]:
            for block in function["blocks"]:
                for instruction in block["instructions"]:
                    opcodes.add(instruction["opcode"])
                    if instruction["opcode"] in {"call", "scope.register"}:
                        target = instruction["text"]
                        calls.add(target)
                        pending.append(target)
    return {"functions": sorted(reached), "calls": sorted(calls), "opcodes": sorted(opcodes),
            "dynamic_hits": "unknown", "overload_resolution": "all emitted functions with the same name are candidates"}


def inventory(source_directory=None):
    """Static operation inventory is not a claim of dynamically hit IR opcodes."""
    src = source_directory or ROOT / "compiler/selfhost/source"
    definitions = set()
    builtin_names = set()
    for path in src.glob("*.p"):
        if path.name.startswith("sh28_"):
            continue
        content = path.read_text()
        definitions.update(re.findall(r"\busize\s+(ir_op_\w+)\s*\(\)\s*\{", content))
        builtin_names.update(re.findall(r'"(system\.(?:io|text|memory|path|file|process)\.\w+)"', content))
    executor_paths = [p for p in src.glob("sh28_eval*.p") if p.name != "sh28_eval_compile.p"]
    executor = "\n".join(p.read_text() for p in executor_paths)
    referenced = set(re.findall(r"\b(ir_op_\w+)\s*\(", executor))
    hosted = {}
    signatures = {}
    aliases = {}
    for module in ("io", "text", "memory", "path", "file", "process"):
        path = ROOT / f"standard_library/system.{module}/source/{module}.p"
        names = sorted(set(re.findall(r"\bexport\s+(?:unsafe\s+)?\w+\s+(\w+)\s*\(", path.read_text())))
        hosted[module] = names
        signatures[module] = sorted(set(" ".join(s.split()) for s in re.findall(
            r"\bexport\s+(?:unsafe\s+)?\w+\s+\w+\s*\([^)]*\)", path.read_text())))
        aliases[module] = [{"alias": match[0], "declaration": " ".join(match[1].split()),
                            "evaluator_source_dispatch_candidate": '"' + match[0] + '"' in executor}
                           for match in re.findall(r'external\(c,\s*"([^"]+)"\)\s*([^;]+);', path.read_text())]
    opcode_source = (src / "ir_part1d.p").read_text()
    opcode_names = sorted(set(re.findall(r'if opcode == ir_op_\w+\(\) \{ return "([^"]+)";', opcode_source)) | {"target.fault"})
    return {"core_ir_definitions": sorted(definitions),
            "compiler_source_directory": str(src),
            "executor_static_references": sorted(referenced),
            "without_direct_executor_reference": sorted(definitions - referenced),
            "hosted_public_exports": hosted,
            "hosted_public_signatures": signatures,
            "hosted_runtime_aliases": aliases,
            "native_source_builtin_name_candidates": sorted(builtin_names),
            "evaluator_source_dispatch_name_candidates": sorted(set("system." + name for name in re.findall(r'"((?:io|text|memory|path|file|process)\.\w+)"', executor))),
            "opcode_names": opcode_names,
            "source_inventory_hashes": [artifact(p) for p in sorted(executor_paths)],
            "warning": "Static references do not establish executed opcode/branch coverage; dynamic IR tracing is unavailable."}


def load_cases():
    manifest = json.loads((FIXTURES / "MANIFEST.json").read_text())
    lines = (FIXTURES / "NATIVE_PLAN.tsv").read_text().splitlines()
    header = lines[0].split("\t")
    if header != ["openc.native_conformance_plan.v1", "1", str(manifest["fixture_count"])]:
        raise ValueError("native plan count/schema does not match manifest")
    entries = {entry["id"]: entry for entry in manifest["fixtures"]}
    cases = []
    for line in lines[1:]:
        fields = line.split("\t")
        if len(fields) != 9:
            raise ValueError("malformed native plan row")
        name, kind, expected, rule, project, sources, stdout_spec, stdout, auxiliary = fields
        entry = entries.pop(name)
        fixture_path = ROOT / entry["path"] / "fixture.json"
        fixture = json.loads(fixture_path.read_text())
        paths = [FIXTURES / s for s in sources.split("|") if s]
        cases.append({"id": name, "origin": "conformance", "kind": kind,
                      "expected": expected, "diagnostic_rule": rule,
                      "rules": entry["rules"], "sources": paths,
                      "project": FIXTURES / project if project else None,
                      "expected_stdout": stdout if stdout_spec == "1" else None,
                      "profile": fixture.get("expected", {}).get("profile", "standard"),
                      "canonical_mode": "runtime" if kind == "runtime" else "source-acceptance" if project else kind,
                      "fixture_sha256": sha(fixture_path.read_bytes()), "auxiliary": auxiliary})
    if entries or len(cases) != manifest["fixture_count"]:
        raise ValueError("native plan and manifest IDs differ")
    extra = json.loads((DATA / "cases.json").read_text())
    for case in extra["programs"]:
        cases.append({"origin": "supplement", "kind": "runtime", "diagnostic_rule": "", "profile": "standard",
                      "rules": [], "project": None, "expected_stdout": None, **case,
                      "sources": [DATA / case["source"]]})
    from verify_sh37_libraries import CASES, PREFIX
    for name, body, stdin, expected in CASES:
        if name in {'invalid-input', 'environment'}:
            continue
        cases.append({'origin': 'supplement', 'kind': 'runtime', 'diagnostic_rule': '', 'profile': 'standard',
                      'rules': [], 'project': None, 'expected_stdout': expected.decode('utf-8'),
                      'id': 'sh37/'+name, 'expected': 'accept', 'return': 0,
                      'stdin': stdin.decode('utf-8'), 'terminates_process': name == 'process-exit',
                      'required_libraries': True,
                      'sources': [DATA/('sh37_'+name+'.p')]})
    policies = json.loads((DATA / "policies.json").read_text())
    for case in cases:
        case["budget_policy"] = case["id"] in policies["native_timeout_vm_budget"]
        case["link_incomplete_fixture"] = case["id"] in policies["link_incomplete_canonical_fixtures"]
        if case["id"] in policies.get("expected_terminating_returns", {}):
            case["return"] = policies["expected_terminating_returns"][case["id"]]
    ids = [c["id"] for c in cases] + ["session/" + c["id"] for c in extra["sessions"]]
    if len(ids) != len(set(ids)):
        raise ValueError("duplicate matrix case IDs")
    return cases, extra["sessions"]


def run_case(case, args, work):
    row = {k: v for k, v in case.items() if k not in {"sources", "project"}}
    if case["kind"] in {"command", "record"}:
        row.update(status="not-a-program", reasons=["Native command/record evidence; no executable Core program. Still required by native conformance gate."])
        return row
    folder = work / re.sub(r"[^\w.-]", "__", case["id"])
    folder.mkdir()
    native_cwd = folder / "native-effects"; native_cwd.mkdir()
    script_cwd = folder / "script-effects"; script_cwd.mkdir()
    paths = case["sources"]
    row["sources"] = [artifact(p) for p in paths]
    payloads = [p.read_bytes() for p in paths]
    row["source_hosted_call_candidates"] = sorted(set("system." + name.decode() for data in payloads for name in re.findall(
        rb"\b(?:system\.)?((?:io|text|memory|path|file|process)\.\w+)\s*\(", data)))
    entry_indices = [i for i, data in enumerate(payloads) if MAIN.search(data)]
    row["multi_source"] = len(paths) != 1
    row["entry_depth"] = "full-main" if entry_indices else "declarations-only"
    frontend_only = case["expected"] in {"accept", "warning"} and (not entry_indices or case["link_incomplete_fixture"])
    row["frontend_only"] = frontend_only
    row["behavior_parity"] = False
    reasons = []
    # Keep module identity for native projects; never flatten module-local imports.
    native_source = folder / "native.p"
    native_source.write_bytes(payloads[0])
    has_main = bool(entry_indices)
    native_exe = folder / "native.exe"
    use_project = args.native_mode == "project" or len(paths) != 1 or case.get("profile", "standard") != "standard"
    if case["project"]:
        document = json.loads(case["project"].read_text())
        document["modules"] = {key: [(case["project"].parent / s).resolve().as_posix() for s in value]
                               for key, value in document["modules"].items()}
        if len(paths) == 1:
            document["modules"] = {"fixture.main": [native_source.as_posix()]}
    else:
        document = {"name": "sh28-differential", "edition": "OpenC 1.0", "profile": case.get("profile", "standard"),
                    "target": "windows-x86_64", "modules": {"fixture.main": [native_source.as_posix()]}}
    if case.get("required_libraries"):
        # Public API probes must execute real public wrappers. Use the same
        # binary's embedded module sources for IR observation and the VM's
        # adjacent manifest. Native file-CLI build still gets no project flag.
        row["explicit_embedded_public_modules"] = ["file", "io", "memory", "path", "process", "text"]
        for module in row["explicit_embedded_public_modules"]:
            document["modules"]["system." + module] = [f"@openc/standard_library/system.{module}/source/{module}.p"]
    project = folder / "native.project.json"
    row["native_project_profile"] = document.get("profile", "standard")
    project.write_text(json.dumps(document, indent=2))
    if use_project:
        command = [args.native, "build", "--project=" + str(project)]
    else:
        command = [args.native, "build", native_source]
    row["native_build_mode"] = "project" if use_project else "file-cli"
    build = child(command + ["--output=" + str(native_exe), "--no-cache"], folder, args.build_timeout)
    row["file_cli_build"] = build if not use_project else None
    if (not use_project and not args.no_project_fallback and case["expected"] != "reject" and not frontend_only
            and not broken(build) and build["code"] != 0):
        row["native_build_mode"] = "project-fallback-after-file-cli-failure"
        project.write_text(json.dumps(document, indent=2))
        build = child([args.native, "build", "--project=" + str(project),
                       "--output=" + str(native_exe), "--no-cache"], folder, args.build_timeout)
    row["native_build"] = build
    # Observe the real frontend IR. This is emitted/static coverage, never a
    # substitute for dynamic execution coverage inside the evaluator.
    observer = "--semantic-ir-native" if args.ir_observation_mode == "native-optimized" else "--semantic-ir"
    row["native_ir_observer"] = observer
    observed = child([args.native, observer, project], folder, args.build_timeout)
    row["native_ir_observation"] = observed
    row["native_ir_opcodes"] = []
    row["native_ir_calls"] = []
    row["native_ir_entry_candidates"] = {"functions": [], "calls": [], "opcodes": []}
    if observed["code"] == 0 and not broken(observed):
        try:
            ir = json.loads(unraw(observed, "stdout").split(b"\n", 1)[1])
            instructions = [i for m in ir["modules"] for f in m["functions"]
                            for b in f["blocks"] for i in b["instructions"]]
            row["native_ir_opcodes"] = sorted({i["opcode"] for i in instructions})
            row["native_ir_calls"] = sorted({i["text"] for i in instructions if i["opcode"] in {"call", "scope.register"}})
            row["native_ir_entry_candidates"] = ir_entry_evidence(ir)
        except (ValueError, KeyError, IndexError, TypeError) as error:
            row["ir_observation_error"] = str(error)
    entry = entry_indices[0] if has_main else next((i for i, p in enumerate(paths) if p.name == "main.p"), 0)
    source = payloads[entry]
    marker = ("SH28_MAIN_" + sha(source)[:20] + "=").encode()
    trailer = b""
    if has_main and not frontend_only:
        if MAIN.search(source).group(1) == b"void":
            trailer = b'\nunsafe { main(); } io.print("' + marker + b'0_END");\n'
        else:
            trailer = (b'\ni32 __sh28_differential_result = 0; unsafe { __sh28_differential_result = main(); } io.print("' + marker +
                       b'"); io.print(__sh28_differential_result); io.print("_END");\n')
    script_file = folder / "script.p"
    row["adapter_mode"] = args.entry_mode
    script_file.write_bytes((b"import system.io;\n" if args.entry_mode == "module-source" else source) + trailer)
    # Keep the native build manifest distinct from the script's adjacent
    # manifest. The entry source must be script.p; other module/source identities
    # remain unchanged for the real resolver, never flattened.
    script_document = json.loads(json.dumps(document))
    original_entry = paths[entry].resolve()
    replaced = False
    for module, sources in script_document["modules"].items():
        for index, item in enumerate(sources):
            if Path(item).resolve() in {original_entry, native_source.resolve()}:
                if args.entry_mode == "module-source":
                    sources.insert(index, script_file.as_posix())
                else:
                    sources[index] = script_file.as_posix()
                replaced = True
                break
        if replaced:
            break
    if not replaced:
        script_document["modules"]["fixture.main"] = [script_file.as_posix()]
    script_project = folder / "openc.project.json"
    row["script_project_profile"] = script_document.get("profile", "standard")
    script_project.write_text(json.dumps(script_document, indent=2))
    row["script_project"] = artifact(script_project)
    row["script_input_sha256"] = sha(script_file.read_bytes())
    execution_environment = None
    if case['id'] == 'sh37/execution-environment':
        from verify_sh37_programs import project as helper_project
        helper_directory = folder/'environment-helper'
        helper_directory.mkdir()
        helper_manifest = helper_project(helper_directory, DATA/'sh37_environment_child.p', False)
        helper_binary = helper_directory/'helper.exe'
        helper_build = child([args.native, 'build', '--project='+str(helper_manifest), '--output='+str(helper_binary), '--no-cache'], folder, args.build_timeout)
        row['helper_build'] = helper_build
        if helper_build['code'] != 0:
            raise RuntimeError('SH-37 environment helper failed to build')
        execution_environment = {'SH37_HELPER': str(helper_binary)}
    script_args = case.get("args", [])
    evaluated = child([args.script, "script", script_file, "--", *script_args], script_cwd,
                      args.run_timeout, case.get("stdin", "").encode(), environment=execution_environment)
    row["script"] = evaluated
    phase = script_phase(evaluated)
    row["script_phase"] = phase
    script_out = unraw(evaluated, "stdout")
    user_err = program_stderr(unraw(evaluated, "stderr"))
    if phase in {"executor-checked-runtime-fault", "executor-target-fault"}:
        for label in (b"OpenC checked failure", b"OpenC target fault"):
            user_err = user_err.replace(label + b"\r\n", b"").replace(label + b"\n", b"")
        row["unhandled_executor_fault"] = True
    result = None
    if trailer:
        matches = list(re.finditer(re.escape(marker) + rb"(-?\d+)_END", script_out))
        if len(matches) == 1:
            result = int(matches[0].group(1)) & 0xFFFFFFFF
            script_out = script_out[:matches[0].start()] + script_out[matches[0].end():]
        elif case.get('terminates_process') and phase == 'completed':
            result = evaluated['code']
    elif phase == "completed":
        result = 0
    row["script_main_result"] = result
    row["script_program_stdout"] = raw(script_out)
    row["script_program_stderr"] = raw(user_err)
    row["script_effects"] = effects(script_cwd)
    row["script_diagnostics"] = script_diagnostics(evaluated)
    native_warnings = warning_diagnostics(build, native_source, paths[entry], script_file)
    script_warnings = warning_diagnostics(evaluated, native_source, paths[entry], script_file)
    warning_rule = case.get("diagnostic_rule", "") if case["expected"] == "warning" else ""
    row["warning_comparison"] = compare_warnings(native_warnings, script_warnings, warning_rule)
    if case["expected"] == "warning" and not (native_warnings and script_warnings):
        reasons.append("expected-native-or-script-warning-missing")
    if broken(build) or broken(evaluated):
        reasons.append("timeout-or-launch-error")
    expected_reject = case["expected"] == "reject"
    if expected_reject:
        project_observed = child([args.native, "--project", project], folder, args.build_timeout)
        row["native_project_observation"] = project_observed
        native_records = native_diagnostics(project_observed)
        native_frontend_rejection = bool(native_records)
        if not native_records:
            native_records = native_diagnostics(build) or native_diagnostics(observed)
        if not native_records:
            rule = case.get("diagnostic_rule", "")
            mode = "--semantic-resolve" if rule.startswith(("OPENC-NAME-", "OPENC-CALL-")) else "--semantic-flow-safety"
            detail = child([args.native, mode, project], folder, args.build_timeout)
            row["native_diagnostic_observation"] = detail
            native_records = native_diagnostics(detail)
        canonical_cycle_records = None
        if (args.entry_mode == "module-source" and not trailer and
                script_file.read_bytes() == b"import system.io;\n" and
                any(item.get("rule") == "OPENC-MODULE-CYCLE-001" for item in native_records)):
            canonical_cycle_records = locate_native_diagnostics([dict(item) for item in native_records],
                project_observed, native_source, paths[entry])
            row["native_fixture_project_observation"] = project_observed
            adapter_observed = child([args.native, "--project", script_project], folder, args.build_timeout)
            adapter_records = native_diagnostics(adapter_observed)
            row["native_adapter_project_observation"] = adapter_observed
            row["diagnostic_adapter_contract"] = {
                "contract": "identical-import-only-adapter-in-both-diagnostic-projects",
                "adapter_source": artifact(script_file), "canonical_native_build_retained": True}
            if adapter_records and not broken(adapter_observed):
                project_observed = adapter_observed
                native_records = adapter_records
                native_frontend_rejection = True
            else:
                reasons.append("native-diagnostic-adapter-observation-unavailable")
        native_diagnostic = unraw(build, "stdout") + unraw(build, "stderr")
        genuine_rejection = build["code"] != 0 and (any(x in native_diagnostic for x in BUILD_ERRORS) or bool(native_records))
        if not genuine_rejection:
            reasons.append("native-baseline-did-not-prove-expected-compile-rejection")
        if script_out or user_err or row["script_effects"]:
            reasons.append("rejected-script-produced-side-effects")
        # Source identities come from the real project observation, not a
        # presumed match of record indices in two independent module graphs.
        locate_native_diagnostics(native_records, project_observed, native_source, paths[entry])
        parser_records = []
        row["native_parser_phase_observations"] = []
        for origin in sorted({item["source_key"] for item in native_records
                              if item.get("phase") == "unknown" and item.get("source_key")}):
            parse = child([args.native, "--parse", origin], folder, args.build_timeout)
            row["native_parser_phase_observations"].append({"source_key": origin, "process": parse})
            # --parse returns 1 for a successfully observed parser rejection.
            # The header and exact source/rule/span match remain mandatory.
            if not broken(parse) and parse["code"] in {0, 1}:
                for item in native_diagnostics(parse):
                    item["source_key"] = origin
                    parser_records.append(item)
        apply_parser_phase_evidence(native_records, parser_records)
        for item in row["script_diagnostics"]:
            if item.get("source") == 0:
                item["source_key"] = (script_file if args.entry_mode == "module-source" else paths[entry]).resolve().as_posix()
            elif item.get("path"):
                origin = Path(item["path"]).resolve()
                item["source_key"] = (paths[entry] if origin == native_source.resolve() else origin).resolve().as_posix()
        native_phase = ("syntax-rejection" if native_records[0].get("phase") in {"source", "lexical", "syntax"} else "semantic-rejection") if native_frontend_rejection else "semantic-rejection" if native_records else native_rejection_phase(build)
        row["native_rejection_phase"] = native_phase
        if phase not in {"syntax-rejection", "semantic-rejection"}:
            reasons.append("script-did-not-reject-before-execution")
        elif native_phase != "unclassified-rejection" and phase != native_phase:
            reasons.append("compile-rejection-phase-differs")
        row["diagnostic_comparison"] = diagnostic_comparison(native_records, row["script_diagnostics"], case.get("diagnostic_rule", ""))
        if canonical_cycle_records is not None:
            row["diagnostic_comparison"], normalization = module_cycle_comparison(
                canonical_cycle_records, native_records, row["script_diagnostics"],
                script_file, script_file.read_bytes(), case.get("diagnostic_rule", ""))
            row["diagnostic_adapter_contract"]["generated_diagnostic_normalization"] = normalization
        row["status"] = "baseline-failure" if not genuine_rejection else "fail" if reasons else "pass"
    elif frontend_only:
        row["frontend_acceptance"] = observed["code"] == 0 and not broken(observed)
        if not row["frontend_acceptance"]:
            reasons.append("native-frontend-did-not-accept")
        if phase != "completed" or script_out or user_err or row["script_effects"]:
            reasons.append("script-frontend-did-not-accept-declarations-without-effects")
        row["entry_depth"] = "frontend-only"
        row["status"] = "fail" if reasons else "frontend-pass"
    elif build["code"] != 0 or not native_exe.exists():
        reasons.append("native-baseline-unavailable")
        row["status"] = "baseline-failure"
    else:
        row["native_generated_artifact"] = artifact(native_exe)
        native = child([native_exe, *script_args], native_cwd, args.run_timeout,
                       case.get("stdin", "").encode(), environment=execution_environment)
        row["native"] = native
        row["native_effects"] = effects(native_cwd)
        native_out = unraw(native, "stdout"); native_err = unraw(native, "stderr")
        checked = native["code"] == 70 and b"OpenC checked failure" in native_err
        target_fault = native["code"] in {70, 71} and b"OpenC target fault" in native_err
        # Negative i32 return values are not NTSTATUS faults. Recognize actual
        # Windows exception codes, never the entire unsigned high half.
        os_fault = native["code"] is not None and (native["code"] & 0xFFFFFFFF) in {0xC0000005, 0xC000001D, 0xC0000094, 0xC00000FD, 0xC0000409, 0x80000002}
        row["native_phase"] = "checked-runtime-fault" if checked else "target-fault" if target_fault else "os-fault" if os_fault else "completed"
        if broken(native):
            reasons.append("native-timeout-or-launch-error")
        if case["expected"] == "checked_failure" and not checked:
            reasons.append("native-did-not-prove-expected-checked-failure")
        if case["expected"] == "target_fault" and not (target_fault or os_fault):
            reasons.append("native-did-not-prove-expected-target-fault")
        if case["expected"] in {"accept", "warning"} and (checked or target_fault or os_fault):
            reasons.append("native-did-not-complete-expected-positive")
        if checked or target_fault or os_fault:
            if phase != "runtime-fault":
                reasons.append("script-did-not-produce-runtime-fault")
            script_target = b"target.fault" in unraw(evaluated, "stderr")
            row["script_fault_kind"] = "target-fault" if script_target else "runtime-fault-kind-not-emitted" if phase == "runtime-fault" else phase
            row["fault_kind_directly_observed"] = script_target
            if phase == "runtime-fault" and script_target and checked:
                reasons.append("runtime-fault-taxonomy-differs")
            # Compare fault taxonomy separately from platform diagnostic text.
            native_err = native_err.replace(b"OpenC checked failure\r\n", b"").replace(b"OpenC checked failure\n", b"")
            native_err = native_err.replace(b"OpenC target fault\r\n", b"").replace(b"OpenC target fault\n", b"")
            native_err = re.sub(rb"(?m)^fatal\[OPENC-NATIVE-ALLOC-BUDGET\]:[^\r\n]*(?:\r?\n)?", b"", native_err)
            row["fault_diagnostic_equivalence"] = "wording and fault exit code intentionally differ; phase/output/effects must agree"
        elif not broken(native):
            if phase != "completed":
                reasons.append("script-did-not-complete")
            if result != (native["code"] & 0xFFFFFFFF):
                reasons.append("main-return-value-differs-or-missing")
        if native_out != script_out:
            reasons.append("stdout-differs")
        if native_err != user_err:
            reasons.append("program-stderr-differs")
        if row["native_effects"] != row["script_effects"]:
            reasons.append("filesystem-effects-differ")
        if case["expected_stdout"] is not None and native_out != case["expected_stdout"].encode():
            reasons.append("native-stdout-differs-from-conformance-expectation")
        if "stdout" in case and native_out != case["stdout"].encode():
            reasons.append("native-stdout-differs-from-supplement-expectation")
        if "return" in case and (native["code"] is None or (native["code"] & 0xFFFFFFFF) != (case["return"] & 0xFFFFFFFF)):
            reasons.append("native-return-differs-from-supplement-expectation")
        row["script_matches_supplement_expectation"] = (
            ("stdout" not in case or script_out == case["stdout"].encode()) and
            ("return" not in case or result == (case["return"] & 0xFFFFFFFF)))
        row["status"] = "baseline-failure" if broken(native) else "fail" if reasons else "pass"
        row["behavior_parity"] = row["status"] == "pass"
        if any(reason.startswith(("native-stdout-differs-from-supplement", "native-return-differs-from-supplement", "native-did-not-")) for reason in reasons):
            row["status"] = "baseline-failure"
    if row["native_build_mode"] == "project-fallback-after-file-cli-failure" and not frontend_only:
        row["project_behavior_status"] = row["status"]
        if row["status"] == "pass":
            row["status"] = "fail"
        reasons.append("file-cli-build-failed-project-fallback-attempted")
    if case["budget_policy"] and row.get("native", {}).get("timed_out"):
        row["behavior_parity"] = False
        row["resource_profile"] = "Hosted explicit nonterminating budget probe"
        if (b"error[SH28-STEPS]:" in unraw(evaluated, "stderr") and evaluated["code"] != 0
                and not broken(evaluated) and not script_out and not row["script_effects"]):
            row["status"] = "budget-observed"
            row["reasons"] = ["native-timeout-and-explicit-vm-step-budget; not behavior parity"]
            return row
        reasons.append("required-vm-step-budget-diagnostic-missing")
    if case.get("required_libraries") and row["status"] == "baseline-failure":
        row["behavior_status"] = row["status"]
        row["status"] = "coverage-gap"
        reasons.append("published-hosted-library-import-or-lowering-unresolved")
    row["reasons"] = reasons
    return row


def run_session(case, args, work):
    folder = work / ("session__" + case["id"]); folder.mkdir()
    record = child([args.script, "repl"], folder, args.run_timeout, case["input"].encode())
    reasons = []
    out = unraw(record, "stdout"); err = unraw(record, "stderr")
    if broken(record) or record["code"] != case.get("code", 0):
        reasons.append("repl-exit-or-timeout")
    if out != case["stdout"].encode():
        reasons.append("repl-output-differs")
    for diagnostic, count in case.get("diagnostics", {}).items():
        if err.count(("error[" + diagnostic + "]").encode()) != count:
            reasons.append("diagnostic-count:" + diagnostic)
    declared = set(case.get("diagnostics", {}))
    auxiliary = {"SH28-ACCEPTANCE"} if declared & {"SH28-CHECK", "SH28-SYNTAX"} else set()
    if {x.decode() for x in DIAGNOSTIC.findall(err) if x.startswith(b"SH28-")} - declared - auxiliary:
        reasons.append("unexpected-repl-diagnostic")
    if not declared and err:
        reasons.append("unexpected-repl-stderr")
    if case.get("rule") and case["rule"].encode() not in err:
        reasons.append("missing-repl-rule:" + case["rule"])
    return {"id": case["id"], "origin": "session", "status": "fail" if reasons else "pass",
            "reasons": reasons, "expected": case, "repl": record, "effects": effects(folder)}


def guarded_case(case, args, work):
    try:
        return run_case(case, args, work)
    except Exception as error:
        # A harness error is a failed matrix row, never a reason to silently
        # stop before attempting the rest of the declared matrix.
        return {"id": case["id"], "origin": case["origin"], "status": "harness-error",
                "rules": case.get("rules", []), "expected": case["expected"],
                "reasons": [type(error).__name__ + ": " + str(error)]}


def main():
    global RAW_DIRECTORY
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--native", type=Path, required=True, help="Immutable canonical compiler artifact")
    p.add_argument("--script", type=Path, help="Defaults to --native; separate evaluator artifact is explicitly recorded")
    p.add_argument("--native-mode", choices=("file", "project"), default="file")
    p.add_argument("--entry-mode", choices=("module-source", "script-body"), default="module-source",
                   help="Keep fixtures as real module sources; script-body is the legacy diagnostic adapter")
    p.add_argument("--no-project-fallback", action="store_true", help="Disable diagnostic native-project fallback after positive file-build failures")
    p.add_argument("--ir-observation-mode", choices=("native-optimized", "shared"), default="native-optimized",
                   help="Observe actual native optimized IR; shared is the ordinary unoptimized diagnostic observer")
    p.add_argument("--build-timeout", type=float, default=20)
    p.add_argument("--run-timeout", type=float, default=10)
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--source-inventory", type=Path, help="Frozen compiler source directory; auto-detected beside canonical staged builds")
    p.add_argument("--native-conformance-timeout", type=float, default=180, help="Bound for the same-binary non-program/native contract check")
    p.add_argument("--select", default="", help="Regex on case ID; partial runs are never full coverage")
    p.add_argument("--output", type=Path, default=ROOT / "build-output/z28/core-differential")
    args = p.parse_args()
    args.native = args.native.resolve(); args.script = (args.script or args.native).resolve()
    if args.jobs < 1 or min(args.build_timeout, args.run_timeout, args.native_conformance_timeout) <= 0:
        p.error("jobs and timeouts must be positive")
    if os.name == "nt":
        ctypes.windll.kernel32.SetErrorMode(0x0001 | 0x0002 | 0x8000)
    native_artifact = artifact(args.native); script_artifact = artifact(args.script)
    work = args.output.resolve() / (time.strftime("%Y%m%d-%H%M%S") + "-" + str(os.getpid()))
    work.mkdir(parents=True)
    RAW_DIRECTORY = work/'raw'
    (work / "harness.py").write_bytes(Path(__file__).read_bytes())
    cases, sessions = load_cases()
    selected = [c for c in cases if re.search(args.select, c["id"])]
    selected_sessions = [c for c in sessions if re.search(args.select, c["id"])]
    frozen = args.native.parent.parent / "input/snapshot/compiler/selfhost/source"
    inventory_source = args.source_inventory.resolve() if args.source_inventory else frozen if frozen.is_dir() else None
    report = {"schema": "sh28-core-differential-v3", "native_artifact": native_artifact,
              "raw_storage": "inline below 4096 bytes; otherwise exact content-addressed artifacts with SHA-256 and a preview",
              "script_artifact": script_artifact, "same_binary": native_artifact["sha256"] == script_artifact["sha256"],
              "native_plan": artifact(FIXTURES / "NATIVE_PLAN.tsv"),
              "manifest": artifact(FIXTURES / "MANIFEST.json"), "inventory": inventory(inventory_source),
              "harness": artifact(Path(__file__)),
              "testdata": [artifact(path) for path in sorted(DATA.rglob("*")) if path.is_file() and "__pycache__" not in path.parts],
              "selection": args.select, "partial": len(selected) != len(cases) or len(selected_sessions) != len(sessions),
              "build_timeout": args.build_timeout, "run_timeout": args.run_timeout,
              "entry_mode": args.entry_mode,
              "ir_observation_mode": args.ir_observation_mode,
              "declared_case_count": len(cases), "selected_case_count": len(selected),
              "unknowns": ["No dynamic per-opcode IR tracing; static inventory is advisory.",
                           "Missing or differing structured rule/source/span/phase diagnostics block this gate.",
                           "Declaration-only fixtures prove acceptance, not behavior of uncalled functions.",
                           "Cross-cell lifetime tests have explicit expectations, not a native persistent-session oracle.",
                           "Filesystem snapshots do not observe registry, handles, network, or external mutations.",
                           "Supplemental Hosted cases are representative, not complete API/ABI coverage.",
                           "This matrix gate does not replace release size/RAM/fixed-point qualification.",
                           "Static support inventory describes hashed working-tree sources, not decoded executable implementation."], "rows": []}
    input_paths = {path for case in cases for path in case["sources"]}
    input_paths.update(case["project"] for case in cases if case["project"])
    input_paths.update((FIXTURES / "MANIFEST.json", FIXTURES / "NATIVE_PLAN.tsv",
                        ROOT / "standard/core/conformance/OpenC_Core_Rule_Coverage.json",
                        ROOT / "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json"))
    input_paths.update(ROOT / f"standard_library/system.{module}/source/{module}.p"
                       for module in ("io", "text", "memory", "path", "file", "process"))
    report["input_artifacts"] = [artifact(path) for path in sorted(input_paths)]
    def save():
        write_json(work / "report.json", report)
    save()
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        for row in pool.map(lambda case: guarded_case(case, args, work), selected):
            report["rows"].append(spool_raw_observations(row, work/'raw')); save()
            print(row["status"], row["id"], ", ".join(row.get("reasons", [])), flush=True)
    for case in selected_sessions:
        row = run_session(case, args, work); report["rows"].append(spool_raw_observations(row, work/'raw')); save()
        print(row["status"], "session/" + row["id"], ", ".join(row["reasons"]), flush=True)
    # Execute, rather than borrow, the native command/record contracts using
    # the exact observed compiler. Its adapter is not used as a VM oracle.
    native_contract = None
    if not report["partial"]:
        contract_file = work / "native-conformance.json"
        report["native_contract_process"] = child([args.native, "validate", FIXTURES / "MANIFEST.json", contract_file],
                                                   work, args.native_conformance_timeout)
        report['native_contract_process'] = spool_raw_observations(report['native_contract_process'], work/'raw')
        if contract_file.is_file():
            try:
                native_contract = json.loads(contract_file.read_text(encoding="utf-8"))
                report["native_contract_artifact"] = artifact(contract_file)
            except (ValueError, OSError) as error:
                report["native_contract_error"] = str(error)
        save()
    contract_rows = {r["fixture"]: r for r in (native_contract or {}).get("results", [])}
    for row in report["rows"]:
        if row["status"] == "not-a-program":
            row["native_contract_pass"] = contract_rows.get(row["id"], {}).get("passed") is True
        if row.get("diagnostic_rule"):
            row["native_catalog_contract"] = contract_rows.get(row["id"], {})
    full_supplements = [r for r in report["rows"] if r["origin"] == "supplement" and r.get("behavior_parity") and r["status"] == "pass"]
    report["frontend_completion"] = {r["id"]: [s["id"] for s in full_supplements if r["id"] in s.get("completes", [])]
                                      for r in report["rows"] if r.get("frontend_only")}
    report["frontend_execution_gaps"] = [name for name, evidence in report["frontend_completion"].items() if not evidence]
    report["diagnostic_gaps"] = [r["id"] for r in report["rows"] if r.get("expected") == "reject" and
                                  r.get("diagnostic_comparison", {}).get("status") != "pass"]
    report["diagnostic_gap_details"] = {r["id"]: r.get("diagnostic_comparison", {}).get("gaps", ["no-diagnostic-comparison"])
        for r in report["rows"] if r["id"] in report["diagnostic_gaps"]}
    report["diagnostic_summary"] = dict(Counter(r["diagnostic_comparison"]["status"] for r in report["rows"] if "diagnostic_comparison" in r))
    report["warning_gaps"] = [r["id"] for r in report["rows"] if r.get("warning_comparison", {}).get("status", "pass") != "pass"]
    report["wire_rules_without_catalog_entry"] = {
        rule: sorted({r["id"] for r in report["rows"] for side in ("native", "script")
                      for item in r.get("diagnostic_comparison", {}).get(side, []) if item.get("rule") == rule})
        for rule in sorted({item["rule"] for r in report["rows"] for side in ("native", "script")
                            for item in r.get("diagnostic_comparison", {}).get(side, [])
                            if "rule" in item and item["rule"] not in DIAGNOSTIC_PHASES})}
    report["core_rule_identity_not_directly_matched"] = [r["id"] for r in report["rows"] if r.get("diagnostic_rule") and
        r.get("diagnostic_comparison", {}).get("core_rule_identity") != "direct-match"]
    report["summary"] = dict(Counter(r["status"] for r in report["rows"]))
    report["conformance_summary"] = dict(Counter(r["status"] for r in report["rows"] if r["origin"] == "conformance"))
    report["rules_on_passing_conformance_fixtures"] = sorted({rule for r in report["rows"] if r["origin"] == "conformance" and r["status"] == "pass" for rule in r["rules"]})
    rule_document = json.loads((ROOT / "standard/core/conformance/OpenC_Core_Rule_Coverage.json").read_text())
    report["core_rule_count"] = len(rule_document["rules"])
    report["diagnostic_catalog_rule_count"] = len(DIAGNOSTIC_PHASES)
    by_id = {r["id"]: r for r in report["rows"] if r["origin"] == "conformance"}
    report["rule_coverage"] = {entry["rule"]: {
        "phase": entry["phase"], "fixture_status": {name: by_id.get(name, {}).get("status", "unselected") for name in entry["fixtures"]},
        "supplemental_behavior_evidence": {r["id"]: r["status"] for r in report["rows"] if r["origin"] == "supplement" and entry["rule"] in r.get("rules", [])},
        "note": "Fixture behavior evidence does not establish exact diagnostic ID/location parity."}
        for entry in rule_document["rules"]}
    report["rules_without_passing_fixture"] = [rule for rule, coverage in report["rule_coverage"].items() if "pass" not in {*coverage["fixture_status"].values(), *coverage["supplemental_behavior_evidence"].values()}]
    for coverage in report["rule_coverage"].values():
        coverage["covered"] = any(by_id.get(name, {}).get("status") == "pass" or
            (by_id.get(name, {}).get("status") == "frontend-pass" and bool(report["frontend_completion"].get(name))) or
            by_id.get(name, {}).get("native_contract_pass") for name in coverage["fixture_status"]) or "pass" in coverage["supplemental_behavior_evidence"].values()
    report["rules_without_passing_fixture"] = [rule for rule, coverage in report["rule_coverage"].items() if not coverage["covered"]]
    program_rows = [r for r in report["rows"] if "native_ir_opcodes" in r]
    report["ir_coverage"] = {opcode: {
        "emitted_in": [r["id"] for r in program_rows if opcode in r["native_ir_opcodes"]],
        "entry_reachable_candidates_in": [r["id"] for r in program_rows if opcode in r["native_ir_entry_candidates"]["opcodes"]],
        "present_in_passing_full_program": [r["id"] for r in program_rows if opcode in r["native_ir_entry_candidates"]["opcodes"] and r["status"] == "pass" and r["entry_depth"] == "full-main"],
        "dynamic_hits": "unknown"} for opcode in report["inventory"]["opcode_names"]}
    # A name match is only a candidate, since overload/signature/branch coverage
    # is not established by one call. Missing required APIs remain visible.
    hosted_names = sorted(set(report["inventory"]["native_source_builtin_name_candidates"]) |
                          {"system." + module + "." + name for module, names in report["inventory"]["hosted_public_exports"].items() for name in names})
    report["hosted_coverage"] = {name: {
        "source_call_candidates_in": [r["id"] for r in program_rows if name in r["source_hosted_call_candidates"]],
        "native_static_dispatch_candidate": name in report["inventory"]["native_source_builtin_name_candidates"],
        "evaluator_static_dispatch_candidate": name in report["inventory"]["evaluator_source_dispatch_name_candidates"],
        "emitted_call_in": [r["id"] for r in program_rows if name in r["native_ir_calls"]],
        "entry_reachable_candidates_in": [r["id"] for r in program_rows if name in r["native_ir_entry_candidates"]["calls"]],
        "present_in_passing_full_program": [r["id"] for r in program_rows if name in r["native_ir_entry_candidates"]["calls"] and name in r["source_hosted_call_candidates"] and r["status"] == "pass" and r["entry_depth"] == "full-main"],
        "signature_branch_coverage": "unknown"}
        for name in hosted_names}
    report["required_hosted_api_gaps"] = [name for name, coverage in report["hosted_coverage"].items() if not coverage["present_in_passing_full_program"]]
    report["ir_without_passing_full_program"] = [name for name, coverage in report["ir_coverage"].items() if not coverage["present_in_passing_full_program"]]
    report["semantic_diagnostic_identity_unknown_count"] = report["diagnostic_summary"].get("unproven", 0)
    report["artifacts_unchanged"] = native_artifact == artifact(args.native) and script_artifact == artifact(args.script)
    report["inputs_unchanged"] = all(artifact(Path(item["path"])) == item for item in
                                     report["input_artifacts"] + report["testdata"] + [report["harness"]])
    report["gate_checks"] = {
        "raw_observation_integrity": raw_observations_intact(report['rows']) and raw_observations_intact(report.get('native_contract_process')),
        "complete_selection": not report["partial"], "same_binary": report["same_binary"],
        "faithful_module_sources": args.entry_mode == "module-source",
        "shipping_file_cli": args.native_mode == "file",
        "artifacts_unchanged": report["artifacts_unchanged"],
        "inputs_unchanged": report["inputs_unchanged"],
        "all_programs_and_sessions": all(r["status"] in {"pass", "frontend-pass", "budget-observed", "not-a-program"} for r in report["rows"]),
        "frontend_runtime_supplements": not report["frontend_execution_gaps"],
        "diagnostic_identity_source_span_phase": not report["diagnostic_gaps"],
        "warning_identity_source_span_phase": not report["warning_gaps"],
        "hosted_api_names": not report["required_hosted_api_gaps"],
        "emitted_ir_full_programs": not report["ir_without_passing_full_program"],
        "all_rules_have_evidence": not report["rules_without_passing_fixture"],
        "native_catalog_fixture_contracts": len(contract_rows) == len([c for c in cases if c["origin"] == "conformance"]) and
            all(item.get("passed") for item in contract_rows.values()),
        "native_command_record_contracts": bool(native_contract) and not broken(report["native_contract_process"]) and
            report["native_contract_process"]["code"] == 0 and all(r.get("native_contract_pass") for r in report["rows"] if r["status"] == "not-a-program")}
    report["strict_pass"] = all(report["gate_checks"].values())
    report["qualification_pass"] = report["strict_pass"]
    report["qualification_note"] = "Qualification here is the declared matrix only. Static emitted IR/API-name coverage is not dynamic branch/overload coverage; release size/RAM/fixed-point checks are separate."
    save()
    support = {key: report[key] for key in ("inventory", "ir_coverage", "hosted_coverage", "rule_coverage", "required_hosted_api_gaps", "ir_without_passing_full_program", "rules_without_passing_fixture", "diagnostic_gaps", "diagnostic_gap_details", "warning_gaps", "wire_rules_without_catalog_entry", "core_rule_count", "diagnostic_catalog_rule_count", "frontend_completion", "frontend_execution_gaps", "gate_checks")}
    write_json(work / "support-inventory.json", support)
    lines = ["# SH-28 support inventory", "", "Native SHA-256: `" + native_artifact["sha256"] + "`", "",
             "Static dispatch and emitted IR are candidates, not dynamic opcode or overload coverage.", "",
             "## Published library signatures", "", "| Module | Signature | Source-call fixture attempts | Passing full-program name candidates |", "| --- | --- | --- | --- |"]
    for module, signatures in report["inventory"]["hosted_public_signatures"].items():
        for signature in signatures:
            name = re.search(r"\b(\w+)\s*\(", signature).group(1)
            coverage = report["hosted_coverage"]["system." + module + "." + name]
            lines.append("| system." + module + " | `" + signature + "` | " + ", ".join(coverage["source_call_candidates_in"]) + " | " + ", ".join(coverage["present_in_passing_full_program"]) + " |")
    lines += ["", "## All native intrinsic and published export names", "", "| Operation | Native dispatch candidate | Evaluator dispatch candidate | Attempted | Passing full-program candidate |", "| --- | --- | --- | --- | --- |"]
    for name, coverage in report["hosted_coverage"].items():
        lines.append("| `" + name + "` | " + str(coverage["native_static_dispatch_candidate"]) + " | " + str(coverage["evaluator_static_dispatch_candidate"]) + " | " + str(bool(coverage["source_call_candidates_in"])) + " | " + str(bool(coverage["present_in_passing_full_program"])) + " |")
    lines += ["", "## Core IR", "", "| Opcode | Emitted | In passing full program | Dynamic hits |", "| --- | --- | --- | --- |"]
    for name, coverage in report["ir_coverage"].items():
        lines.append("| `" + name + "` | " + str(bool(coverage["emitted_in"])) + " | " + str(bool(coverage["present_in_passing_full_program"])) + " | unknown |")
    lines += ["", "## First-party runtime aliases", "", "| Module | C alias | Declaration | Evaluator source dispatch candidate |", "| --- | --- | --- | --- |"]
    for module, aliases in report["inventory"]["hosted_runtime_aliases"].items():
        for alias in aliases:
            lines.append("| system." + module + " | `" + alias["alias"] + "` | `" + alias["declaration"] + "` | " + str(alias["evaluator_source_dispatch_candidate"]) + " |")
    lines += ["", "All " + str(report["core_rule_count"]) + " rule-to-fixture outcomes and the unresolved rule list are in support-inventory.json.", ""]
    (work / "support-inventory.md").write_text("\n".join(lines), encoding="utf-8")
    print(json.dumps(report["summary"], sort_keys=True)); print("REPORT", work / "report.json")
    return 0 if report["strict_pass"] else 1


if __name__ == "__main__":
    sys.exit(main())
