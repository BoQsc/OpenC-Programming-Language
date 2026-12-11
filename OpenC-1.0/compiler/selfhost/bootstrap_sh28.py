"""Rebuild SH-28 from the tracked seed through a minimal, pinned SH-27 bridge.

All 230 bridge units come from the pinned SH-27 commit. Four pinned units receive
explicit, count-asserted compaction/owner-arena/worker/cache-bound edits. No
current IrContext fields, cleanup migration or SH-28 hooks enter the bridge.
An explicitly non-product compiler-core stage then builds current compiler code
with an empty generated resource bundle. It enables modern compact emission
before the complete, unchanged bundle is compiled through twenty generations.
Runtime and
library manifest directories stay absolute in the checkout (native self-build
uses the compiler's builtins). No compiler is downloaded or discovered on PATH.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path, PurePosixPath
import subprocess
import sys

from sh28_size_budget import inspect
from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
BASE_COMMIT = "f8959e84728d1cd74576e98efaccdc1483ef4d8d"
LEGACY_SEED = "eadbef1f065261385c2c36d524624347f7e5cd3c021a4a1db9ccfcaf7c191087"
PINNED_PATCH_INPUTS = {
    "source/backend_emit.p": "dd1141957fe08b3fadb1ec0aad1ab882a69e481a030ac359590038fc1d9f803f",
    "source/backend_buffer.p": "a778c65c8a6dd842a89dc29628364cfce107593995aae64714f50a6d9479fc2d",
    "source/backend_native_image.p": "43ec8a9f80fb217b196414e3b1198851855ca931207aa5a8f135867473e3945b",
    "source/backend_native_scalar_address.p": "70921e44890a5a4d8035629100fe265a2c90a10d4b7d0e0d5c097ede288a29bc",
}
MIB = 1024 * 1024

# These transformations are deliberately independent of current authored
# backend sources. Future current-context fields and helper migrations cannot
# silently leak into the old bridge. Every replacement has one expected match.
TRANSITION_EDITS = {
    "source/backend_native_scalar_address.p": [(
        "compact-wide-copy-preserve-registers-flags-and-unwind",
        "unsafe void native_copy_value(ref NativeFunction function, usize size) {\n"
        "    usize index = 0;\n",
        "unsafe void native_copy_value(ref NativeFunction function, usize size) {\n"
        "    usize index = 0;\n"
        "    if size >= 128 && size <= 2147483647 && function.frame_size >= 1320 {\n"
        "        index = size / 8 * 8;\n"
        "        x64_mov_memory_r64(function.code, 4, 1296, 1);\n"
        "        x64_mov_r64_imm64(function.code, 1, cast(u64, size / 8));\n"
        "        usize copy_loop = function.code.bytes.length;\n"
        "        x64_mov_r64_memory(function.code, 0, 11, 0);\n"
        "        x64_mov_memory_r64(function.code, 10, 0, 0);\n"
        "        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 141);\n"
        "        x64_emit_memory_modrm(function.code, 11, 11, 8);\n"
        "        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 141);\n"
        "        x64_emit_memory_modrm(function.code, 10, 10, 8);\n"
        "        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 141);\n"
        "        x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 255);\n"
        "        x64_emit_u8(function.code, 227); x64_emit_u8(function.code, 2);\n"
        "        usize copy_back = function.code.bytes.length + 2 - copy_loop;\n"
        "        x64_emit_u8(function.code, 235); x64_emit_u8(function.code, 256 - copy_back);\n"
        "        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 141);\n"
        "        x64_emit_u8(function.code, 155); x64_emit_u32(function.code, 4294967296 - index);\n"
        "        x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 141);\n"
        "        x64_emit_u8(function.code, 146); x64_emit_u32(function.code, 4294967296 - index);\n"
        "        x64_mov_r64_memory(function.code, 1, 4, 1296);\n"
        "    }\n"),
    ],
    "source/backend_native_image.p": [(
        "release-consumed-executable-objects-before-image",
        '    Pe32Section text_section = native_section(".text", code.bytes.length, layout.text_rva, 1024, pe32_section_code());',
        "    if options.kind == native_artifact_executable() {\n"
        "        d_buffer_destroy(objects);\n"
        "        objects.data = null;\n"
        "    }\n"
        '    Pe32Section text_section = native_section(".text", code.bytes.length, layout.text_rva, 1024, pe32_section_code());'),
    ],
    "source/backend_buffer.p": [(
        "stable-dbuffer-owner", "unsafe void d_put_byte(ref DBuffer buffer, u8 value) {",
        "// Observe the latest allocation through a stable owner address.\n"
        "unsafe void d_buffer_destroy_owner(ptr byte owner) {\n"
        "    ref DBuffer buffer = *(reinterpret(ptr DBuffer, owner));\n"
        "    d_buffer_destroy(buffer);\n}\n\n"
        "unsafe void d_put_byte(ref DBuffer buffer, u8 value) {"),
    ],
    "source/backend_emit.p": [(
        "auto-two-workers-over-256-units",
        "if sources.length >= 4 && total_source_length >= 196608 &&",
        "if sources.length >= 4 && sources.length <= 256 && total_source_length >= 196608 &&"), (
        "bounded-large-unit-parse-cache",
        "    if c_backend && timings.emission_mode != 0 {\n"
        "        parsed_source_cache = memory.alloc(",
        "    if c_backend && timings.emission_mode != 0 && sources.length <= 256 {\n"
        "        parsed_source_cache = memory.alloc("), (
        "cache-key-stable-owner", "    scope d_buffer_destroy(project_cache_key);",
        "    ptr byte project_cache_key_cleanup_owner = reinterpret(ptr byte, &project_cache_key);\n"
        "    scope d_buffer_destroy_owner(project_cache_key_cleanup_owner);"), (
        "resolution-owner-arenas",
        "    ptr byte symbol_data = memory.alloc(symbols.capacity * record_stride());\n"
        "    scope memory.free(symbol_data);\n"
        "    ptr byte detail_data = memory.alloc(symbols.capacity * record_stride());\n"
        "    scope memory.free(detail_data);",
        "    DBuffer symbol_arena = d_buffer_create(symbols.capacity * record_stride());\n"
        "    ptr byte symbol_arena_owner = reinterpret(ptr byte, &symbol_arena);\n"
        "    scope d_buffer_destroy_owner(symbol_arena_owner);\n"
        "    ptr byte symbol_data = symbol_arena.data;\n"
        "    DBuffer detail_arena = d_buffer_create(symbols.capacity * record_stride());\n"
        "    ptr byte detail_arena_owner = reinterpret(ptr byte, &detail_arena);\n"
        "    scope d_buffer_destroy_owner(detail_arena_owner);\n"
        "    ptr byte detail_data = detail_arena.data;"), (
        "compact-immutable-resolution-records",
        "    timings.resolution_ms =\n"
        "        process.monotonic_milliseconds() - phase_started;\n"
        "    if frontend.saved.data != null {",
        "    timings.resolution_ms =\n"
        "        process.monotonic_milliseconds() - phase_started;\n"
        "    usize frozen_symbol_bytes = (symbols.length + 1) * record_stride();\n"
        "    ptr byte frozen_symbols = memory.alloc(frozen_symbol_bytes);\n"
        "    ptr byte frozen_details = memory.alloc(frozen_symbol_bytes);\n"
        "    text.copy_utf8_unchecked(frozen_symbols, text.from_utf8(symbol_data, frozen_symbol_bytes));\n"
        "    text.copy_utf8_unchecked(frozen_details, text.from_utf8(detail_data, frozen_symbol_bytes));\n"
        "    memory.free(symbol_arena.data); memory.free(detail_arena.data);\n"
        "    symbol_arena.data = frozen_symbols; detail_arena.data = frozen_details;\n"
        "    symbol_arena.capacity = frozen_symbol_bytes; detail_arena.capacity = frozen_symbol_bytes;\n"
        "    symbol_data = frozen_symbols; detail_data = frozen_details;\n"
        "    symbols.capacity = symbols.length + 1;\n"
        "    if frontend.saved.data != null {"),
    ],
}


def transform_pinned_source(name: str, original: bytes) -> tuple[bytes, dict | None]:
    if name not in TRANSITION_EDITS:
        return original, None
    if sha256(original) != PINNED_PATCH_INPUTS[name]:
        raise ValueError(f"pinned bridge patch input hash mismatch: {name}")
    source = original.decode("utf-8")
    changes = []
    for identifier, before, after in TRANSITION_EDITS[name]:
        count = source.count(before)
        if count != 1:
            raise ValueError(f"bridge transform {identifier}: expected one anchor, found {count}")
        source = source.replace(before, after, 1)
        changes.append({"id": identifier, "expected_matches": 1, "actual_matches": count,
                        "before_sha256": sha256(before.encode()), "after_sha256": sha256(after.encode())})
    if any(token in source for token in ("sh28_", "acceptance_diagnostic_sink", "tooling_entry_symbol")):
        raise ValueError(f"SH-28 runtime/current context leaked into pinned bridge: {name}")
    data = source.encode("utf-8")
    return data, {"path": name, "input_sha256": sha256(original), "output_sha256": sha256(data), "edits": changes}


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def write(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def git(repo: Path, *args: str) -> bytes:
    return subprocess.run(["git", "-C", str(repo), *args], check=True,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout


def transition_project(root: Path, repo: Path, output: Path, *, patched: bool = True) -> tuple[Path, dict]:
    canonical = root / "compiler/selfhost"
    prefix = canonical.relative_to(repo).as_posix()
    original = git(repo, "show", f"{BASE_COMMIT}:{prefix}/openc.project.json")
    project = json.loads(original)
    inputs = []
    transforms = []
    seen = set()
    for module, sources in project["modules"].items():
        rewritten = []
        for source in sources:
            relative = PurePosixPath(source)
            if relative.is_absolute() or ".." in relative.parts or relative.parts[0] != "source":
                raise ValueError(f"unsafe pinned source path: {source}")
            if source in seen:
                raise ValueError(f"duplicate pinned source: {source}")
            seen.add(source)
            original_source = git(repo, "show", f"{BASE_COMMIT}:{prefix}/{source}")
            data, transform = transform_pinned_source(source, original_source) if patched else (original_source, None)
            if transform:
                transforms.append(transform)
            target = output / source
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            rewritten.append(source)
            inputs.append({"path": f"{prefix}/{source}", "sha256": sha256(data),
                           "bytes": len(data), "origin": BASE_COMMIT,
                           "pinned_input_sha256": sha256(original_source), "transformed": transform is not None})
        project["modules"][module] = rewritten
    if not set(TRANSITION_EDITS) <= seen or len(inputs) != 230:
        raise ValueError("pinned bridge must contain exactly 230 units and both patch inputs")
    if any("sh28" in name.lower() for name in seen):
        raise ValueError("SH-28 unit leaked into the pinned transition project")
    for key in ("runtime_directory", "standard_library_directory"):
        project[key] = str((canonical / project[key]).resolve(strict=True))
    project["output_directory"] = str((output / "objects").resolve())
    path = output / "openc.project.json"
    write(path, project)
    provenance = {"base_commit": BASE_COMMIT, "base_project_sha256": sha256(original),
                  "mode": "minimal_sh28_bridge" if patched else "untouched_sh27_baseline",
                  "checkout_overrides": [], "transforms": transforms, "source_count": len(inputs),
                  "source_bytes": sum(item["bytes"] for item in inputs), "inputs": inputs,
                  "source_fingerprint": sha256(json.dumps(inputs, sort_keys=True).encode()),
                  "runtime_directory": project["runtime_directory"],
                  "standard_library_directory": project["standard_library_directory"]}
    write(output / "provenance.json", provenance)
    return path, provenance


def compiler_core_bridge(root: Path, compiler: Path, output: Path) -> dict:
    from build_sh28 import make_project
    project = make_project(root, output/'input')
    snapshot = project.parent/'snapshot'
    records = []
    blob_count = 0
    for path in sorted(snapshot.rglob('*')):
        if not path.is_file():
            continue
        relative = path.relative_to(snapshot)
        original = path.read_bytes()
        role = 'authored'
        if re.fullmatch(r'sh28_content_data_\d+\.p', path.name):
            match = re.fullmatch(rb'// Generated by sh28_generate_content.py; DO NOT EDIT\.\r?\ntext (sh28_content_blob_\d+)\(\) \{\r?\n    return "[0-9a-f]*";\r?\n\}\r?\n', original)
            if not match:
                raise ValueError('unexpected generated blob shape: '+str(relative))
            path.write_bytes(b'text '+match[1]+b'() { return ""; }\n')
            blob_count += 1
            role = 'empty-resource-blob'
        elif path.name == 'sh28_content_index.p':
            declarations = re.findall(rb'(?m)^(text|usize) (sh28_content_\w+)\(([^)]*)\) \{', original)
            expected = {'sh28_content_count', 'sh28_content_total_decoded_bytes', 'sh28_content_bundle_hash',
                        'sh28_content_path', 'sh28_content_decoded_bytes', 'sh28_content_sha256',
                        'sh28_content_packed_bytes', 'sh28_content_packed', 'sh28_content_module_path',
                        'sh28_content_module_count', 'sh28_content_module_name',
                        'sh28_content_module_source_count', 'sh28_content_module_source_path'}
            if {name.decode() for _, name, _ in declarations} != expected or len(declarations) != len(expected):
                raise ValueError('unexpected generated resource index shape')
            path.write_bytes(b''.join(kind+b' '+name+b'('+parameters+b') { return '+(b'""' if kind == b'text' else b'0')+b'; }\n'
                                      for kind, name, parameters in declarations))
            role = 'empty-resource-index'
        records.append({'path': relative.as_posix(), 'source_sha256': sha256(original),
                        'snapshot_sha256': sha256(path.read_bytes()), 'role': role})
    resources = json.loads((root/'compiler/selfhost/sh28_content_manifest.json').read_text(encoding='utf-8'))['resources']
    if blob_count != len(resources):
        raise ValueError('compiler-only bridge does not cover every generated resource blob')
    executable = output/'compiler-core.exe'
    command = [str(compiler), 'build', '--project='+str(project), '--output='+str(executable), '--no-cache']
    measurement = run_measured(command, cwd=root, sample_interval=.01, max_private_bytes=256*MIB,
        max_working_set_bytes=64*MIB, max_captured_output_bytes=4*MIB, timeout_seconds=900)
    record = {'status': 'FAIL', 'bootstrap_only': True, 'project': str(project), 'command': command,
              'omitted_resource_payloads': blob_count, 'input_compiler_sha256': sha256(compiler.read_bytes()),
              'files': records, 'measurement': measurement, 'executable': str(executable)}
    if not any(measurement[key] for key in ('exit_code', 'memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated')):
        record['size'] = inspect(executable)
        if record['size']['status'] == 'PASS':
            record['status'] = 'PASS'
    write(output/'compiler-core-bridge.json', record)
    if record['status'] != 'PASS':
        raise ValueError('compiler-only bridge failed strict guard/size: '+measurement['stderr'][-1800:]+measurement['stdout'][-1800:])
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--generations", type=int, choices=range(3, 21), default=20,
                        help="full current-source generations after the three-stage bridge")
    parser.add_argument("--transition-only", action="store_true", help="diagnostic pinned three-stage bridge only; never full qualification")
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    output = args.output.resolve()
    # Never overwrite earlier evidence or accidentally accept an earlier binary.
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "openc.sh28.pinned_bootstrap.v1", "status": "FAIL",
              "base_commit": BASE_COMMIT, "transition_stages": [],
              "full_generations": 0 if args.transition_only else args.generations,
              "limits": {"private_bytes": 256 * MIB, "working_set_bytes": 64 * MIB,
                         "complete_executable_bytes": 12 * MIB},
              "legacy_exception": {"sha256": LEGACY_SEED, "transition_generation": 1,
                                   "private_bytes": 512 * MIB, "working_set_bytes": 256 * MIB}}
    try:
        repo = Path(git(root, "rev-parse", "--show-toplevel").decode().strip()).resolve()
        report["revision"] = git(repo, "rev-parse", "HEAD").decode().strip()
        report["worktree_status"] = git(repo, "status", "--porcelain").decode()
        seed = repo / ".github/bootstrap/openc-stage0.exe"
        seed_hash = sha256(seed.read_bytes())
        tracked_hash = sha256(git(repo, "show", "HEAD:.github/bootstrap/openc-stage0.exe"))
        report["seed"] = {"path": str(seed), "sha256": seed_hash,
                          "tracked_sha256": tracked_hash}
        if seed_hash != LEGACY_SEED or tracked_hash != LEGACY_SEED:
            raise ValueError("tracked legacy seed SHA-256 does not match the pinned identity")
        project, provenance = transition_project(root, repo, output / "transition/input")
        report["transition_inputs"] = provenance
        write(output / "bootstrap-result.json", report)
        compiler = seed
        for generation in range(1, 4):
            executable = output / f"transition/stage{generation}/openc.exe"
            executable.parent.mkdir(parents=True, exist_ok=True)
            legacy = generation == 1 and sha256(compiler.read_bytes()) == LEGACY_SEED
            command = [str(compiler), "build", f"--project={project}", f"--output={executable}",
                       f"--timings={output / f'transition/stage{generation}-timings.json'}"]
            if not legacy:
                command.append("--no-cache")
            print(f"SH-28 pinned transition {generation}/3", flush=True)
            measurement = run_measured(command, cwd=root, sample_interval=.01,
                max_private_bytes=(512 if legacy else 256) * MIB,
                max_working_set_bytes=(256 if legacy else 64) * MIB,
                max_captured_output_bytes=4 * MIB, timeout_seconds=900)
            stage = {"generation": generation, "legacy_seed_exception": legacy,
                     "limits": {"private_bytes": (512 if legacy else 256) * MIB,
                                "working_set_bytes": (256 if legacy else 64) * MIB},
                     "command": command, "measurement": measurement}
            report["transition_stages"].append(stage)
            write(output / f"transition/stage{generation}-guard.json", stage)
            write(output / "bootstrap-result.json", report)
            if any(measurement[key] for key in ("exit_code", "memory_limit_exceeded", "timed_out",
                                                "stdout_truncated", "stderr_truncated")):
                raise ValueError(f"transition stage {generation} failed: " +
                                 measurement["stderr"][-2500:] + measurement["stdout"][-2500:])
            stage["size"] = inspect(executable)
            write(output / f"transition/stage{generation}-size.json", stage["size"])
            if stage["size"]["status"] != "PASS":
                raise ValueError(f"transition stage {generation} violates the 12 MiB PE gate")
            compiler = executable
        if report["transition_stages"][1]["size"]["sha256"] != report["transition_stages"][2]["size"]["sha256"]:
            raise ValueError("transition stages 2 and 3 are not byte-identical")
        report["transition_byte_exact_fixed_point"] = True
        write(output / "bootstrap-result.json", report)
        if args.transition_only:
            report["status"] = "TRANSITION_PASS"
            report["evidence_scope"] = "PINNED_BRIDGE_COMPONENT_ONLY"
            write(output / "bootstrap-result.json", report)
            print("SH-28 pinned bridge: PASS; full-source qualification not run", flush=True)
            return 0
        print('SH-37 compiler-only bootstrap bridge (not a product binary)', flush=True)
        report['compiler_core_bridge'] = compiler_core_bridge(root, compiler, output/'compiler-core')
        compiler = Path(report['compiler_core_bridge']['executable'])
        write(output/'bootstrap-result.json', report)
        command = [sys.executable, str(root / "compiler/selfhost/build_sh28.py"),
                   "--root", str(root), "--bootstrap", str(compiler),
                   "--output", str(output / "candidate"), "--generations", str(args.generations)]
        report["full_build_command"] = command
        print("SH-28 full current-source bootstrap", flush=True)
        result = subprocess.run(command, cwd=root, check=False)
        full_report = output / "candidate/bootstrap-result.json"
        if full_report.is_file():
            report["full_build"] = json.loads(full_report.read_text(encoding="utf-8"))
        if result.returncode or report.get("full_build", {}).get("status") != "PASS":
            raise ValueError(f"full current-source bootstrap failed (exit {result.returncode})")
        stages = report["full_build"]["stages"]
        # A long chain must stay identical after the first hook-aware generation.
        if len({stage["size"]["sha256"] for stage in stages[1:]}) != 1:
            raise ValueError("full current-source stages 2 onward are not byte-identical")
        snapshot = output / "candidate/input/snapshot"
        inputs = [{"path": path.relative_to(snapshot).as_posix(), "sha256": sha256(path.read_bytes())}
                  for path in sorted(snapshot.rglob("*")) if path.is_file()]
        report["full_source_fingerprint"] = sha256(json.dumps(inputs, sort_keys=True).encode())
        write(output / "candidate/input/provenance.json", {"inputs": inputs,
              "source_fingerprint": report["full_source_fingerprint"]})
        report["candidate"] = {"path": str(output / f"candidate/stage{args.generations}/openc.exe"),
                               **stages[-1]["size"]}
        report["full_byte_exact_fixed_point"] = True
        report["status"] = "PASS"
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report["error"] = str(error)
        print(str(error), file=sys.stderr)
    write(output / "bootstrap-result.json", report)
    print(json.dumps({key: report[key] for key in ("status", "candidate", "error") if key in report}), flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
