"""Bind SH30 shared guide examples to canonical files and actual SH29 executions.

Prefer --example-report from the final candidate's full verify_sh29_reference run.
Without it, only the existing verify_examples helper runs (no docs lookup matrix,
TUI, GUI, bootstrap, generation, or offline/firewall setup).
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re

ROOT = Path(__file__).resolve().parents[2]
GUIDES = ("PRACTICAL_GUIDE", "FOUNDATIONS", "ENGINEERING_PRACTICES")
MANIFEST = "docs/reference/sh30_guides.json"
EXAMPLES = "docs/sh29_examples/manifest.json"
REFERENCE = "docs/reference/sh29_manifest.json"
TOKEN = re.compile(r"\{\{(example|cases):([^{}\r\n]+)\}\}")
FENCE = re.compile(r"^(`{3,}|~{3,})([^\r\n]*)\n(.*?)^\1[ \t]*$", re.M | re.S)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def normalized(raw):
    text = raw.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    require("\0" not in text, "NUL in canonical text")
    return text.encode("utf-8")


def case_sha(case):
    return sha((json.dumps(case, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode("utf-8"))


def verify_expected_cases(text, identifier, example):
    """Check the public result contract, independent of generator formatting code."""
    headings = list(re.finditer(r"^\*\*([A-Za-z0-9._/-]+)\*\*[ \t]*$", text, re.M))
    for case in example["cases"]:
        name = identifier + "/" + case["id"]
        sections = [text[heading.end():headings[i + 1].start() if i + 1 < len(headings) else len(text)]
                    for i, heading in enumerate(headings) if heading[1] == name]
        require(sections, f"Expected case absent: {name}")
        for section in sections:
            arguments = re.search(r"Arguments: `(.*?)`\. Exit: `(-?\d+)`\.", section)
            require(arguments and json.loads(arguments[1]) == case.get("args", example.get("args", []))
                    and int(arguments[2]) == case["expected_exit"], f"Arguments/exit differ: {name}")
            for key, label in (("expected_stdout", "Standard output"), ("expected_stderr", "Standard error")):
                value = case.get(key, "")
                if not value:
                    require(label + ": empty." in section, f"Empty stream differs: {name}/{key}")
                else:
                    after = section.partition(label + ":\n")[2]
                    block = next(FENCE.finditer(after), None)
                    payload = value if value.endswith("\n") else value + "\n"
                    require(block and block[3] == payload, f"Expected stream differs: {name}/{key}")
            json_blocks = []
            for block in FENCE.finditer(section):
                if block[2].strip() == "json":
                    json_blocks.append(json.loads(block[3]))
            if "stdin" in case:
                require(case["stdin"] in json_blocks, f"Standard input contract differs: {name}")
            for key in ("fixture_files", "expected_files"):
                if case.get(key):
                    require(case[key] in json_blocks, f"Fixture/output contract differs: {name}/{key}")
            if case.get("absent_files"):
                absent = re.search(r"Files that must stay absent: `(.*?)`\.", section)
                require(absent and json.loads(absent[1]) == case["absent_files"], f"Absent-file contract differs: {name}")


def contained(root, relative):
    if not isinstance(relative, str) or not relative or "\\" in relative or ":" in relative:
        raise ValueError(f"Nonportable path: {relative!r}")
    if PurePosixPath(relative).is_absolute() or any(p in ("", ".", "..") for p in relative.split("/")):
        raise ValueError(f"Escaping path: {relative!r}")
    target = (root / relative).resolve()
    if not target.is_relative_to(root.resolve()):
        raise ValueError(f"Escaping path: {relative!r}")
    return target


def require(condition, message):
    # These are verification gates, including when Python runs with -O.
    if not condition:
        raise ValueError(message)


def records(rows, label, key="path"):
    result = {}
    for row in rows:
        name = row[key]
        require(name not in result, f"Duplicate {label}: {name}")
        result[name] = row
    return result


def canonical_examples(root):
    document = json.loads((root / EXAMPLES).read_bytes())
    require(document["schema"] == "openc.sh29.examples.v1", "Unknown examples schema")
    examples = records(document["examples"], "example", "id")
    require(examples and all(example["cases"] for example in examples.values()), "Examples and executable cases are required")
    sources = {EXAMPLES: (root / EXAMPLES).read_bytes()}
    allowed = {}
    for identifier, example in examples.items():
        require(re.fullmatch(r"[a-z0-9-]+", identifier), "Invalid example ID")
        records(example["cases"], "case", "id")
        folder = "docs/sh29_examples/" + example["directory"]
        contained(root, folder)
        require(len(set(example["resource_files"])) == len(example["resource_files"]), "Duplicate resource")
        for relative in example["resource_files"]:
            contained(contained(root, folder), relative)
            path = folder + "/" + relative
            sources[path] = contained(root, path).read_bytes()
            allowed[identifier + "/" + relative] = (identifier, path)
        require(identifier + "/" + example["source"] in allowed, "Entry source is not allowlisted")
        if example.get("project"):
            require(identifier + "/" + example["project"] in allowed, "Project is not allowlisted")
        for case in example["cases"]:
            require("stdin" not in case or isinstance(case["stdin"],str), "Standard input must be UTF-8 text")
            require(re.fullmatch(r"[a-z0-9-]+", case["id"]), "Invalid case ID")
            for fixture in case.get("fixture_files", []):
                contained(root, fixture["path"])
                require(("source" in fixture) != ("text" in fixture), "Fixture needs exactly one source/text")
                if "source" in fixture:
                    require(identifier + "/" + fixture["source"] in allowed, "Fixture source is not allowlisted")
    return examples, sources, allowed


def verify_shared_sources(root):
    """Independently verify hashes, token provenance, and whole fenced payloads."""
    root = Path(root).resolve(strict=True)
    examples, sources, allowed = canonical_examples(root)
    raw_manifest = (root / MANIFEST).read_bytes()
    manifest = json.loads(raw_manifest)
    require(manifest["schema"] == "openc.sh30.guides.v1", "Unknown SH30 guide schema")
    require(manifest["reference_first"] == ["reference", "practical-guide"], "Reference must precede practical guide")
    inputs = records(manifest["inputs"], "input")
    outputs = records(manifest["outputs"], "output")
    documents = {f"docs/{name}.md" for name in GUIDES}
    require(set(outputs) == documents, "Unexpected/missing SH30 guide output")
    required_inputs = set(sources) | {f"docs/sh30/authoring/{name}.md.in" for name in GUIDES}
    require(required_inputs <= inputs.keys(), "Canonical source/template missing from guide input hashes")
    for relative, row in inputs.items():
        raw = contained(root, relative).read_bytes()
        require(sha(normalized(raw)) == row["sha256"], f"Stale guide input: {relative}")
        if "bytes" in row:
            require(len(normalized(raw)) == row["bytes"], f"Stale input length: {relative}")
    expected_inclusions, expected_cases = [], []
    for name in GUIDES:
        document = f"docs/{name}.md"
        raw = (root / document).read_bytes()
        require(sha(raw) == outputs[document]["sha256"] and len(raw) == outputs[document]["bytes"],
                f"Stale guide output: {document}")
        require(b"\r" not in raw and not raw.startswith(b"\xef\xbb\xbf"), "Guide output must be UTF-8/LF without BOM")
        text = raw.decode("utf-8")
        template = (root / f"docs/sh30/authoring/{name}.md.in").read_text(encoding="utf-8")
        residue = TOKEN.sub("", template)
        require("{{" not in residue and "}}" not in residue, f"Unknown/malformed authored token: {document}")
        blocks = [(match[2].strip(), match[3].encode("utf-8")) for match in FENCE.finditer(text)]
        used_blocks = set()
        for token in TOKEN.finditer(template):
            kind, value = token.groups()
            if kind == "example":
                require(value in allowed, f"Unknown/non-allowlisted inclusion: {value}")
                identifier, path = allowed[value]
                source = normalized(sources[path])
                payload = source if source.endswith(b"\n") else source + b"\n"
                match = next((i for i, (_, body) in enumerate(blocks) if i not in used_blocks and body == payload), None)
                require(match is not None, f"Whole canonical file absent: {document}: {path}")
                used_blocks.add(match)
                expected_inclusions.append({"document": document, "example_id": identifier, "path": path, "sha256": sha(source)})
            else:
                require(value in examples, f"Unknown case example: {value}")
                verify_expected_cases(text, value, examples[value])
                expected_cases.append({"document": document, "example_id": value,
                                       "case_ids": [case["id"] for case in examples[value]["cases"]]})
    def sorted_rows(rows):
        return sorted(json.dumps(row, sort_keys=True) for row in rows)
    inclusion_rows = [{key: row[key] for key in ("document", "example_id", "path", "sha256")} for row in manifest["inclusions"]]
    require(sorted_rows(inclusion_rows) == sorted_rows(expected_inclusions), "Guide inclusion provenance differs from authored tokens")
    for row in manifest["inclusions"]:
        if "relative_path" in row:
            require(allowed[row["example_id"] + "/" + row["relative_path"]][1] == row["path"], "Inclusion path mismatch")
    case_rows = [{key: row[key] for key in ("document", "example_id", "case_ids")} for row in manifest["cases"]]
    require(sorted_rows(case_rows) == sorted_rows(expected_cases), "Guide case provenance differs from authored tokens")
    for row in manifest["cases"]:
        require(row["manifest_sha256"] == sha(normalized(sources[EXAMPLES])), "Stale case manifest hash")
        require(row["case_sha256"] == {case["id"]: case_sha(case) for case in examples[row["example_id"]]["cases"]},
                "Stale canonical case hash")
    by_document = {document: {row["example_id"] for row in expected_inclusions if row["document"] == document}
                   for document in documents}
    practical = "docs/PRACTICAL_GUIDE.md"
    require(by_document[practical] == set(examples), "Practical guide must include every canonical source")
    require({row["example_id"] for row in expected_cases if row["document"] == practical} == set(examples),
            "Practical guide must include every canonical case")
    for document in documents - {practical}:
        require(by_document[document] & by_document[practical], f"No shared canonical source in {document}")
    practical_paths = {row["path"] for row in expected_inclusions if row["document"] == practical}
    reference_paths = {row["path"] for row in expected_inclusions if row["document"] != practical}
    shared = sorted(practical_paths & reference_paths)
    require(shared and manifest["shared_source_paths"] == shared, "Shared canonical source intersection differs")
    require(expected_inclusions and expected_cases, "No shared guide examples/results")
    return {"guides_manifest_sha256": sha(raw_manifest), "inputs": list(inputs.values()),
            "outputs": list(outputs.values()), "inclusions": expected_inclusions, "cases": expected_cases}, examples, sources


def validate_example_report(root, executable, report_path):
    """Consume execution evidence, never turn a source inventory into a PASS."""
    root = Path(root).resolve(strict=True)
    examples, sources, _ = canonical_examples(root)
    raw = Path(report_path).read_bytes()
    report = json.loads(raw)
    identity = sha(Path(executable).read_bytes())
    require(report["schema"] == "openc.sh29.reference.v1" and report["status"] == "PASS", "Reference execution report did not PASS")
    require(report["compiler_sha256"] == identity == report["copied_sha256_after"], "Execution report belongs to a different/changed compiler")
    case_count = sum(len(example["cases"]) for example in examples.values())
    require(report["example_count"] == len(examples) and report["example_case_count"] == case_count, "Incomplete execution counts")
    require(report["examples_manifest_sha256"] == sha(sources[EXAMPLES]), "Execution report examples manifest is stale")
    reference = (root / REFERENCE).read_bytes()
    require(report["reference_manifest_sha256"] == sha(reference), "Execution report reference manifest is stale")
    publication = json.loads(reference)
    require(publication["schema"] == "openc.sh29.reference_manifest.v1", "Unknown reference manifest schema")
    require(report["source_inputs"] == publication["inputs"], "Execution input table differs from reference manifest")
    fingerprint = sha(json.dumps(report["source_inputs"], sort_keys=True, separators=(",", ":")).encode())
    require(report["source_input_fingerprint"] == fingerprint, "Execution input fingerprint differs")
    inputs = records(report["source_inputs"], "execution input")
    for relative, source in sources.items():
        require(relative in inputs and inputs[relative]["sha256"] == sha(source)
                and inputs[relative]["bytes"] == len(source), f"Execution source/fixture differs: {relative}")
    rows = records(report["cases"], "execution command", "name")
    require(all(row["status"] == "PASS" for row in rows.values()), "Execution report contains failed commands")
    expected_names = {f"run-{identifier}-{case['id']}" for identifier, example in examples.items() for case in example["cases"]}
    require({name for name in rows if name.startswith("run-")} == expected_names, "Missing/unknown executed example cases")
    def process_result(row, expected_exit):
        process = row["process"]
        require(process["status"] == "PASS" and process["exit_code"] == row["exit_code"] == expected_exit,
                f"Unsuccessful execution: {row['name']}")
        require(process["job_assigned_before_execution"] is True and process["owned_job_closed"] is True,
                f"Unowned/incomplete execution: {row['name']}")
        require(process["command"] and not process.get("timed_out"), f"Missing/timed-out process: {row['name']}")
    verified = []
    for identifier, example in examples.items():
        if example["mode"] == "native":
            name = "build-" + identifier
            require(name in rows, f"Native example was not built: {identifier}")
            process_result(rows[name], 0)
            command = rows[name]["process"]["command"]
            require(len(command) > 1 and command[1] == "build", f"Not a compiler build: {identifier}")
        for case in example["cases"]:
            row = rows[f"run-{identifier}-{case['id']}"]
            process_result(row, case.get("expected_exit", 0))
            if "stdin" in case:
                supplied = case["stdin"].encode("utf-8")
                require(row["process"].get("stdin_bytes") == len(supplied) and
                        row["process"].get("stdin_sha256") == sha(supplied), f"Executed standard input differs: {identifier}/{case['id']}")
            for stream in ("stdout", "stderr"):
                expected = case.get("expected_" + stream, "")
                require(row[stream] == expected and row[stream + "_sha256"] == sha(expected.encode("utf-8")),
                        f"Executed output differs: {identifier}/{case['id']}: {stream}")
            verified.append({"example_id": identifier, "case_id": case["id"], "status": "PASS",
                             "command_name": row["name"], "exit_code": row["exit_code"]})
    return {"path": str(Path(report_path).resolve()), "sha256": sha(raw), "compiler_sha256": identity,
            "qualification_mode": report.get("qualification_mode"), "example_count": len(examples), "example_case_count": case_count,
            "cases": verified}


def execute_examples(root, executable, output):
    # Lazy import: report consumption is portable and never sets up Windows jobs.
    from verify_sh29_reference import Session, canonical_resources, verify_examples, sha as file_sha
    session = Session(executable, output)
    manifest = root / REFERENCE
    examples_manifest = root / EXAMPLES
    try:
        publication, resources = canonical_resources(root, manifest)
        session.report.update(reference_manifest_sha256=file_sha(manifest),
                              examples_manifest_sha256=file_sha(examples_manifest),
                              source_inputs=publication["inputs"],
                              source_input_fingerprint=sha(json.dumps(publication["inputs"], sort_keys=True, separators=(",", ":")).encode()),
                              qualification_mode="EXAMPLES_ONLY_WITHOUT_OFFLINE")
        verify_examples(session, root, examples_manifest, resources)
        require(file_sha(session.exe) == session.identity == file_sha(executable), "Compiler changed during examples")
        require(file_sha(manifest) == session.report["reference_manifest_sha256"], "Reference manifest changed during examples")
        require(file_sha(examples_manifest) == session.report["examples_manifest_sha256"], "Example manifest changed during examples")
        canonical_resources(root, manifest)
        session.report["status"] = "PASS"
    except BaseException as error:
        session.report.update(status="FAIL", error=repr(error))
        raise
    finally:
        session.report["copied_sha256_after"] = file_sha(session.exe)
        session.save()
    return output / "reference.json"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--example-report", type=Path)
    args = parser.parse_args(argv)
    report = {"schema": "openc.sh30.examples.v1", "status": "FAIL", "verifier_sha256": sha(Path(__file__).read_bytes())}
    try:
        args.output.mkdir(parents=True, exist_ok=False)
    except OSError as error:
        print(str(error))
        return 1
    try:
        root = args.root.resolve(strict=True)
        identity = sha(args.executable.read_bytes())
        report["compiler_sha256"] = identity
        shared, examples, _ = verify_shared_sources(root)
        report["shared_sources"] = shared
        evidence = args.example_report or execute_examples(root, args.executable, args.output / "execution")
        report["execution"] = validate_example_report(root, args.executable, evidence)
        require(sha(args.executable.read_bytes()) == identity, "Candidate compiler changed")
        require(verify_shared_sources(root)[0] == shared, "Shared guide inputs changed during verification")
        report.update(status="PASS", example_count=len(examples), example_case_count=sum(len(example["cases"]) for example in examples.values()),
                      execution_mode="CONSUMED_REFERENCE_REPORT" if args.example_report else "EXECUTED_EXAMPLES_ONLY")
    except (OSError, ValueError, KeyError, TypeError, AssertionError, RuntimeError) as error:
        report["error"] = repr(error)
    (args.output / "examples.json").write_text(json.dumps(report, ensure_ascii=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: report[key] for key in ("schema", "status", "error") if key in report}))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
