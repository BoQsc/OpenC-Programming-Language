"""Verify native friendly Windows bridges without displaying interactive UI.

--bootstrap builds an integration-only compiler from the frozen platform probe
project, replacing only an evidence copy of its dispatcher. --compiler tests an
already integrated compiler. Generated manifests and source fixtures live under
build-output; no canonical dispatcher, module, or project is modified.
"""
from __future__ import annotations

import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from sh28_generate_content import WINDOW as STARTER

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "compiler/selfhost/source"

FIXTURE = r'''import windows.foundation;
import windows.window;
import system.io;
import system.memory;
import system.process;
import system.text;

// C alias names deliberately exercise both native_runtime_name spellings.
external(c, "ocw_utf16_encode") status ocw_utf16_encode(text value, out own ptr byte data, out usize length);
external(c, "ocw_utf16_decode") status ocw_utf16_decode(ptr const byte data, usize units, out own ptr byte bytes, out usize length);
external(c, "ocw_buffer_free") void ocw_buffer_free(ptr byte data);
external(c, "ocw_text_view") unsafe text ocw_text_view(ptr byte data, usize length);

unsafe i32 roundtrip(text input, usize units) {
    foundation.Utf16 wide;
    status encoded = foundation.encode_utf16(input, out wide);
    if !encoded.ok { return 1; }
    if wide.units != units { foundation.utf16_destroy(wide); return 2; }
    if *(wide.data + units * 2) != cast(byte, 0) ||
        *(wide.data + units * 2 + 1) != cast(byte, 0) { foundation.utf16_destroy(wide); return 3; }
    foundation.OwnedText decoded;
    status converted = foundation.decode_utf16(wide, out decoded);
    foundation.utf16_destroy(wide);
    if !converted.ok { return 4; }
    bool same = foundation.view(decoded) == input;
    bool terminated = *(decoded.data + decoded.length) == cast(byte, 0);
    foundation.text_destroy(decoded);
    if !same || !terminated { return 5; }
    return 0;
}

unsafe i32 unicode_checks() {
    if roundtrip("", 0) != 0 { return 10; }
    if roundtrip("ASCII", 5) != 0 { return 11; }
    if roundtrip("Україна 世界 🙂", 13) != 0 { return 12; }
    ptr byte data = memory.alloc(16);
    scope memory.free(data);
    *(data + 0) = cast(byte, 65); *(data + 1) = cast(byte, 0); *(data + 2) = cast(byte, 66);
    if roundtrip(ocw_text_view(data, 3), 3) != 0 { return 13; }
    ptr byte output; usize length;
    *(data + 0) = cast(byte, 192); *(data + 1) = cast(byte, 175);
    status overlong = ocw_utf16_encode(ocw_text_view(data, 2), out output, out length);
    if overlong.ok { ocw_buffer_free(output); return 14; }
    *(data + 0) = cast(byte, 237); *(data + 1) = cast(byte, 160); *(data + 2) = cast(byte, 128);
    status surrogate = ocw_utf16_encode(ocw_text_view(data, 3), out output, out length);
    if surrogate.ok { ocw_buffer_free(output); return 15; }
    *(data + 0) = cast(byte, 240); *(data + 1) = cast(byte, 159);
    status truncated = ocw_utf16_encode(ocw_text_view(data, 2), out output, out length);
    if truncated.ok { ocw_buffer_free(output); return 16; }
    *(data + 0) = cast(byte, 0); *(data + 1) = cast(byte, 216);
    status lone_high = ocw_utf16_decode(data, 1, out output, out length);
    if lone_high.ok { ocw_buffer_free(output); return 17; }
    *(data + 1) = cast(byte, 220);
    status lone_low = ocw_utf16_decode(data, 1, out output, out length);
    if lone_low.ok { ocw_buffer_free(output); return 18; }
    status null_input = ocw_utf16_decode(null, 1, out output, out length);
    if null_input.ok { ocw_buffer_free(output); return 19; }
    status excessive = ocw_utf16_decode(data, 2147483648, out output, out length);
    if excessive.ok { ocw_buffer_free(output); return 20; }
    status empty = ocw_utf16_decode(null, 0, out output, out length);
    if !empty.ok { return 21; }
    bool empty_ok = length == 0 && *output == cast(byte, 0);
    ocw_buffer_free(output); ocw_buffer_free(null);
    if !empty_ok { return 22; }
    // Repeated allocation/free exercises native header ownership accounting.
    usize index = 0;
    while index < 1000 {
        if roundtrip("repeat 🙂", 9) != 0 { return 23; }
        index = index + 1;
    }
    io.println("unicode PASS"); return 0;
}

unsafe usize decimal(text value) {
    usize result = 0; usize at = 0;
    while at < text.byte_length(value) {
        result = result * 10 + cast(usize, text.byte_at_unchecked(value, at) - 48);
        at = at + 1;
    }
    return result;
}

unsafe i32 main() {
    i32 unicode = unicode_checks(); if unicode != 0 { return unicode; }
    foundation.OwnedText message;
    status formatted = foundation.format_error(2, out message);
    if !formatted.ok { return 30; }
    if message.length == 0 { foundation.text_destroy(message); return 31; }
    u8 last = text.byte_at_unchecked(foundation.view(message), message.length - 1);
    if last == 10 || last == 13 { foundation.text_destroy(message); return 32; }
    io.print("error="); io.println(foundation.view(message));
    foundation.text_destroy(message);
    status unknown = foundation.format_error(4294967295, out message);
    if unknown.ok { foundation.text_destroy(message); return 33; }
    // Bad UTF-16 sets an actual thread-local Windows error before last_error.
    ptr byte bad = memory.alloc(2); *bad = cast(byte, 0); *(bad + 1) = cast(byte, 216);
    ptr byte ignored; usize ignored_length;
    status failure = ocw_utf16_decode(bad, 1, out ignored, out ignored_length);
    u32 saved_error = foundation.last_error();
    memory.free(bad);
    if failure.ok || saved_error != 1113 { return 34; }
    window.Window desktop;
    status got = window.desktop(out desktop);
    if !got.ok || !window.valid(desktop) { return 40; }
    window.Window invalid = window.Window{ value = 0 };
    if window.valid(invalid) { return 41; }
    foundation.OwnedText title;
    status invalid_title = window.title(invalid, out title);
    if invalid_title.ok { foundation.text_destroy(title); return 42; }
    window.Window owned = window.Window{ value = decimal(process.argument(0)) };
    if !window.valid(owned) { return 43; }
    status title_read = window.title(owned, out title);
    if !title_read.ok { return 44; }
    bool equal = foundation.view(title) == process.argument(1);
    if process.argument(1) == "--long" {
        equal = title.length == 32760;
        usize at = 0;
        while at < title.length {
            if text.byte_at_unchecked(foundation.view(title), at) != 88 { equal = false; }
            at = at + 1;
        }
    }
    io.print("title="); io.println(foundation.view(title));
    foundation.text_destroy(title);
    if !equal { return 45; }
    io.println("SH28-WINDOWS-NATIVE PASS"); return 0;
}
'''

def run(command, log: Path, timeout=180, cwd=ROOT):
    result = subprocess.run([str(x) for x in command], cwd=cwd,
                            capture_output=True, timeout=timeout)
    log.with_suffix(".stdout").write_bytes(result.stdout)
    log.with_suffix(".stderr").write_bytes(result.stderr)
    assert result.returncode == 0, f"exit {result.returncode}: " + (result.stdout + result.stderr).decode("utf-8", "replace")[-6000:]
    return result


def integrate(bootstrap: Path, output: Path, base_project: Path) -> Path:
    project = json.loads(base_project.read_text(encoding="utf-8"))
    dispatcher = output / "backend_native_runtime_part2b.p"
    for module, paths in project["modules"].items():
        resolved = []
        for path in paths:
            source = (base_project.parent / path).resolve()
            if source.name == dispatcher.name:
                original = source.read_text(encoding="utf-8")
                marker = "    if detail_kind == 3 {"
                assert original.count(marker) == 1
                if "if sh28_windows_runtime(" not in original:
                    original = original.replace(marker,
                        "    if sh28_windows_runtime(context, call_span, function, instruction, result) { return true; }\n" + marker)
                dispatcher.write_text(original, encoding="utf-8")
                source = dispatcher
            elif source.name == "sh28_windows_backend.p":
                source = SOURCE / source.name
            resolved.append(str(source))
        project["modules"][module] = resolved
    registered = {Path(p).name for paths in project["modules"].values() for p in paths}
    # Current intrinsic dispatch references the content backend too. Include it
    # in temporary compiler projects, including projects based on older seeds.
    for name in ("sh28_windows_backend.p", "sh28_content_backend.p"):
        if name not in registered:
            project["modules"]["openc.selfhost.main"].append(str(SOURCE / name))
    project["output_directory"] = str(output / "objects")
    manifest = output / "compiler.project.json"
    manifest.write_text(json.dumps(project, indent=2), encoding="utf-8")
    executable = output / "compiler.exe"
    print("Building isolated dispatcher integration compiler", flush=True)
    run([bootstrap, "build", f"--project={manifest}", f"--output={executable}", "--no-cache"],
        output / "bootstrap", timeout=900)
    return executable


def imports(executable: Path) -> list[str]:
    image = executable.read_bytes()
    pe = struct.unpack_from("<I", image, 60)[0]
    sections = struct.unpack_from("<H", image, pe + 6)[0]
    optional_size = struct.unpack_from("<H", image, pe + 20)[0]
    optional = pe + 24
    assert struct.unpack_from("<H", image, optional)[0] == 0x20B
    def offset(rva):
        for index in range(sections):
            entry = optional + optional_size + index * 40
            virtual_size, address, raw_size, raw = struct.unpack_from("<IIII", image, entry + 8)
            if address <= rva < address + max(virtual_size, raw_size):
                return raw + rva - address
        raise AssertionError(f"unmapped RVA {rva}")
    entry = offset(struct.unpack_from("<I", image, optional + 120)[0])
    names = []
    while any(image[entry:entry + 20]):
        name = offset(struct.unpack_from("<I", image, entry + 12)[0])
        names.append(image[name:image.index(0, name)].decode("ascii"))
        entry += 20
    assert names == ["KERNEL32.dll"], names
    return names


def build(compiler: Path, output: Path, name: str, fixture: str) -> Path:
    source = output / f"{name}.p"
    source.write_text(fixture, encoding="utf-8")
    project = {"name": name, "modules": {
        "openc.selfhost.main": [str(source)],
        "windows.foundation": [str(ROOT / "standard_library/windows.foundation/source/foundation.p")],
        "windows.window": [str(ROOT / "standard_library/windows.window/source/window.p")],
    }, "standard_library_directory": str(ROOT / "standard_library"),
        "runtime_directory": str(ROOT / "runtime"), "output_directory": str(output / name)}
    manifest = output / f"{name}.project.json"
    manifest.write_text(json.dumps(project, indent=2), encoding="utf-8")
    executable = output / f"{name}.exe"
    run([compiler, "build", f"--project={manifest}", f"--output={executable}", "--no-cache"], output / name)
    imports(executable)
    return executable


def hidden_windows(executable: Path, output: Path):
    # Hidden, owned STATIC top-level windows. No ShowWindow, dialog, or user UI.
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    user32.CreateWindowExW.argtypes = [wintypes.DWORD, wintypes.LPCWSTR, wintypes.LPCWSTR,
        wintypes.DWORD, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int,
        wintypes.HWND, wintypes.HMENU, wintypes.HINSTANCE, wintypes.LPVOID]
    user32.CreateWindowExW.restype = wintypes.HWND
    user32.DestroyWindow.argtypes = [wintypes.HWND]
    user32.IsWindowVisible.argtypes = [wintypes.HWND]
    results = []
    with tempfile.TemporaryDirectory(prefix="sh28-windows-alone-") as temporary:
        copied = Path(temporary) / "windows.exe"
        shutil.copyfile(executable, copied)
        for index, title in enumerate(("", "OpenC Україна 世界 🙂", "X" * 32760)):
            handle = user32.CreateWindowExW(0, "STATIC", title, 0, 0, 0, 1, 1, None, None, None, None)
            assert handle, ctypes.get_last_error()
            try:
                assert not user32.IsWindowVisible(handle)
                expected = title if index < 2 else "--long"
                result = run([copied, str(handle), expected], output / f"run-{index}", cwd=temporary, timeout=30)
                assert b"SH28-WINDOWS-NATIVE PASS" in result.stdout
                assert ("title=" + title).encode() in result.stdout
                expected_error = ctypes.FormatError(2).rstrip("\r\n")
                assert ("error=" + expected_error).encode() in result.stdout
                results.append({"title_units": len(title.encode("utf-16-le")) // 2, "status": "PASS"})
            finally:
                assert user32.DestroyWindow(handle)
        assert [p.name for p in Path(temporary).iterdir()] == ["windows.exe"]
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--bootstrap", type=Path)
    group.add_argument("--compiler", type=Path)
    parser.add_argument("--base-project", type=Path, default=ROOT / "build-output/z28/platform/openc.project.json")
    parser.add_argument("--output", type=Path, default=ROOT / "build-output/z28/windows-backend")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    report = {"status": "FAIL", "message_box_executed": False}
    try:
        compiler = args.compiler.resolve() if args.compiler else integrate(args.bootstrap.resolve(), output, args.base_project.resolve())
        print("Building headless friendly-module and window-starter executables", flush=True)
        executable = build(compiler, output, "windows-helpers", FIXTURE)
        starter = build(compiler, output, "window-starter", STARTER)
        print("Running copied-alone executables against owned hidden windows", flush=True)
        assert compiler.stat().st_size < 12 * 1024 * 1024
        report.update({"windows": hidden_windows(executable, output),
            "imports": imports(executable), "starter_bytes": starter.stat().st_size,
            "helper_bytes": executable.stat().st_size,
            "compiler_bytes": compiler.stat().st_size,
            "compiler_sha256": hashlib.sha256(compiler.read_bytes()).hexdigest(),
            "copied_alone": True, "canonical_window_template": True, "status": "PASS"})
    finally:
        (output / "result.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2), flush=True)


if __name__ == "__main__":
    main()
