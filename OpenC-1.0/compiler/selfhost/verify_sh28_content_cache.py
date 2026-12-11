#!/usr/bin/env python3
"""Build the bounded cache emitter and verify concurrent DLL/PE/COFF storage."""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import ctypes
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import threading

from sh28_generate_content import ROOT, SELFHOST
from verify_sh28_content import SUPPORT
from windows_process_measure import run_measured


PROBE = r'''
usize compiler_live_allocation_bytes() { return 0; }
export unsafe usize cache_touch() {
    ptr byte table = sh38_content_cache_acquire();
    if table == null { return 0; }
    usize address = memory.load_usize(reinterpret(ptr byte, &table));
    if address % 8 != 0 { sh28_content_cache_release(); return 0; }
    usize count = read_usize(table, 3056);
    if count == 0 {
        usize at = 0;
        while at < 3072 {
            if *(table + at) != cast(byte, 0) { sh28_content_cache_release(); return 0; }
            at = at + 1;
        }
    }
    write_usize(table, 3056, count + 1);
    sh28_content_cache_release();
    return address;
}
export unsafe usize cache_count() {
    ptr byte table = sh38_content_cache_acquire();
    if table == null { return 0; }
    usize count = read_usize(table, 3056);
    sh28_content_cache_release();
    return count;
}
export unsafe usize content_probe(usize id) {
    if id >= sh28_content_count() { return 0; }
    text value;
    status read = sh28_content_read(sh28_content_path(id), out value);
    if !read.ok { return 0; }
    if text.byte_length(value) != sh28_content_decoded_bytes(id) { return 0; }
    return read_usize(reinterpret(ptr byte, &value), 0);
}
export unsafe usize cache_fault_cycle() {
    if content_probe(0) == 0 { return 0; }
    ptr byte table = sh38_content_cache_acquire();
    usize expected = read_usize(table, 8);
    write_usize(table, 8, expected + 1);
    sh28_content_cache_release();
    text invalid;
    status corrupt = sh28_content_read(sh28_content_path(0), out invalid);
    // This reacquisition hangs if the failure path leaked the lock.
    ptr byte restored = sh38_content_cache_acquire();
    write_usize(restored, 8, expected);
    sh28_content_cache_release();
    if corrupt.code != 3 { return 0; }
    return content_probe(0);
}
export usize cache_live_bytes() { return compiler_live_allocation_bytes(); }
export usize cache_resource_count() { return sh28_content_count(); }
export usize cache_resource_bytes() { return sh28_content_total_decoded_bytes(); }
unsafe i32 main() {
    usize address = cache_touch();
    if address == 0 || cache_count() != 1 { return 1; }
    usize id = 0;
    while id < sh28_content_count() {
        if content_probe(id) == 0 { return 2; }
        id = id + 1;
    }
    if cache_fault_cycle() == 0 { return 3; }
    if cache_live_bytes() != 3072 + sh28_content_total_decoded_bytes() + sh28_content_count() { return 4; }
    io.println("SH28-CACHE PASS");
    return 0;
}
'''


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(command: list[str], output: Path, label: str, timeout: int = 180) -> subprocess.CompletedProcess:
    measurement = run_measured(command, cwd=output, sample_interval=.01,
        max_private_bytes=256 * 1024 * 1024, max_working_set_bytes=64 * 1024 * 1024,
        max_captured_output_bytes=4 * 1024 * 1024, timeout_seconds=timeout)
    (output / (label + ".guard.json")).write_text(json.dumps(measurement, indent=2) + "\n")
    completed = subprocess.CompletedProcess(command, measurement["exit_code"],
        measurement["stdout"].encode("utf-8"), measurement["stderr"].encode("utf-8"))
    (output / (label + ".stdout")).write_bytes(completed.stdout)
    (output / (label + ".stderr")).write_bytes(completed.stderr)
    assert not (measurement["memory_limit_exceeded"] or measurement["timed_out"] or
                measurement["stdout_truncated"] or measurement["stderr_truncated"]), f"{label}: guarded run failed"
    assert completed.returncode == 0, f"{label}: {(completed.stdout + completed.stderr).decode('utf-8', 'replace')[-6000:]}"
    return completed


def prepare_compiler(base_project: Path, output: Path) -> Path:
    """Use frozen platform input; replace only inventoried cache-related files.

    The private dispatch injection is made in the test snapshot, never in the
    main agent's live intrinsic source. It also permits testing before that
    agent integrates the one-line dispatch call.
    """
    frozen = output / "compiler-source"
    frozen.mkdir(parents=True, exist_ok=True)
    project = json.loads(base_project.read_text())
    modules = {}
    replacements = {"backend_native_image.p", "backend_coff_writer.p", "backend_coff_link.p"}
    for module, paths in project["modules"].items():
        modules[module] = []
        for relative in paths:
            original = (base_project.parent / relative).resolve()
            if original.name in replacements:
                original = SELFHOST / "source" / original.name
            data = original.read_bytes()
            if original.name == "backend_native_scalar_intrinsic.p":
                source = data.decode("utf-8-sig")
                if "if sh28_content_native_intrinsic(" not in source:
                    anchor = "    bool identity_start ="
                    assert anchor in source
                    source = source.replace(anchor,
                        "    if sh28_content_native_intrinsic(context, call_span, function, instruction, result) { return true; }\n" + anchor, 1)
                data = source.encode()
            target = frozen / original.name
            target.write_bytes(data)
            modules[module].append(target.as_posix())
    backend = frozen / "sh28_content_backend.p"
    backend.write_bytes((SELFHOST / "source/sh28_content_backend.p").read_bytes())
    modules["openc.selfhost.main"].append(backend.as_posix())
    project["modules"] = modules
    path = output / "compiler.project.json"
    path.write_text(json.dumps(project, indent=2))
    return path


def prepare_probe(output: Path, source_root: Path) -> Path:
    source = output / "cache_probe.p"
    # Keep shared low-level helpers, but use the cache test's entry point.
    source.write_text(SUPPORT.split("unsafe i32 main()", 1)[0] + PROBE)
    inputs = [source_root / "winmd_sha256.p", source_root / "sh28_content.p",
              source_root / "sh28_content_index.p"]
    inputs += sorted(source_root.glob("sh28_content_data_*.p"))
    snapshot = output / "probe-source"
    snapshot.mkdir(exist_ok=True)
    sources = [source]
    for path in inputs:
        frozen = snapshot / path.name
        shutil.copyfile(path, frozen)
        sources.append(frozen)
    project = output / "probe.project.json"
    project.write_text(json.dumps({"modules": {"openc.selfhost.main": [p.as_posix() for p in sources]}}, indent=2))
    return project


def worker(dll: Path) -> dict:
    native = ctypes.WinDLL(str(dll.resolve()))
    for name in ("cache_touch", "cache_count", "cache_fault_cycle", "cache_live_bytes",
                 "cache_resource_count", "cache_resource_bytes"):
        function = getattr(native, name)
        function.argtypes = []
        function.restype = ctypes.c_size_t
    native.content_probe.argtypes = [ctypes.c_size_t]
    native.content_probe.restype = ctypes.c_size_t
    barrier = threading.Barrier(16)

    def touch(_: int) -> set[int]:
        barrier.wait(timeout=20)
        return {native.cache_touch() for _ in range(256)}

    with ThreadPoolExecutor(max_workers=16) as pool:
        addresses = set().union(*pool.map(touch, range(16)))
    assert len(addresses) == 1 and 0 not in addresses and next(iter(addresses)) % 8 == 0
    assert native.cache_count() == 4096
    assert native.cache_live_bytes() == 3072, "racing first calls allocated more than one table"
    # Measure the actual frozen fixture, which may precede the live manifest.
    count = native.cache_resource_count()
    decoded_bytes = native.cache_resource_bytes()
    from sh28_generate_content import MAX_RESOURCES, MAX_DECODED
    assert 0 < count <= MAX_RESOURCES and decoded_bytes <= MAX_DECODED
    barrier = threading.Barrier(16)

    def read(ordinal: int) -> dict[int, set[int]]:
        barrier.wait(timeout=20)
        results = {id: set() for id in range(count)}
        for _ in range(8):
            for step in range(count):
                id = (step + ordinal) % count
                results[id].add(native.content_probe(id))
        return results

    with ThreadPoolExecutor(max_workers=16) as pool:
        values = list(pool.map(read, range(16)))
    for id in range(count):
        pointers = set().union(*(value[id] for value in values))
        assert len(pointers) == 1 and 0 not in pointers
    assert native.cache_fault_cycle() != 0
    expected = 3072 + decoded_bytes + count
    assert native.cache_live_bytes() == expected
    assert native.cache_count() == 4096, "content publication overlapped test sentinel slot 127"
    return {"status": "PASS", "threads": 16, "first_call_increments": 4096,
            "resources": count, "live_payload_bytes": expected, "stable_views": True,
            "corrupt_cache_releases_lock": True}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bootstrap", type=Path, default=ROOT / "build-output/z28/platform/stage3.exe")
    parser.add_argument("--compiler", type=Path, help="test an already built full merged compiler")
    parser.add_argument("--source-root", type=Path, default=SELFHOST / "source",
                        help="use content sources from a merged builder's frozen snapshot")
    parser.add_argument("--base-project", type=Path, default=ROOT / "build-output/z28/platform/openc.project.json")
    parser.add_argument("--output", type=Path, default=ROOT / "build-output/z28/content-cache")
    parser.add_argument("--worker", type=Path)
    args = parser.parse_args()
    if args.worker:
        print(json.dumps(worker(args.worker), indent=2))
        return 0
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    stages = []
    if args.compiler:
        compiler = args.compiler.resolve(strict=True)
        assert compiler.stat().st_size <= 12582912
    else:
        project = prepare_compiler(args.base_project.resolve(), output)
        compiler = args.bootstrap.resolve()
        for generation in range(1, 4):
            stage = output / f"stage{generation}.exe"
            run([str(compiler), "build", f"--project={project}", f"--output={stage}", "--no-cache"], output, f"stage{generation}", 600)
            assert stage.stat().st_size <= 12582912
            stages.append({"bytes": stage.stat().st_size, "sha256": sha(stage)})
            compiler = stage
        assert stages[1]["sha256"] == stages[2]["sha256"], "cache compiler Stage2/3 not identical"
    probe = prepare_probe(output, args.source_root.resolve(strict=True))
    dll = output / "cache.dll"
    exe = output / "cache.exe"
    run([str(compiler), "artifact", f"--project={probe}", "--kind=dll", f"--output={dll}", "--dll-name=cache.dll"], output, "dll-build")
    run([str(compiler), "build", f"--project={probe}", f"--output={exe}", "--no-cache"], output, "exe-build")
    import sys
    observed = run([sys.executable, str(Path(__file__).resolve()), "--worker", str(dll)], output, "concurrent-worker", 60)
    concurrency = json.loads(observed.stdout)
    # Exercise the restricted native module COFF linker with the new +96/+104
    # relocations. All objects must share the one writable runtime data area.
    linked = output / "coff-linked.exe"
    run([str(compiler), "artifact", f"--project={probe}", "--kind=module-coff-set",
         f"--output={output / 'cache-modules'}", f"--linked-exe={linked}"], output, "coff-build")
    independent = output / "copied-alone"
    independent.mkdir(exist_ok=True)
    for label, executable in (("pe", exe), ("coff", linked)):
        target = independent / (label + ".exe")
        shutil.copyfile(executable, target)
        result = run([str(target)], independent, label, 30)
        assert b"SH28-CACHE PASS" in result.stdout
    report = {"status": "PASS", "fixed_point": True if stages else None,
              "fixed_point_scope": "local_stages" if stages else "not_checked_by_this_invocation", "stages": stages,
              "compiler": str(compiler), "compiler_bytes": compiler.stat().st_size, "compiler_sha256": sha(compiler),
              "concurrency": concurrency, "pe_and_coff_copied_alone": True,
              "data_slots": {"pointer": 96, "lock": 104, "core_prefix_bytes": 128, "table_bytes": 3072}}
    (output / "cache-result.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
