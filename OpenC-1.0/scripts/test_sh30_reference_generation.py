"""Exercise the SH30 generator and independent verifier without canonical writes.

All mutations and output writes happen in temporary trees. --synthetic-templates
allows development before the three authored guides exist; that mode is recorded
explicitly and does not qualify the production guide prose or execute examples.
"""
from __future__ import annotations

import argparse
from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from unittest.mock import patch

import generate_sh30_guides as generation

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "compiler/selfhost"))
import verify_sh30_examples as verification

MANIFEST = "docs/reference/sh30_guides.json"
EXAMPLES = "docs/sh29_examples/manifest.json"
NAMES = ("PRACTICAL_GUIDE", "FOUNDATIONS", "ENGINEERING_PRACTICES")
OUTPUTS = {MANIFEST, *(f"docs/{name}.md" for name in NAMES)}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def write_outputs(root, outputs):
    for relative, raw in outputs.items():
        target = root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)


def snapshot(root):
    return {path.relative_to(root).as_posix(): path.read_bytes() for path in root.rglob("*") if path.is_file()}


def check(root):
    """Use the real CLI parser, including --root; never replace generate()."""
    stdout, stderr = io.StringIO(), io.StringIO()
    before = snapshot(root)
    with patch.object(sys, "argv", [str(generation.__file__), "--check", "--root", str(root)]), \
            redirect_stdout(stdout), redirect_stderr(stderr):
        code = generation.main()
    assert snapshot(root) == before, "--check wrote to its input tree"
    return {"exit_code": code, "stdout": stdout.getvalue(), "stderr": stderr.getvalue()}


def make_fixture(root, fixture, synthetic):
    examples = json.loads((root / EXAMPLES).read_bytes())["examples"]
    paths = {EXAMPLES, "scripts/generate_sh30_guides.py"}
    for example in examples:
        paths.update(f"docs/sh29_examples/{example['directory']}/{relative}" for relative in example["resource_files"])
    if not synthetic:
        paths.update(f"docs/sh30/authoring/{name}.md.in" for name in NAMES)
    for relative in sorted(paths, reverse=True):
        target = fixture / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / relative, target)
    if synthetic:
        # A small independently authored consumer of the documented token API.
        practical = "# Practical guide test fixture\n\n"
        for example in examples:
            practical += f"## {example['id']}\n\n{{{{example:{example['id']}/{example['source']}}}}}\n\n{{{{cases:{example['id']}}}}}\n\n"
        templates = {"PRACTICAL_GUIDE": practical,
                     "FOUNDATIONS": "# Foundations test fixture\n\n{{example:hello/main.p}}\n\n{{cases:hello}}\n",
                     "ENGINEERING_PRACTICES": "# Engineering test fixture\n\n{{example:cleanup/main.p}}\n\n{{cases:cleanup}}\n"}
        for name, text in templates.items():
            target = fixture / f"docs/sh30/authoring/{name}.md.in"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(text.encode("utf-8"))
    return paths


def assert_contract(fixture, outputs):
    assert set(outputs) == OUTPUTS, "Output paths differ from the fixed public contract"
    assert all(isinstance(value, bytes) for value in outputs.values())
    document = json.loads(outputs[MANIFEST])
    assert document["schema"] == "openc.sh30.guides.v1"
    assert document["reference_first"] == ["reference", "practical-guide"]
    expected_examples = json.loads((fixture / EXAMPLES).read_bytes())["examples"]
    assert document["example_count"] == len(expected_examples) and document["example_case_count"] == sum(len(example["cases"]) for example in expected_examples)
    assert document["execution_verified"] is False, "Generation must not invent execution evidence"
    assert {row["path"] for row in document["outputs"]} == OUTPUTS - {MANIFEST}
    for row in document["outputs"]:
        assert row["sha256"] == sha(outputs[row["path"]]) and row["bytes"] == len(outputs[row["path"]])
    for raw in outputs.values():
        raw.decode("utf-8")
        assert b"\r" not in raw and not raw.startswith(b"\xef\xbb\xbf")
    write_outputs(fixture, outputs)
    # This separate consumer parses whole fenced files, each case's arguments,
    # streams, fixtures, output files, absent files, and source/hash provenance.
    shared, examples, _ = verification.verify_shared_sources(fixture)
    assert shared["inclusions"] and shared["cases"] and len(examples) == len(expected_examples)
    return document


def run_tests(root, synthetic, report):
    with tempfile.TemporaryDirectory(prefix="sh30-generation-") as temporary:
        fixture = Path(temporary) / "source A 世界"
        fixture.mkdir()
        originals = make_fixture(root, fixture, synthetic)
        canonical_before = {relative: (root / relative).read_bytes() for relative in originals}
        canonical_outputs = {relative: (root / relative).read_bytes() if (root / relative).is_file() else None for relative in OUTPUTS}
        first = generation.generate(fixture)
        baseline = snapshot(fixture)
        assert generation.generate(fixture) == first
        assert snapshot(fixture) == baseline, "generate(root) wrote files"
        manifest = assert_contract(fixture, first)
        assert check(fixture)["exit_code"] == 0
        report["cases"].append({"name": "deterministic-whole-files-and-all-results", "status": "PASS"})

        # A relocated tree with reverse insertion order and fresh interpreters
        # tests determinism across process hash seeds, not merely two calls.
        relocated = Path(temporary) / "source B"
        for relative, raw in reversed(list(snapshot(fixture).items())):
            target = relocated / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
        assert generation.generate(relocated) == first, "Generation depends on absolute root or file insertion order"
        program = ("import hashlib,json,sys; from pathlib import Path; "
                   "sys.path.insert(0,sys.argv[1]); import generate_sh30_guides as g; "
                   "print(json.dumps({k:hashlib.sha256(v).hexdigest() for k,v in g.generate(Path(sys.argv[2])).items()},sort_keys=True))")
        expected = {key: sha(raw) for key, raw in first.items()}
        for seed in ("1", "173"):
            env = dict(os.environ, PYTHONHASHSEED=seed, PYTHONDONTWRITEBYTECODE="1")
            result = subprocess.run([sys.executable, "-c", program, str(Path(generation.__file__).parent), str(relocated)],
                                    capture_output=True, timeout=30, env=env,
                                    creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
            assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
            assert json.loads(result.stdout) == expected, "Generation depends on process hash seed"
        report["cases"].append({"name": "relocated-reordered-cross-process-determinism", "status": "PASS"})

        def mutate_manifest(raw, edit):
            value = json.loads(raw)
            edit(value)
            return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")

        def drift(name, relative, mutation, changed_document=None):
            target = fixture / relative
            before = target.read_bytes()
            row = {"name": name, "input": relative, "status": "FAIL"}
            report["cases"].append(row)
            try:
                target.write_bytes(mutation(before))
                observed = check(fixture)
                assert observed["exit_code"] == 1, (name, "Stale output was accepted", observed)
                changed = generation.generate(fixture)
                assert changed[MANIFEST] != first[MANIFEST], "Input drift did not affect provenance"
                if changed_document:
                    assert changed[changed_document] != first[changed_document], "Consumer did not change with its source"
                assert_contract(fixture, changed)
                assert check(fixture)["exit_code"] == 0, "Regenerated fixture did not recover"
                row.update(status="PASS", stale_check=observed)
            finally:
                target.write_bytes(before)
                write_outputs(fixture, first)
            assert check(fixture)["exit_code"] == 0

        drift("canonical-source-drift", "docs/sh29_examples/hello/main.p",
              lambda raw: raw + b"// Whole-file drift sentinel: SH30\n", "docs/PRACTICAL_GUIDE.md")
        drift("literal-braces-in-canonical-source", "docs/sh29_examples/hello/main.p",
              lambda raw: raw + b'// Canonical braces: "{{" and "}}"\n', "docs/PRACTICAL_GUIDE.md")
        drift("whole-file-trailing-newlines", "docs/sh29_examples/hello/main.p",
              lambda raw: raw + b"\n\n", "docs/PRACTICAL_GUIDE.md")
        drift("authored-prose-drift", "docs/sh30/authoring/FOUNDATIONS.md.in",
              lambda raw: raw + b"\nSH30 authored prose drift sentinel.\n", "docs/FOUNDATIONS.md")
        drift("file-fixture-drift", "docs/sh29_examples/report/input.txt", lambda raw: raw + b"fixture drift\n")
        drift("expected-stream-drift", EXAMPLES,
              lambda raw: mutate_manifest(raw, lambda doc: next(e for e in doc["examples"] if e["id"] == "hello")["cases"][0].update(expected_stdout="Changed 世界🙂\n")),
              "docs/PRACTICAL_GUIDE.md")
        drift("literal-braces-and-trailing-newlines-in-results", EXAMPLES,
              lambda raw: mutate_manifest(raw, lambda doc: next(e for e in doc["examples"] if e["id"] == "hello")["cases"][0].update(expected_stdout="{{ literal }}\n\n\n")),
              "docs/PRACTICAL_GUIDE.md")
        drift("expected-output-file-drift", EXAMPLES,
              lambda raw: mutate_manifest(raw, lambda doc: next(e for e in doc["examples"] if e["id"] == "cleanup")["cases"][0]["expected_files"][0].update(text="Changed result\n")),
              "docs/PRACTICAL_GUIDE.md")
        drift("inline-input-fixture-drift", EXAMPLES,
              lambda raw: mutate_manifest(raw, lambda doc: next(e for e in doc["examples"] if e["id"] == "report")["cases"][1]["fixture_files"][0].update(text="Changed fixture 世界")),
              "docs/PRACTICAL_GUIDE.md")

        template = fixture / "docs/sh30/authoring/FOUNDATIONS.md.in"
        def rejected(name, suffix):
            before = template.read_bytes()
            row = {"name": name, "status": "FAIL"}
            report["cases"].append(row)
            try:
                template.write_bytes(before + b"\n" + suffix.encode("utf-8") + b"\n")
                observed = check(fixture)
                assert observed["exit_code"] == 1 and observed["stderr"].strip(), (name, observed)
                try:
                    generation.generate(fixture)
                except (ValueError, KeyError, OSError):
                    pass
                else:
                    raise AssertionError(name + ": ordinary generation accepted invalid input")
                row.update(status="PASS", rejected_check=observed)
            finally:
                template.write_bytes(before)
            assert check(fixture)["exit_code"] == 0

        for name, suffix in (
            ("unknown-example", "{{example:sh30-unknown/main.p}}"),
            ("unknown-case-example", "{{cases:sh30-unknown}}"),
            ("unallowlisted-file", "{{example:hello/not-allowlisted.p}}"),
            ("parent-path-include", "{{example:hello/../cleanup/main.p}}"),
            ("absolute-path-include", "{{example:hello//main.p}}"),
            ("windows-path-include", "{{example:hello/C:/private/main.p}}"),
            ("backslash-path-include", "{{example:hello/..\\cleanup\\main.p}}"),
            ("unknown-token", "{{source:hello/main.p}}"),
            ("malformed-token", "{{example:hello/main.p}"),
            ("case-path-token", "{{cases:hello/main.p}}"),
        ):
            rejected(name, suffix)

        for relative in ("docs/sh30/authoring/ORPHAN.md.in", "docs/sh30/authoring/SH30_ORPHAN.txt"):
            orphan = fixture / relative
            orphan.write_bytes(b"orphan authored output declaration\n")
            try:
                observed = check(fixture)
                assert observed["exit_code"] == 1, "Orphan authoring/output declaration was accepted"
                report["cases"].append({"name": "orphan-output-declaration-" + orphan.suffix, "status": "PASS", "rejected_check": observed})
            finally:
                orphan.unlink()

        # Check must reject both missing and tampered bytes in every fixed output.
        for relative in sorted(OUTPUTS):
            target = fixture / relative
            for kind in ("missing", "stale"):
                try:
                    if kind == "missing":
                        target.unlink()
                    else:
                        target.write_bytes(first[relative] + b"\nSH30 stale output\n")
                    observed = check(fixture)
                    assert observed["exit_code"] == 1, (kind, relative, observed)
                    report["cases"].append({"name": kind + "-output-" + target.name, "status": "PASS"})
                finally:
                    target.write_bytes(first[relative])

        # Update the output hash after truncating an include: a hash-only check
        # would PASS, but the independent whole-file consumer must still reject.
        hello = (fixture / "docs/sh29_examples/hello/main.p").read_bytes()
        original_page = first["docs/PRACTICAL_GUIDE.md"]
        assert hello in original_page
        changed_page = original_page.replace(hello, hello.split(b"\n", 1)[0] + b"\n", 1)
        forged = json.loads(first[MANIFEST])
        row = next(row for row in forged["outputs"] if row["path"] == "docs/PRACTICAL_GUIDE.md")
        row.update(sha256=sha(changed_page), bytes=len(changed_page))
        write_outputs(fixture, {"docs/PRACTICAL_GUIDE.md": changed_page, MANIFEST: json.dumps(forged).encode("utf-8")})
        try:
            try:
                verification.verify_shared_sources(fixture)
            except ValueError as error:
                assert "Whole canonical file absent" in str(error), error
            else:
                raise AssertionError("Truncated source passed after its output hash was updated")
            report["cases"].append({"name": "reject-partial-file-even-with-current-output-hash", "status": "PASS"})
        finally:
            write_outputs(fixture, first)

        # Omit an error case while keeping the page and manifest hash consistent.
        changed_page = original_page.replace(b"usage: greet NAME\n", b"invented result\n", 1)
        assert changed_page != original_page
        forged = json.loads(first[MANIFEST])
        row = next(row for row in forged["outputs"] if row["path"] == "docs/PRACTICAL_GUIDE.md")
        row.update(sha256=sha(changed_page), bytes=len(changed_page))
        write_outputs(fixture, {"docs/PRACTICAL_GUIDE.md": changed_page, MANIFEST: json.dumps(forged).encode("utf-8")})
        try:
            try:
                verification.verify_shared_sources(fixture)
            except ValueError as error:
                assert "Expected stream differs" in str(error), error
            else:
                raise AssertionError("Invented expected output passed after its output hash was updated")
            report["cases"].append({"name": "reject-invented-result-even-with-current-output-hash", "status": "PASS"})
        finally:
            write_outputs(fixture, first)

        assert check(fixture)["exit_code"] == 0
        assert generation.generate(fixture) == first
        assert all((root / relative).read_bytes() == raw for relative, raw in canonical_before.items()), "Canonical inputs changed concurrently"
        for relative, raw in canonical_outputs.items():
            target = root / relative
            assert (target.read_bytes() if target.is_file() else None) == raw, "Canonical output changed concurrently"
        report["canonical_writes"] = False
        report["input_fingerprint"] = sha(json.dumps(manifest["inputs"], sort_keys=True).encode("utf-8"))


def run_report_probes(root, executable, example_report, report):
    """Use a real supplied execution report; never synthesize execution success."""
    verified = verification.validate_example_report(root, executable, example_report)
    expected_examples = json.loads((root / EXAMPLES).read_bytes())["examples"]
    assert verified["example_count"] == len(expected_examples) and verified["example_case_count"] == sum(len(example["cases"]) for example in expected_examples)
    source = Path(example_report).read_bytes()
    report["example_report_sha256"] = sha(source)
    report["cases"].append({"name": "consume-real-same-candidate-all-case-report", "status": "PASS"})
    def run_row(doc):
        return next(row for row in doc["cases"] if row["name"] == "run-hello-unicode-greeting")
    def input_row(doc, path):
        return next(row for row in doc["source_inputs"] if row["path"] == path)
    def stdin_run(doc):
        return next(row for row in doc["cases"] if row["name"].startswith("run-") and "stdin_bytes" in row["process"])
    mutations = [
        ("failed-reference-report", lambda doc: doc.update(status="FAIL")),
        ("different-candidate", lambda doc: doc.update(compiler_sha256="0" * 64)),
        ("changed-candidate-after-run", lambda doc: doc.update(copied_sha256_after="0" * 64)),
        ("inventory-without-execution", lambda doc: doc.update(cases=[])),
        ("missing-run-with-unchanged-count", lambda doc: doc.update(cases=[row for row in doc["cases"] if row["name"] != "run-hello-unicode-greeting"])),
        ("duplicate-run", lambda doc: doc["cases"].append(run_row(doc))),
        ("failed-run", lambda doc: run_row(doc).update(status="FAIL")),
        ("wrong-exit", lambda doc: run_row(doc).update(exit_code=7)),
        ("unowned-process", lambda doc: run_row(doc)["process"].update(job_assigned_before_execution=False)),
        ("unclosed-process", lambda doc: run_row(doc)["process"].update(owned_job_closed=False)),
        ("invented-stream", lambda doc: run_row(doc).update(stdout="invented\n", stdout_sha256=sha(b"invented\n"))),
        ("wrong-stream-hash", lambda doc: run_row(doc).update(stdout_sha256="0" * 64)),
        ("wrong-stdin-hash", lambda doc: stdin_run(doc)["process"].update(stdin_sha256="0" * 64)),
        ("wrong-stdin-length", lambda doc: stdin_run(doc)["process"].update(stdin_bytes=99999)),
        ("missing-native-build", lambda doc: doc.update(cases=[row for row in doc["cases"] if row["name"] != "build-hello"])),
        ("stale-source", lambda doc: input_row(doc, "docs/sh29_examples/hello/main.p").update(sha256="0" * 64)),
        ("stale-fixture", lambda doc: input_row(doc, "docs/sh29_examples/report/input.txt").update(sha256="0" * 64)),
        ("stale-example-manifest", lambda doc: doc.update(examples_manifest_sha256="0" * 64)),
    ]
    with tempfile.TemporaryDirectory(prefix="sh30-report-negative-") as temporary:
        target = Path(temporary) / "reference.json"
        for name, mutation in mutations:
            document = json.loads(source)
            mutation(document)
            target.write_bytes(json.dumps(document, ensure_ascii=True).encode("utf-8"))
            try:
                verification.validate_example_report(root, executable, target)
            except (ValueError, KeyError, TypeError):
                pass
            else:
                raise AssertionError("Invalid execution evidence accepted: " + name)
            report["cases"].append({"name": "reject-report-" + name, "status": "PASS"})
    assert Path(example_report).read_bytes() == source, "Supplied execution evidence was modified"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--synthetic-templates", action="store_true")
    parser.add_argument("--example-report", type=Path, help="optional real same-candidate report for consumer negative probes")
    parser.add_argument("--executable", type=Path, help="candidate corresponding to --example-report (never launched)")
    args = parser.parse_args(argv)
    if bool(args.example_report) != bool(args.executable):
        parser.error("--example-report and --executable must be supplied together")
    report = {"schema": "openc.sh30.generation_regressions.v1", "status": "FAIL", "cases": [],
              "authoring_mode": "SYNTHETIC_TEMPLATES" if args.synthetic_templates else "CANONICAL_TEMPLATES",
              "test_script_sha256": sha(Path(__file__).read_bytes()),
              "generator_sha256": sha(Path(generation.__file__).read_bytes()),
              "verifier_sha256": sha(Path(verification.__file__).read_bytes()), "executes_examples": False}
    try:
        run_tests(args.root.resolve(strict=True), args.synthetic_templates, report)
        if args.example_report:
            run_report_probes(args.root.resolve(strict=True), args.executable, args.example_report, report)
        report["status"] = "PASS"
    except (OSError, ValueError, KeyError, TypeError, AssertionError, RuntimeError, subprocess.SubprocessError) as error:
        report["error"] = repr(error)
    if args.output:
        args.output.mkdir(parents=True, exist_ok=False)
        (args.output / "generation-tests.json").write_text(json.dumps(report, ensure_ascii=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, ensure_ascii=True))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
