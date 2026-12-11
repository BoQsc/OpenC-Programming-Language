#!/usr/bin/env python3
"""Verify SH-28 deterministic bundle, hostile streams, and optional native decoder."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import random
import re
import subprocess
import tempfile

import sh28_generate_content as bundle


def verify_bundle() -> dict:
    first = bundle.generate()
    assert first == bundle.generate(), "nondeterministic generation"
    manifest = json.loads(first["sh28_content_manifest.json"])
    for relative, expected in first.items():
        assert (bundle.SELFHOST / relative).read_bytes() == expected, f"stale: {relative}"
    expected_data = {Path(key).name for key in first if key.startswith("source/sh28_content_data_")}
    assert {p.name for p in (bundle.SELFHOST / "source").glob("sh28_content_data_*.p")} == expected_data
    resources = bundle.resources()
    origins = set(bundle.FILE_INPUTS)
    for entry in manifest["resources"]:
        raw, origin = resources[entry["path"]]
        if not origin.startswith('generator:'):
            path = (bundle.ROOT/origin).resolve(strict=True)
            assert path.is_relative_to(bundle.ROOT.resolve())
            assert origin in origins or path.is_relative_to((bundle.ROOT/'docs/reference/sh29/resources').resolve())
        assert b"\r" not in raw and not raw.startswith(b"\xef\xbb\xbf")
        assert bundle.ROOT.as_posix().encode().lower() not in raw.lower()
        assert b"-----BEGIN PRIVATE KEY-----" not in raw
        packed_source = first[f"source/sh28_content_data_{entry['id']:02d}.p"]
        packed_hex = re.search(rb'return "([0-9a-f]*)";', packed_source).group(1)
        packed = bytes.fromhex(packed_hex.decode())
        assert len(packed) == entry["packed_bytes"]
        assert bundle.sha(packed) == entry["packed_sha256"]
        decoded = bundle.decompress(packed, entry["decoded_bytes"])
        assert decoded == raw and bundle.sha(decoded) == entry["sha256"]
    rng = random.Random(28)
    vectors = [b"", b"a", b"abcXabcY", b"a" * 262144, bytes(range(256)) * 300,
               b"repeated words and spaces \n" * 1024]
    assert len(bundle.compress(b"abcXabcY")) == 9, "zero-gain references split literal runs"
    for _ in range(120):
        size = rng.randrange(8192)
        alphabet = rng.choice((2, 8, 64, 256))
        vectors.append(bytes(rng.randrange(alphabet) for _ in range(size)))
    for raw in vectors:
        packed = bundle.compress(raw)
        assert bundle.decompress(packed, len(raw)) == raw
        assert bundle.compress(raw) == packed
    malformed = [(b"\x00", 1), (b"\x80", 3), (b"\x80\x01", 3),
                 (b"\x80\x00\x00", 3), (b"\x80\xff\xff", 3),
                 (b"\x00A", 0), (b"", 1), (b"", bundle.MAX_RESOURCE + 1),
                 (b"x" * (bundle.MAX_PACKED + 1), 0)]
    for packed, length in malformed:
        try:
            bundle.decompress(packed, length)
        except ValueError:
            pass
        else:
            raise AssertionError("accepted malformed stream")
    for kind in ("console", "window", "script"):
        project = json.loads(bundle.project_template(kind))
        for paths in project["modules"].values():
            for path in paths:
                assert path == "main.p" or path in resources
    modules = {f"system.{name}" for name in bundle.HOSTED} | {
        f"windows.{name}" for name in bundle.WINDOWS}
    raw_builtins = {"windows.raw.foundation", "windows.raw.window"}
    for logical, (raw, _) in resources.items():
        if logical.startswith("@openc/standard_library/"):
            imports = set(re.findall(r"^import ([a-z.]+);", raw.decode(), re.MULTILINE))
            assert imports <= modules | raw_builtins, (logical, imports - modules - raw_builtins)
    return {"status": "PASS", "totals": manifest["totals"], "round_trip_vectors": len(vectors),
            "malformed_vectors": len(malformed), "bundle_sha256": manifest["bundle_sha256"]}


SUPPORT = r'''import system.memory;
import system.text;
import system.io;
struct DBuffer { ptr byte data; usize length; usize capacity; bool ok; }
struct WinmdSha256 { u32 a; u32 b; u32 c; u32 d; u32 e; u32 f; u32 g; u32 h; }
unsafe DBuffer d_buffer_create(usize capacity) {
    return DBuffer{ data = memory.alloc(capacity), length = 0, capacity = capacity, ok = true };
}
unsafe void d_buffer_destroy(ref DBuffer buffer) { memory.free(buffer.data); }
unsafe void d_put_byte(ref DBuffer output, u8 value) {
    if output.length >= output.capacity { output.ok = false; return; }
    *(output.data + output.length) = cast_unchecked(byte, value);
    output.length = output.length + 1;
}
unsafe text d_buffer_text(ref DBuffer output) { return text.from_utf8(output.data, output.length); }
unsafe usize read_usize(ptr byte data, usize at) { return memory.load_usize(data + at); }
unsafe void write_usize(ptr byte data, usize at, usize value) { memory.store_usize(data + at, value); }
u8 byte_at_or_zero(text value, usize at) {
    if at >= text.byte_length(value) { return 0; }
    unsafe { return text.byte_at_unchecked(value, at); }
}
bool starts_with_ascii(text value, usize start, text prefix) {
    usize at = 0;
    if start > text.byte_length(value) || text.byte_length(prefix) > text.byte_length(value) - start { return false; }
    while at < text.byte_length(prefix) {
        if byte_at_or_zero(value, start + at) != byte_at_or_zero(prefix, at) { return false; }
        at = at + 1;
    }
    return true;
}
unsafe bool rejected(text packed, usize expected) {
    DBuffer output = d_buffer_create(262145);
    bool result = !sh28_content_decode(packed, expected, output);
    d_buffer_destroy(output);
    return result;
}
unsafe i32 main() {
    if !sh28_content_valid_path("@openc/help/workbench.txt") { return 1; }
    if sh28_content_valid_path("@openc/../help/workbench.txt") ||
        sh28_content_valid_path("@openc/help//workbench.txt") ||
        sh28_content_valid_path("@openc/help/./workbench.txt") ||
        sh28_content_valid_path("@openc/help\\workbench.txt") ||
        sh28_content_valid_path("@openc/") { return 2; }
    if !rejected("004", 1) || !rejected("00zz", 1) ||
        !rejected("800000", 3) || !rejected("80ffff", 3) ||
        !rejected("8041", 3) || !rejected("0041", 0) ||
        !rejected("", 1) || !rejected("", 262145) { return 3; }
    DBuffer overlap = d_buffer_create(131);
    if !sh28_content_decode("0041ff0100", 131, overlap) { return 4; }
    usize at = 0;
    while at < overlap.length {
        if cast_unchecked(u8, *(overlap.data + at)) != 65 { return 5; }
        at = at + 1;
    }
    d_buffer_destroy(overlap);
    usize id = 0;
    while id < sh28_content_count() {
        if sh28_content_find(sh28_content_path(id)) != id { return 6; }
        usize length = sh28_content_decoded_bytes(id);
        DBuffer decoded = d_buffer_create(length + 1);
        if !sh28_content_decode(sh28_content_packed(id), length, decoded) { return 7; }
        DBuffer digest = d_buffer_create(64);
        winmd_sha256_hex(decoded.data, decoded.length, digest);
        if d_buffer_text(digest) != sh28_content_sha256(id) { return 8; }
        io.print(id); io.print(" "); io.println(d_buffer_text(digest));
        d_buffer_destroy(digest);
        d_buffer_destroy(decoded);
        id = id + 1;
    }
    io.println("SH28-CONTENT-NATIVE PASS");
    return 0;
}
'''


def verify_native(compiler: Path, output: Path) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    fixture = output / "decoder.p"
    fixture.write_text(SUPPORT, encoding="utf-8")
    sources = [fixture, bundle.SELFHOST / "source/winmd_sha256.p",
               bundle.SELFHOST / "source/sh28_content.p", bundle.SELFHOST / "source/sh28_content_index.p"]
    sources += sorted((bundle.SELFHOST / "source").glob("sh28_content_data_*.p"))
    project = output / "openc.project.json"
    project.write_text(json.dumps({"name": "sh28-content-decoder", "modules": {
        "openc.selfhost.main": [str(path.resolve()).replace("\\", "/") for path in sources]
    }}, indent=2), encoding="utf-8")
    executable = output / "decoder.exe"
    result = subprocess.run([str(compiler.resolve()), "build", f"--project={project.resolve()}",
                             f"--output={executable.resolve()}", "--no-cache"], capture_output=True, timeout=180)
    (output / "build.stdout").write_bytes(result.stdout)
    (output / "build.stderr").write_bytes(result.stderr)
    assert result.returncode == 0, (result.stdout + result.stderr).decode("utf-8", "replace")[-6000:]
    # Execute in a foreign directory containing no content or source files.
    with tempfile.TemporaryDirectory(prefix="sh28-decoder-alone-") as temporary:
        import shutil
        isolated = Path(temporary) / "decoder.exe"
        shutil.copyfile(executable, isolated)
        run = subprocess.run([str(isolated)], cwd=temporary, capture_output=True, timeout=60)
        assert run.returncode == 0, f"native decoder exit {run.returncode}: {run.stderr!r}"
        assert run.stdout.endswith(b"SH28-CONTENT-NATIVE PASS\r\n") or run.stdout.endswith(b"SH28-CONTENT-NATIVE PASS\n")
        assert sorted(p.name for p in Path(temporary).iterdir()) == ["decoder.exe"]
    (output / "native.stdout").write_bytes(run.stdout)
    return {"status": "PASS", "executable_bytes": executable.stat().st_size,
            "executable_sha256": bundle.sha(executable.read_bytes()), "copied_alone": True}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, help="also build and execute the OpenC decoder against all resources")
    parser.add_argument("--output", type=Path, default=bundle.ROOT / "build-output/sh28-content-verification")
    args = parser.parse_args()
    report = verify_bundle()
    if args.compiler:
        report["native"] = verify_native(args.compiler, args.output.resolve())
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "content-result.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
