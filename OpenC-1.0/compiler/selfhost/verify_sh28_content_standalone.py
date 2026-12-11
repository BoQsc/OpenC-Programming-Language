#!/usr/bin/env python3
"""Copy only the integrated SH-28 compiler; exercise help, templates and modules.

This is an integration gate, not evidence that evaluator/UI milestone scope is
complete. The window fixture is built and its PE import surface checked; use the
separate GUI gate to execute interactive windows. No generated sources/toolchain
are copied into the test directory.
"""
from __future__ import annotations

import argparse
from contextlib import nullcontext
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from sh28_generate_content import SELFHOST
from windows_process_measure import run_measured
from sh28_offline import offline_copied_executable


CAST_TARGET_SOURCE = '''import named.types;
i32 main() {
    u32 word = 2018915346;
    u16 half = 4660;
    u64 wide = 123456789012345;
    types.Record record = types.Record{value = 77};
    unsafe {
        ptr byte word_data = reinterpret(ptr byte, &word);
        ptr byte half_data = reinterpret(ptr byte, &half);
        ptr byte record_data = reinterpret(ptr byte, &record);
        if *reinterpret(ptr const u32, word_data) != word { return 1; }
        if *reinterpret(ptr const u16, half_data) != half { return 2; }
        if (*reinterpret(ptr const types.Record, record_data)).value != 77 { return 3; }
        ptr u64 wide_data = &wide;
        if *cast(ptr const u64, wide_data) != wide { return 4; }
    }
    return 0;
}
'''


def cast_target_fixture(directory: Path, *, imported: bool = True) -> Path:
    directory.mkdir()
    source = CAST_TARGET_SOURCE if imported else CAST_TARGET_SOURCE.replace("import named.types;", "")
    (directory / "main.p").write_text(source, encoding="utf-8")
    (directory / "helper_a.p").write_text("i32 helper_a() { return 1; }\n", encoding="utf-8")
    (directory / "helper_b.p").write_text("i32 helper_b() { return 2; }\n", encoding="utf-8")
    (directory / "record.p").write_text("export struct Record { u32 value; }\n", encoding="utf-8")
    project = directory / "openc.project.json"
    project.write_text(json.dumps({"edition": "OpenC 1.0", "profile": "standard", "target": "windows-x86_64",
        "modules": {"app.main": ["main.p", "helper_a.p", "helper_b.p"], "named.types": ["record.p"]}}, indent=2) + "\n", encoding="utf-8")
    return project


def imported_dlls(path: Path) -> list[str]:
    raw = path.read_bytes()
    pe = struct.unpack_from("<I", raw, 60)[0]
    assert raw[pe:pe + 4] == b"PE\0\0"
    sections, optional_size = struct.unpack_from("<H12xH", raw, pe + 6)
    optional = pe + 24
    assert struct.unpack_from("<H", raw, optional)[0] == 0x20b
    import_rva = struct.unpack_from("<I", raw, optional + 112 + 8)[0]
    rows = []
    for index in range(sections):
        at = optional + optional_size + index * 40
        virtual_size, address, size, offset = struct.unpack_from("<IIII", raw, at + 8)
        rows.append((address, max(virtual_size, size), offset))

    def offset(rva: int) -> int:
        for address, size, start in rows:
            if address <= rva < address + size:
                result = start + rva - address
                assert result < len(raw)
                return result
        raise AssertionError(f"unmapped RVA {rva}")

    if not import_rva:
        return []
    at = offset(import_rva)
    names = []
    for _ in range(128):
        descriptor = struct.unpack_from("<IIIII", raw, at)
        if not any(descriptor):
            return sorted(names)
        start = offset(descriptor[3])
        end = raw.index(b"\0", start)
        names.append(raw[start:end].decode("ascii").lower())
        at += 20
    raise AssertionError("unbounded PE import list")


def verify(compiler: Path, output: Path, *, offline: bool = False) -> dict:
    report = {"schema": "openc.sh28.content_standalone.v1", "status": "FAIL", "commands": []}
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sh28-only-binary-") as temporary:
        base = Path(temporary)
        isolated = base / "foreign workbench"
        isolated.mkdir()
        copied = isolated / "openc.exe"
        shutil.copyfile(compiler, copied)
        assert [p.name for p in isolated.iterdir()] == ["openc.exe"]
        report["compiler_bytes"] = copied.stat().st_size
        report["compiler_sha256"] = hashlib.sha256(copied.read_bytes()).hexdigest()
        assert copied.stat().st_size <= 12582912, "complete executable exceeds 12 MiB"
        isolation = {"status": "NOT_REQUESTED", "network_isolation_asserted": False, "cleanup_verified": False}
        try:
            with (offline_copied_executable(copied, output / "offline") if offline else nullcontext(isolation)) as isolation:
                report["offline"] = isolation
                # No PATH entry points at the source compiler or repository. Keep only
                # system locations; no subprocess compiler/SDK can be found through PATH.
                env = os.environ.copy()
                system_root = env.get("SystemRoot", r"C:\Windows")
                env["PATH"] = str(Path(system_root) / "System32")
                env.pop("OPENC_HOME", None)
                env.pop("OPENC_ROOT", None)

                def command(*arguments: str, expected: int = 0) -> subprocess.CompletedProcess:
                    measured = run_measured([str(copied), *arguments], cwd=isolated, environment=env,
                        sample_interval=.01, max_private_bytes=256 * 1024 * 1024,
                        max_working_set_bytes=64 * 1024 * 1024,
                        max_captured_output_bytes=4 * 1024 * 1024, timeout_seconds=120)
                    completed = subprocess.CompletedProcess([str(copied), *arguments], measured["exit_code"],
                        measured["stdout"].encode("utf-8"), measured["stderr"].encode("utf-8"))
                    observation = {"arguments": list(arguments), "exit_code": completed.returncode,
                                   "stdout": completed.stdout.decode("utf-8", "replace"),
                                   "stderr": completed.stderr.decode("utf-8", "replace"),
                                   "guard": measured}
                    report["commands"].append(observation)
                    # Retain the actual failing observation if an integration assertion
                    # aborts later; never turn a partial run into a PASS report.
                    (output / "content-standalone-result.json").write_text(json.dumps(report, indent=2) + "\n")
                    assert not (measured["memory_limit_exceeded"] or measured["timed_out"] or
                                measured["stdout_truncated"] or measured["stderr_truncated"]), json.dumps(observation, indent=2)
                    assert completed.returncode == expected, json.dumps(observation, indent=2)
                    return completed

                help_result = command("help")
                assert b"OpenC" in help_result.stdout
                rule_index = json.loads((SELFHOST / "sh28_content_manifest.json").read_text())
                rule_entry = next(e for e in rule_index["resources"] if e["path"].endswith("OpenC_Core_Rule_Index.json"))
                rule_bytes = (SELFHOST.parents[1] / rule_entry["origin"]).read_bytes()
                assert len(rule_bytes) == rule_entry["decoded_bytes"]
                assert hashlib.sha256(rule_bytes).hexdigest() == rule_entry["sha256"]
                rules = json.loads(rule_bytes)["rules"]

                binaries = []
                dlls = {}
                cast_project = cast_target_fixture(isolated / "cast targets")
                cast_images = []
                for chunks in (1, 2, 4):
                    executable = isolated / ("cast-targets-" + str(chunks) + ".exe")
                    timing = isolated / ("cast-targets-" + str(chunks) + ".json")
                    command("artifact", "--kind=exe", "--source-chunks=" + str(chunks),
                            "--project=" + str(cast_project), "--output=" + str(executable), "--timings=" + str(timing))
                    selected_chunks = json.loads(timing.read_text())["parallel_source_chunks"]
                    assert selected_chunks == (0 if chunks == 1 else chunks)
                    cast_images.append(executable.read_bytes())
                    binaries.append(("cast-targets-" + str(chunks), executable))
                assert cast_images[0] == cast_images[1] == cast_images[2], "cast-target sequential/chunked PE bytes differ"
                missing_import = cast_target_fixture(isolated / "cast targets missing import", imported=False)
                rejected = isolated / "cast-targets-rejected.exe"
                rejection = command("artifact", "--kind=exe", "--source-chunks=4", "--project=" + str(missing_import),
                                    "--output=" + str(rejected), expected=1)
                assert b"unknown_named_type" in rejection.stdout + rejection.stderr and not rejected.exists()
                report["cast_target_admission"] = {"status": "PASS", "source_chunks": [1, 2, 4],
                    "native_byte_exact": True, "source_local_import_rejection": True,
                    "targets": ["ptr const u32", "ptr const u16", "ptr const u64", "ptr const named.types.Record"]}
                for kind in ("console", "script", "window"):
                    destination = kind + " starter"
                    command("new", destination, "--template=" + kind)
                    directory = isolated / destination
                    expected_files = ["main.p", "openc.project.json"]
                    if kind == "script":
                        expected_files.append("task.p")
                    assert sorted(p.name for p in directory.iterdir()) == expected_files
                    before = {p.name: p.read_bytes() for p in directory.iterdir()}
                    command("new", destination, "--template=" + kind, expected=1)
                    assert {p.name: p.read_bytes() for p in directory.iterdir()} == before
                    project = directory / "openc.project.json"
                    command("check", "--project=" + str(project))
                    if kind == "script":
                        script_result = command("script", str(directory / "task.p"))
                        assert b"OpenC script starter" in script_result.stdout
                    # Hashing is exercised by native test's project/source identity.
                    command("test", "--project=" + str(project), "--no-run")
                    executable = isolated / (kind + ".exe")
                    command("build", "--project=" + str(project), "--output=" + str(executable), "--no-cache")
                    binaries.append((kind, executable))
                    dlls[kind] = imported_dlls(executable)
                    assert set(dlls[kind]) <= {"kernel32.dll", "user32.dll", "gdi32.dll", "advapi32.dll", "shell32.dll", "ole32.dll", "combase.dll"}, dlls[kind]
                    if kind == "window":
                        # The native bridge securely resolves User32 at runtime; it
                        # need not appear in the static import directory.
                        image = executable.read_bytes().lower()
                        assert ("user32.dll" in dlls[kind] or b"user32.dll" in image or
                                "user32.dll".encode("utf-16le") in image)
                    # Formatting operates only on editable files, leaving virtual content alone.
                    command("fmt", "--write", "--project=" + str(project))
                    assert json.loads(project.read_text()) == json.loads(before["openc.project.json"])

                # Explicit project modules win over built-ins/embedded module suggestions.
                override = isolated / "override"
                override.mkdir()
                (override / "main.p").write_text("import windows.window;\ni32 main() { return window.answer(); }\n")
                (override / "local.p").write_text("export i32 answer() { return 91; }\n")
                override_project = override / "openc.project.json"
                override_project.write_text(json.dumps({"modules": {"starter.main": ["main.p"], "windows.window": ["local.p"]}}))
                override_exe = isolated / "override.exe"
                command("build", "--project=" + str(override_project), "--output=" + str(override_exe), "--no-cache")
                binaries.append(("override", override_exe))

                # Same-name files cannot shadow an explicit virtual resource; invalid
                # paths fail and must not fall through to an on-disk companion tree.
                hostile = isolated / "bad.project.json"
                hostile.write_text(json.dumps({"modules": {"starter.main": ["@openc/../main.p"]}}))
                command("check", "--project=" + str(hostile), expected=1)
                hostile.write_text(json.dumps({"modules": {"starter.main": ["@openc/not-present.p"]}}))
                command("check", "--project=" + str(hostile), expected=1)

                # A fresh directory contains only produced EXEs; no openc.exe, library
                # source, SDK, helper executable or runtime DLL accompanies them.
                independent = base / "independent programs"
                independent.mkdir()
                for kind, executable in binaries:
                    target = independent / executable.name
                    shutil.copyfile(executable, target)
                    if kind != "window":
                        result = subprocess.run([str(target)], cwd=independent, env=env, capture_output=True, timeout=20,
                                                creationflags=subprocess.CREATE_NO_WINDOW)
                        assert result.returncode == (91 if kind == "override" else 0)
                        if kind == "console":
                            assert b"Hello from OpenC!" in result.stdout
                        if kind == "script":
                            assert b"OpenC script starter" in result.stdout
                assert all(p.suffix == ".exe" for p in independent.iterdir())
                # Allow only explicit user projects, their build records/cache, and the
                # compiler/programs; an install directory must never appear.
                assert not (isolated / "standard_library").exists()
                assert not (isolated / "runtime").exists()
                report["generated_imports"] = dlls
                report["window_execution"] = "separate GUI gate required"
                report["templates"] = "PASS"
                report["module_precedence"] = "PASS"
                report["virtual_path_rejection"] = "PASS"
                report["independent_programs"] = "PASS"
                # Keep independent template/build evidence even when explain wiring is
                # incomplete; the overall gate still fails on any explain failure.
                explained = command("explain", rules[0]["id"])
                assert rules[0]["id"].encode() in explained.stdout
                command("explain", "OPENC-NONEXISTENT-SH28-VERIFY", expected=2)
                report["status"] = "PASS"
            if offline and (isolation.get("status") != "PASS" or not isolation.get("cleanup_verified")):
                raise RuntimeError("offline isolation/cleanup did not pass")
        finally:
            evidence = output / "offline/report.json"
            if offline and evidence.is_file():
                isolation = json.loads(evidence.read_text(encoding="utf-8"))
            report["offline"] = isolation
            report["network_isolation_asserted"] = isolation.get("network_isolation_asserted") is True
            if offline and isolation.get("status") != "PASS":
                report["status"] = "FAIL"
            (output / "content-standalone-result.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=SELFHOST.parents[1] / "build-output/sh28-content-standalone")
    parser.add_argument("--offline", action="store_true", help="require exact-copy outbound denial and verified cleanup")
    args = parser.parse_args()
    report = verify(args.compiler.resolve(strict=True), args.output.resolve(), offline=args.offline)
    (args.output / "content-standalone-result.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: value for key, value in report.items() if key != "commands"}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
