"""Generate SH-30 reading paths from authored prose and canonical tested examples.

No execution result is invented here: expected results come from the example
manifest and are bound to actual same-candidate execution during qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
AUTHORING = "docs/sh30/authoring"
EXAMPLES = "docs/sh29_examples"
EXAMPLE_MANIFEST = EXAMPLES + "/manifest.json"
MANIFEST = "docs/reference/sh30_guides.json"
DOCUMENTS = ("PRACTICAL_GUIDE", "FOUNDATIONS", "ENGINEERING_PRACTICES")
TOKEN = re.compile(r"\{\{(example|cases):([^{}\r\n]+)\}\}")


def normalized(raw: bytes) -> bytes:
    value = raw.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    if "\0" in value:raise ValueError("NUL in guide input")
    return value.encode("utf-8")


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def encoded(value) -> bytes:
    return (json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def relative(value: str) -> str:
    if not value or "\\" in value or ":" in value or any(p in ("", ".", "..") for p in value.split("/")):
        raise ValueError("unsafe guide/example path: " + value)
    if PurePosixPath(value).is_absolute():raise ValueError("absolute guide/example path")
    return value


def fenced(value: str, language: str) -> str:
    runs = [len(m[0]) for m in re.finditer(r"`+", value)]
    mark = "`" * max(3, max(runs, default=0) + 1)
    return mark + language + "\n" + value + ("" if value.endswith("\n") else "\n") + mark


def generate(root: Path = ROOT) -> dict[str, bytes]:
    root = Path(root).resolve(strict=True)
    inputs, outputs, inclusions, cases = {}, {}, [], []
    def read(path):
        target = (root / relative(path)).resolve(strict=True)
        if not target.is_relative_to(root):raise ValueError("input escapes source root")
        data = normalized(target.read_bytes())
        inputs[path] = {"path":path,"sha256":sha(data),"bytes":len(data)}
        return data
    read("scripts/generate_sh30_guides.py")
    raw_manifest = read(EXAMPLE_MANIFEST)
    manifest = json.loads(raw_manifest)
    if manifest.get("schema") != "openc.sh29.examples.v1":raise ValueError("unknown example manifest schema")
    examples = {}
    for example in manifest["examples"]:
        identifier = example["id"]
        if not re.fullmatch(r"[A-Za-z0-9._-]+",identifier) or identifier in examples:
            raise ValueError("duplicate or invalid example ID")
        folder = relative(example["directory"])
        files = example["resource_files"]
        if len(set(files)) != len(files) or example["source"] not in files:
            raise ValueError("invalid example allowlist")
        for path in files:read(EXAMPLES + "/" + folder + "/" + relative(path))
        seen = set()
        for case in example["cases"]:
            if "stdin" in case and not isinstance(case["stdin"],str):raise ValueError("standard input must be UTF-8 text")
            if not case.get("id") or case["id"] in seen:raise ValueError("duplicate or missing case ID")
            seen.add(case["id"])
            if not all(k in case for k in ("expected_stdout", "expected_exit")):
                raise ValueError("example case lacks expected results")
            for fixture in case.get("fixture_files", []):
                relative(fixture["path"])
                if ("source" in fixture) == ("text" in fixture):raise ValueError("invalid example fixture")
                if "source" in fixture and fixture["source"] not in files:raise ValueError("fixture omitted from allowlist")
            for result in case.get("expected_files", []):relative(result["path"])
            for absent in case.get("absent_files", []):relative(absent)
        if not seen:raise ValueError("example has no executable cases")
        examples[identifier] = example
    expected_templates = {name + ".md.in" for name in DOCUMENTS}
    actual_templates = {p.name for p in (root / AUTHORING).iterdir() if p.is_file()}
    if actual_templates != expected_templates:raise ValueError("missing or orphaned guide authoring input")
    for name in DOCUMENTS:
        origin = AUTHORING + "/" + name + ".md.in"
        document = "docs/" + name + ".md"
        template = read(origin).decode("utf-8")
        residue = TOKEN.sub("", template)
        if "{{" in residue or "}}" in residue:raise ValueError("unknown or unresolved guide inclusion")
        def substitute(match):
            kind, argument = match.groups()
            identifier, separator, path = argument.partition("/")
            if identifier not in examples:raise ValueError("unknown example ID: " + identifier)
            example = examples[identifier]
            if kind == "example":
                if not separator or relative(path) not in example["resource_files"]:
                    raise ValueError("example include is not allowlisted: " + argument)
                canonical = EXAMPLES + "/" + example["directory"] + "/" + path
                data = read(canonical)
                inclusions.append({"document":document,"example_id":identifier,"path":canonical,
                                   "relative_path":path,"sha256":sha(data)})
                language = "openc" if path.endswith(".p") else "json" if path.endswith(".json") else "text"
                link = "sh29_examples/" + example["directory"] + "/" + path
                return "[Canonical source: " + argument + "](" + link + ")\n\n" + fenced(data.decode("utf-8"),language)
            if separator:raise ValueError("case include takes an example ID only")
            records = example["cases"]
            cases.append({"document":document,"example_id":identifier,"case_ids":[c["id"] for c in records],
                          "manifest_sha256":sha(raw_manifest),
                          "case_sha256":{c["id"]:sha(encoded(c)) for c in records}})
            lines = ["Expected cases from the shared example manifest (execution is verified separately)."]
            for case in records:
                lines += ["", "**" + identifier + "/" + case["id"] + "**", "",
                          "Arguments: `" + json.dumps(case.get("args",example.get("args",[])),ensure_ascii=False) + "`. Exit: `" + str(case["expected_exit"]) + "`."]
                if case.get("fixture_files"):
                    lines += ["", "Input fixtures:", fenced(json.dumps(case["fixture_files"],ensure_ascii=False,indent=2),"json")]
                if "stdin" in case:
                    lines += ["", "Standard input:", fenced(json.dumps(case["stdin"],ensure_ascii=False),"json")]
                for key,label in (("expected_stdout","Standard output"),("expected_stderr","Standard error")):
                    value = case.get(key, "")
                    lines += ["", label + (":" if value else ": empty.")]
                    if value:lines += [fenced(value,"text")]
                if case.get("expected_files"):
                    lines += ["", "Expected output files:", fenced(json.dumps(case["expected_files"],ensure_ascii=False,indent=2),"json")]
                if case.get("absent_files"):
                    lines += ["", "Files that must stay absent: `" + json.dumps(case["absent_files"],ensure_ascii=False) + "`."]
            return "\n".join(lines)
        rendered = TOKEN.sub(substitute, template)
        if not any(row["document"] == document for row in inclusions):raise ValueError("guide lacks a canonical source inclusion")
        if not any(row["document"] == document for row in cases):raise ValueError("guide lacks shared expected cases")
        header = "<!-- Generated by scripts/generate_sh30_guides.py; edit " + origin + ". -->\n"
        outputs[document] = (header + rendered.rstrip() + "\n").encode("utf-8")
    practical = "docs/PRACTICAL_GUIDE.md"
    for records in (inclusions,cases):
        if {r["example_id"] for r in records if r["document"]==practical} != set(examples):
            raise ValueError("practical guide must cover every canonical example")
    practical_paths = {r["path"] for r in inclusions if r["document"]==practical}
    reference_paths = {r["path"] for r in inclusions if r["document"]!=practical}
    shared = sorted(practical_paths & reference_paths)
    if not shared:raise ValueError("reading paths do not share canonical source")
    outputs[MANIFEST] = encoded({"schema":"openc.sh30.guides.v1","producer":"scripts/generate_sh30_guides.py",
        "normalization":"UTF-8 without BOM; LF","reference_first":["reference","practical-guide"],
        "inputs":sorted(inputs.values(),key=lambda r:r["path"]),
        "outputs":[{"path":p,"bytes":len(b),"sha256":sha(b)} for p,b in sorted(outputs.items())],
        "inclusions":inclusions,"cases":cases,"shared_source_paths":shared,
        "example_count":len(examples),"example_case_count":sum(len(e["cases"]) for e in examples.values()),
        "execution_verified":False})
    return outputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root",type=Path,default=ROOT)
    parser.add_argument("--check",action="store_true")
    args = parser.parse_args()
    try:
        outputs = generate(args.root);stale=[]
        for path,data in outputs.items():
            target=args.root/path
            if args.check:
                if not target.is_file() or target.read_bytes()!=data:stale.append(path)
            else:target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
        if stale:raise ValueError("stale SH30 guide outputs: " + ", ".join(stale))
        print(json.dumps({"status":"PASS","documents":len(DOCUMENTS),"mode":"check" if args.check else "generate"}))
        return 0
    except (OSError,ValueError,KeyError) as error:
        print("SH30 guides: " + str(error),file=sys.stderr);return 1


if __name__ == "__main__":sys.exit(main())
