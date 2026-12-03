#!/usr/bin/env python3
"""Verify shared console PE/COFF prefixes, authenticated rejection, cache replay."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess

from sh28_generate_content import ROOT
from test_module_coff_set import coff_symbols
from windows_process_measure import run_measured

SOURCE = '''import system.io;
import system.memory;
unsafe ptr byte sh28_content_cache_acquire() { return null; }
unsafe void sh28_content_cache_release() { }
unsafe i32 main() {
    ptr byte table = sh28_content_cache_acquire();
    if table == null { return 1; }
    memory.store_usize(table, 28);
    sh28_content_cache_release();
    ptr byte again = sh28_content_cache_acquire();
    usize stored = memory.load_usize(again);
    sh28_content_cache_release();
    if stored != 28 { return 2; }
    io.print("OpenC Україна 世界 🙂\\n");
    io.error("diagnostic π\\n");
    return 0;
}
'''


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def verify(compiler: Path, output: Path) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    source = output / "probe.p"
    source.write_text(SOURCE, encoding="utf-8")
    padding = output / "padding.p"
    padding.write_text("i32 console_probe_padding() { return 0; }\n", encoding="utf-8")
    project = output / "openc.project.json"
    project.write_text(json.dumps({"modules": {"openc.selfhost.main": [source.as_posix(), padding.as_posix()]}}))
    observations = []

    def run(label: str, args: list[str], expected: int = 0) -> dict:
        measured = run_measured(args, cwd=output, sample_interval=.01,
            max_private_bytes=256 * 1024 * 1024, max_working_set_bytes=64 * 1024 * 1024,
            max_captured_output_bytes=1024 * 1024, timeout_seconds=120)
        (output / (label + ".guard.json")).write_text(json.dumps(measured, indent=2) + "\n")
        observations.append({"label": label, "exit_code": measured["exit_code"]})
        assert not any(measured[k] for k in ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"))
        assert measured["exit_code"] == expected, measured
        return measured

    images = []
    cache_counts = []
    for mode in ("direct", "cold", "warm"):
        executable = output / (mode + ".exe")
        timing = output / (mode + ".timings.json")
        args = [str(compiler), "artifact", f"--project={project}", f"--output={executable}",
                f"--timings={timing}", "--source-chunks=2"]
        if mode == "direct":
            args.append("--kind=exe")
        else:
            args += ["--kind=cached-exe", "--source-partitions=2", f"--cache-prefix={output / 'objects'}"]
        run(mode + "-build", args)
        result = run(mode + "-run", [str(executable)])
        assert result["stdout"].replace("\r\n", "\n") == "OpenC Україна 世界 🙂\n"
        assert result["stderr"].replace("\r\n", "\n") == "diagnostic π\n"
        images.append(executable.read_bytes())
        if mode != "direct":
            cache_counts.append(json.loads(timing.read_text())["object_cache"])
    assert images[0] == images[1] == images[2], "cache/direct native PE bytes differ"
    assert cache_counts[0]["hits"] == 0 and cache_counts[1]["hits"] == 2, cache_counts

    prefix = output / "module"
    linked = output / "linked.exe"
    run("coff-build", [str(compiler), "artifact", f"--project={project}", "--kind=module-coff-set",
                       f"--output={prefix}", f"--linked-exe={linked}"])
    result = run("coff-run", [str(linked)])
    assert result["stdout"].replace("\r\n", "\n") == "OpenC Україна 世界 🙂\n"
    assert result["stderr"].replace("\r\n", "\n") == "diagnostic π\n"
    manifest = json.loads((output / "module.modules.json").read_text())
    raw = Path(manifest["modules"][0]["object"]).read_bytes()
    symbol_table = struct.unpack_from("<I", raw, 8)[0]
    pdata_raw = struct.unpack_from("<I", raw, 20 + 3 * 40 + 20)[0]
    xdata_raw = struct.unpack_from("<I", raw, 20 + 4 * 40 + 20)[0]
    code_raw = struct.unpack_from("<I", raw, 40)[0]
    helper_start, helper_end, helper_unwind = struct.unpack_from("<III", raw, pdata_raw)
    assert helper_start == 32 and helper_unwind == 0
    assert raw[xdata_raw:xdata_raw + 8] == bytes((1, 7, 2, 0, 7, 1, 129, 0))
    assert raw[code_raw + 32:code_raw + 39] == bytes.fromhex("4881ec08040000")
    assert 64 * (helper_end - helper_start) <= 65536
    names = coff_symbols(raw)
    entry = next(name for name, (section, storage) in names.items()
                 if name.startswith("$openc$") and section == 1 and storage == 2)
    assert names["$openc_console_write"] == (1, 3)
    corruptions = {}
    bad = bytearray(raw); struct.pack_into("<I", bad, symbol_table + 7 * 18 + 8, 33); corruptions["helper-value"] = bad
    bad = bytearray(raw); struct.pack_into("<I", bad, pdata_raw, 33); corruptions["helper-start"] = bad
    bad = bytearray(raw); bad[xdata_raw + 6] = 128; corruptions["helper-unwind"] = bad
    bad = bytearray(raw); bad[code_raw + 32] = 0x90; corruptions["helper-prologue"] = bad
    for name, corrupted in corruptions.items():
        obj = output / (name + ".obj"); obj.write_bytes(corrupted)
        rejected = output / (name + ".exe")
        result = run(name, [str(compiler), "module-coff-link", f"--entry={entry}", f"--output={rejected}",
                           f"--object={obj}", f"--sha256={sha(corrupted)}"], expected=1)
        assert not rejected.exists() and "OPENC-COFF-LINK" in result["stderr"]
    return {"status": "PASS", "compiler_sha256": sha(compiler.read_bytes()),
            "unicode_stdout_stderr": True, "native_cache_hits": cache_counts[1]["hits"],
            "direct_cold_warm_byte_exact": True, "helper_code_bytes": helper_end - helper_start,
            "maximum_64_object_helper_code_bytes": 64 * (helper_end - helper_start),
            "strict_corruptions_rejected": list(corruptions), "observations": observations}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "build-output/z28/shared-console-proof")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    try:
        result = verify(args.compiler.resolve(strict=True), output)
    except (AssertionError, OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        # A compiler crash or failed assertion is still a gate result. Retain
        # the guarded observations instead of leaving only a missing report.
        result = {"status": "FAIL", "error_type": type(error).__name__, "error": str(error),
                  "guard_reports": [{"path": str(path), "sha256": sha(path.read_bytes())}
                                    for path in sorted(output.glob("*.guard.json"))]}
    (output / "console-layout-result.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))
    return 0 if result["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
