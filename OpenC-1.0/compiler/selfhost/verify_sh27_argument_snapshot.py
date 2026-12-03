#!/usr/bin/env python3
"""Exercise native argument snapshots through EXE and concurrent DLL calls."""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import ctypes
import json
import os
from pathlib import Path
import shutil
import struct
import sys
import threading

from benchmark_sh27_production import MIB, ROOT, sha256
from windows_process_measure import run_measured


SOURCE = """import system.process;
import system.text;
import system.io;

export usize snapshot_count() { return process.argument_count(); }
export unsafe usize snapshot_hash(usize index) {
    text value = process.argument(index);
    usize size = text.byte_length(value);
    usize result = size * 100000;
    usize at = 0;
    while at < size {
        result = result + cast(usize, text.byte_at_unchecked(value, at)) * (at + 1);
        at = at + 1;
    }
    return result;
}
i32 main() {
    usize count = process.argument_count();
    usize repeat = 0;
    while repeat < 3 {
        usize index = 0;
        while index < count {
            io.print(index); io.print(":"); io.println(process.argument(index));
            index = index + 1;
        }
        repeat = repeat + 1;
    }
    return 0;
}
"""


NATIVE_DLL_HOST = r'''
/* Freestanding x64 Windows host. Build commands and import checks are retained in the gate report.
   No CRT, Shell32, Python, OpenC runtime, or command-line parser in this image. */
#if !defined(_WIN32) || !defined(_WIN64)
#error This oracle requires an x64 Windows target.
#endif
typedef unsigned long DWORD;
typedef int BOOL;
typedef unsigned long long SIZE_T;
typedef unsigned short WCHAR;
typedef void *HANDLE;
typedef HANDLE HMODULE;
typedef void (__stdcall *FARPROC)(void);
typedef DWORD (__stdcall *THREAD_START)(void *);
#define IMPORT __declspec(dllimport)
IMPORT HMODULE __stdcall GetModuleHandleW(const WCHAR *);
IMPORT HMODULE __stdcall LoadLibraryExW(const WCHAR *, HANDLE, DWORD);
IMPORT FARPROC __stdcall GetProcAddress(HMODULE, const char *);
IMPORT BOOL __stdcall FreeLibrary(HMODULE);
IMPORT DWORD __stdcall GetLastError(void);
IMPORT HANDLE __stdcall GetStdHandle(DWORD);
IMPORT BOOL __stdcall WriteFile(HANDLE, const void *, DWORD, DWORD *, void *);
IMPORT __declspec(noreturn) void __stdcall ExitProcess(DWORD);
IMPORT HANDLE __stdcall CreateEventW(void *, BOOL, BOOL, const WCHAR *);
IMPORT BOOL __stdcall SetEvent(HANDLE);
IMPORT HANDLE __stdcall CreateThread(void *, SIZE_T, THREAD_START, void *, DWORD, DWORD *);
IMPORT DWORD __stdcall WaitForSingleObject(HANDLE, DWORD);
IMPORT BOOL __stdcall GetExitCodeThread(HANDLE, DWORD *);
IMPORT BOOL __stdcall CloseHandle(HANDLE);

#include "oracle-config.h"

typedef SIZE_T (__stdcall *COUNT_FN)(void);
static const WCHAR shell32_name[] = {'s','h','e','l','l','3','2','.','d','l','l',0};
static const DWORD thread_count = 16;
static const DWORD calls_per_thread = 32;
static DWORD current_cycle;
static BOOL concurrent_mode;
static char line[512];
static DWORD line_size;

static void put(const char *text) {
    while (*text && line_size < sizeof(line) - 1) line[line_size++] = *text++;
}
static void number(SIZE_T value) {
    char digits[24]; DWORD n = 0;
    do { digits[n++] = (char)('0' + value % 10); value /= 10; } while (value);
    while (n && line_size < sizeof(line) - 1) line[line_size++] = digits[--n];
}
static void flush_line(void) {
    DWORD done = 0, offset = 0;
    put("\n");
    while (offset < line_size) {
        if (!WriteFile(GetStdHandle((DWORD)-11), line + offset,
                       line_size - offset, &done, (void *)0) || !done) ExitProcess(72);
        offset += done;
    }
    line_size = 0;
}
static __declspec(noreturn) void fail(const char *phase, SIZE_T detail) {
    put("{\"event\":\"failure\",\"phase\":\""); put(phase);
    put("\",\"cycle\":"); number(current_cycle);
    put(",\"concurrent\":"); put(concurrent_mode ? "true" : "false");
    put(",\"detail\":"); number(detail); put("}"); flush_line();
    ExitProcess(1);
}
static BOOL shell32_loaded(void) {
    /* Borrowed handle: never call FreeLibrary on this observation. */
    return GetModuleHandleW(shell32_name) != (HMODULE)0;
}

struct ThreadContext { HANDLE start; COUNT_FN count; };
static struct ThreadContext thread_context;
static HANDLE threads[16];

static DWORD __stdcall query(void *context) {
    struct ThreadContext *c = (struct ThreadContext *)context;
    DWORD i;
    if (WaitForSingleObject(c->start, 10000) != 0) return 2;
    /* The host is launched with no arguments, so process.argument_count() is 0. */
    for (i = 0; i < calls_per_thread; ++i) if (c->count() != 0) return 3;
    return 0;
}

static void cycle(void) {
    HMODULE library;
    COUNT_FN count;
    BOOL after_load, after_calls;
    DWORD i, exit_code;
    if (shell32_loaded()) fail("before_load_shell32_present", 1);
    library = LoadLibraryExW(oracle_dll_path, (HANDLE)0, 0x00000100 | 0x00000800);
    if (!library) fail("load_candidate", GetLastError());
    if (GetModuleHandleW(oracle_dll_basename) != library) fail("candidate_handle_observation", 1);
    after_load = shell32_loaded();
    count = (COUNT_FN)GetProcAddress(library, "snapshot_count");
    if (!count) fail("resolve_snapshot_count", GetLastError());
    if (concurrent_mode) {
        thread_context.start = CreateEventW((void *)0, 1, 0, (const WCHAR *)0);
        thread_context.count = count;
        if (!thread_context.start) fail("create_start_event", GetLastError());
        for (i = 0; i < thread_count; ++i) {
            threads[i] = CreateThread((void *)0, 0, query, &thread_context, 0, (DWORD *)0);
            if (!threads[i]) fail("create_thread", GetLastError());
        }
        if (!SetEvent(thread_context.start)) fail("release_threads", GetLastError());
        for (i = 0; i < thread_count; ++i) {
            /* Do not unload the DLL until every caller has completed. */
            if (WaitForSingleObject(threads[i], 10000) != 0) fail("join_thread", i);
            if (!GetExitCodeThread(threads[i], &exit_code)) fail("thread_exit_code", GetLastError());
            if (exit_code) fail("snapshot_count_thread", exit_code);
            if (!CloseHandle(threads[i])) fail("close_thread", GetLastError());
        }
        if (!CloseHandle(thread_context.start)) fail("close_start_event", GetLastError());
    } else {
        for (i = 0; i < calls_per_thread; ++i) {
            SIZE_T actual = count();
            if (actual != 0) fail("snapshot_count", actual);
        }
    }
    after_calls = shell32_loaded();
    if (!FreeLibrary(library)) fail("unload_candidate", GetLastError());
    if (GetModuleHandleW(oracle_dll_basename)) fail("candidate_still_loaded", 1);
    if (shell32_loaded()) fail("after_unload_shell32_present", 1);
    put("{\"event\":\"cycle\",\"cycle\":"); number(current_cycle);
    put(",\"concurrent\":"); put(concurrent_mode ? "true" : "false");
    put(",\"shell32_before_load\":false,\"shell32_after_load\":"); put(after_load ? "true" : "false");
    put(",\"shell32_after_calls\":"); put(after_calls ? "true" : "false");
    put(",\"shell32_after_unload\":false,\"candidate_after_unload\":false,\"status\":\"PASS\"}");
    flush_line();
}

__declspec(noreturn) void __stdcall oracle_entry(void) {
    static const WCHAR kernel32_name[] = {'k','e','r','n','e','l','3','2','.','d','l','l',0};
    if (!GetModuleHandleW(kernel32_name)) fail("kernel32_handle_observation", 1);
    if (shell32_loaded()) {
        put("{\"event\":\"baseline\",\"status\":\"INCONCLUSIVE\",\"reason\":\"shell32_preloaded\"}");
        flush_line(); ExitProcess(77);
    }
    put("{\"event\":\"baseline\",\"shell32_loaded\":false,\"status\":\"PASS\"}"); flush_line();
    concurrent_mode = 0;
    for (current_cycle = 0; current_cycle < ORACLE_SERIAL_CYCLES; ++current_cycle) cycle();
    concurrent_mode = 1;
    for (current_cycle = 0; current_cycle < ORACLE_CONCURRENT_CYCLES; ++current_cycle) cycle();
    put("{\"event\":\"summary\",\"status\":\"PASS\",\"serial_cycles\":"); number(ORACLE_SERIAL_CYCLES);
    put(",\"concurrent_cycles\":"); number(ORACLE_CONCURRENT_CYCLES);
    put(",\"threads\":"); number(thread_count); put(",\"calls_per_thread\":"); number(calls_per_thread);
    put("}"); flush_line(); ExitProcess(0);
}
'''


NATIVE_RETAINING_DLL = r'''
/* Sensitivity control: intentionally leak a Shell32 loader reference. */
typedef unsigned long DWORD;
typedef unsigned long long SIZE_T;
typedef unsigned short WCHAR;
__declspec(dllimport) void * __stdcall LoadLibraryExW(const WCHAR *, void *, DWORD);
__declspec(dllexport) SIZE_T __stdcall snapshot_count(void) {
    static const WCHAR name[] = {'s','h','e','l','l','3','2','.','d','l','l',0};
    return LoadLibraryExW(name, (void *)0, 0x00000800) ? 0 : 1;
}
int __stdcall oracle_dll_entry(void *module, DWORD reason, void *reserved) {
    (void)module; (void)reason; (void)reserved; return 1;
}
'''


def windows_arguments() -> list[str]:
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    shell = ctypes.WinDLL("shell32", use_last_error=True)
    kernel.GetCommandLineW.restype = ctypes.c_wchar_p
    kernel.LocalFree.argtypes = [ctypes.c_void_p]
    kernel.LocalFree.restype = ctypes.c_void_p
    shell.CommandLineToArgvW.argtypes = [ctypes.c_wchar_p, ctypes.POINTER(ctypes.c_int)]
    shell.CommandLineToArgvW.restype = ctypes.POINTER(ctypes.c_wchar_p)
    count = ctypes.c_int()
    argv = shell.CommandLineToArgvW(kernel.GetCommandLineW(), ctypes.byref(count))
    if not argv:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        return [argv[index] for index in range(1, count.value)]
    finally:
        kernel.LocalFree(ctypes.cast(argv, ctypes.c_void_p))


def fingerprint(value: str) -> int:
    data = value.encode("utf-8")
    return len(data) * 100000 + sum(octet * (at + 1) for at, octet in enumerate(data))


def worker(dll: Path) -> int:
    expected = windows_arguments()
    library = ctypes.WinDLL(str(dll.resolve()))
    library.snapshot_count.argtypes = []
    library.snapshot_count.restype = ctypes.c_size_t
    library.snapshot_hash.argtypes = [ctypes.c_size_t]
    library.snapshot_hash.restype = ctypes.c_size_t
    barrier = threading.Barrier(16)

    def query(ordinal: int) -> bool:
        barrier.wait(timeout=15)
        # Even threads initialize via argc; odd threads initialize via argv.
        # No OpenC API is called on this DLL before the barrier releases.
        if ordinal % 2 == 0 and library.snapshot_count() != len(expected):
            return False
        for repeat in range(32):
            for index, value in enumerate(expected):
                if library.snapshot_hash(index) != fingerprint(value):
                    return False
            if library.snapshot_count() != len(expected):
                return False
        return True

    with ThreadPoolExecutor(max_workers=16) as pool:
        passed = all(pool.map(query, range(16)))
    print(json.dumps({"passed": passed, "threads": 16, "repeats": 32, "arguments": len(expected)}))
    return 0 if passed else 1


def measured(command: list[str], cwd: Path) -> dict[str, object]:
    return run_measured(
        command, cwd=cwd, sample_interval=0.01,
        max_private_bytes=256 * MIB, max_working_set_bytes=128 * MIB,
        max_captured_output_bytes=2 * MIB, timeout_seconds=60,
    )


def passed(sample: dict[str, object]) -> bool:
    return (
        sample["exit_code"] == 0 and not sample["memory_limit_exceeded"]
        and not sample["timed_out"] and not sample["stdout_truncated"]
        and not sample["stderr_truncated"]
    )


def utf16_initializer(value: str) -> str:
    raw = value.encode("utf-16-le") + b"\0\0"
    return ",".join(str(int.from_bytes(raw[i:i + 2], "little")) for i in range(0, len(raw), 2))


def host_imports(path: Path) -> list[str]:
    """Reject CRT/Shell32 preload in the independent native oracle itself."""
    data = path.read_bytes()
    if data[:2] != b"MZ":
        raise ValueError("native oracle is not a PE image")
    pe = struct.unpack_from("<I", data, 60)[0]
    if data[pe:pe + 4] != b"PE\0\0" or struct.unpack_from("<H", data, pe + 24)[0] != 0x20B:
        raise ValueError("native oracle requires PE32+")
    count = struct.unpack_from("<H", data, pe + 6)[0]
    optional_size = struct.unpack_from("<H", data, pe + 20)[0]
    sections = pe + 24 + optional_size
    def offset(rva: int) -> int:
        for i in range(count):
            size, start, raw_size, raw = struct.unpack_from("<IIII", data, sections + i * 40 + 8)
            if start <= rva < start + max(size, raw_size):
                result = raw + rva - start
                if 0 <= result < len(data):
                    return result
        raise ValueError("oracle import RVA is outside its sections")
    directory = pe + 24 + 112
    delayed, delayed_size = struct.unpack_from("<II", data, directory + 13 * 8)
    if delayed or delayed_size:
        raise ValueError("native oracle must not have delay imports")
    imports, size = struct.unpack_from("<II", data, directory + 8)
    if not imports or size < 20:
        raise ValueError("native oracle has no import table")
    at = offset(imports)
    names = []
    while any(data[at:at + 20]):
        name = offset(struct.unpack_from("<I", data, at + 12)[0])
        names.append(data[name:data.index(b"\0", name)].decode("ascii").lower())
        at += 20
        if at + 20 > len(data) or len(names) > 32:
            raise ValueError("unterminated oracle import table")
    if set(names) != {"kernel32.dll"}:
        raise ValueError("native oracle must import only Kernel32: " + repr(names))
    return names


def dll_reference_balance(dll: Path, directory: Path) -> dict:
    """A fresh native process, never the Python quoting oracle, owns each load."""
    record = {"status": "FAIL", "dll": str(dll), "dll_sha256": sha256(dll),
              "scope": "loader-reference balance; separate from Unicode/quoting oracle",
              "serial_cycles": 32, "concurrent_cycles": 8, "commands": []}
    directory.mkdir(parents=True, exist_ok=False)
    try:
        compiler = shutil.which("clang-cl.exe") or shutil.which("cl.exe")
        linker = shutil.which("lld-link.exe") or shutil.which("link.exe")
        # Reuse the same already-required LLVM/kernel32 oracle as the COFF gates.
        portable = ROOT / "build-output/z28/toolchains/llvm-20.1.8/bin"
        if compiler is None and (portable / "clang-cl.exe").is_file():
            compiler = str(portable / "clang-cl.exe")
        if linker is None and (portable / "lld-link.exe").is_file():
            linker = str(portable / "lld-link.exe")
        override = os.environ.get("OPENC_TEST_KERNEL32_LIB")
        sdk = sorted(Path("C:/Program Files (x86)/Windows Kits/10/Lib").glob("*/um/x64/kernel32.lib"))
        libraries = ([Path(override)] if override else sdk[::-1] + [
            ROOT / "build-output/z27/pinned-dmd/dmd2/windows/lib64/mingw/kernel32.lib",
            Path("C:/D/dmd2/windows/lib64/mingw/kernel32.lib")])
        kernel = next((p for p in libraries if p.is_file()), None)
        if not compiler or not linker or kernel is None:
            raise RuntimeError("native DLL balance oracle requires existing Clang/MSVC, linker and kernel32.lib")
        record["toolchain"] = {"compiler": compiler, "linker": linker, "kernel32": str(kernel)}
        def build(name: str, source: str, *, is_dll: bool = False) -> Path:
            folder = directory / name
            folder.mkdir()
            code = folder / "oracle.c"
            code.write_text(source, encoding="utf-8", newline="\n")
            obj = folder / "oracle.obj"
            binary = folder / ("oracle.dll" if is_dll else "oracle.exe")
            commands = [
                [compiler, "/nologo", "/c", "/TC", "/O2", "/GS-", "/Zl", "/Brepro",
                 "/I" + str(folder), str(code), "/Fo" + str(obj)],
                [linker, "/nologo", "/nodefaultlib", "/machine:x64", "/Brepro",
                 "/entry:" + ("oracle_dll_entry" if is_dll else "oracle_entry"),
                 *( ["/dll"] if is_dll else ["/subsystem:console"] ),
                 "/out:" + str(binary), str(obj), str(kernel)],
            ]
            for command in commands:
                sample = measured(command, folder)
                record["commands"].append({"command": command, "measurement": sample})
                if not passed(sample):
                    raise RuntimeError("native oracle build failed: " + repr(command))
            if not binary.is_file():
                raise RuntimeError("native oracle binary missing")
            return binary
        # A deliberately retaining DLL establishes sensitivity on every CI run.
        negative = build("negative-dll", NATIVE_RETAINING_DLL, is_dll=True)
        for name, target in (("negative-control", negative), ("candidate", dll)):
            folder = directory / name
            folder.mkdir()
            config = ("static const WCHAR oracle_dll_path[] = {" + utf16_initializer(str(target.resolve())) + "};\n"
                      "static const WCHAR oracle_dll_basename[] = {" + utf16_initializer(target.name) + "};\n"
                      "#define ORACLE_SERIAL_CYCLES 32\n#define ORACLE_CONCURRENT_CYCLES 8\n")
            (folder / "oracle-config.h").write_text(config, encoding="ascii", newline="\n")
            source = folder / "oracle.c"
            source.write_text(NATIVE_DLL_HOST, encoding="utf-8", newline="\n")
            obj, host = folder / "oracle.obj", folder / "oracle.exe"
            for command in (
                [compiler, "/nologo", "/c", "/TC", "/O2", "/GS-", "/Zl", "/Brepro",
                 "/I" + str(folder), str(source), "/Fo" + str(obj)],
                [linker, "/nologo", "/nodefaultlib", "/machine:x64", "/subsystem:console",
                 "/entry:oracle_entry", "/Brepro", "/out:" + str(host), str(obj), str(kernel)],
            ):
                sample = measured(command, folder)
                record["commands"].append({"command": command, "measurement": sample})
                if not passed(sample):
                    raise RuntimeError("native host build failed")
            imports = host_imports(host)
            # No arguments: the exported OpenC argument_count must therefore be 0.
            sample = measured([str(host)], folder)
            (folder / "stdout.jsonl").write_text(sample["stdout"], encoding="utf-8")
            (folder / "stderr.txt").write_text(sample["stderr"], encoding="utf-8")
            events = [json.loads(line) for line in sample["stdout"].splitlines() if line]
            baseline = bool(events and events[0] == {"event": "baseline", "shell32_loaded": False, "status": "PASS"})
            guarded = not any(sample[k] for k in ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"))
            if name == "negative-control":
                valid = baseline and guarded and sample["exit_code"] == 1 and not sample["stderr"] and events[-1].get("phase") == "after_unload_shell32_present"
            else:
                rows = [e for e in events if e.get("event") == "cycle"]
                serial = [e["cycle"] for e in rows if e.get("concurrent") is False]
                concurrent = [e["cycle"] for e in rows if e.get("concurrent") is True]
                valid = (baseline and passed(sample) and not sample["stderr"]
                         and serial == list(range(32)) and concurrent == list(range(8))
                         and all(e.get("status") == "PASS" and e.get("shell32_before_load") is False
                                 and e.get("shell32_after_unload") is False and e.get("candidate_after_unload") is False for e in rows)
                         and events[-1] == {"event": "summary", "status": "PASS", "serial_cycles": 32,
                                           "concurrent_cycles": 8, "threads": 16, "calls_per_thread": 32})
            record[name] = {"status": "PASS" if valid else "FAIL", "imports": imports,
                            "host_sha256": sha256(host), "measurement": sample, "events": events}
            if not valid:
                raise RuntimeError(name + " DLL reference-balance control failed (preloaded baselines never pass)")
        record["status"] = "PASS"
    except (OSError, ValueError, RuntimeError, struct.error) as error:
        record["error"] = str(error)
    (directory / "reference-balance.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    return record


def main() -> int:
    if len(sys.argv) > 2 and sys.argv[1] == "--worker":
        return worker(Path(sys.argv[2]))
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    directory = output.parent / (output.stem + "-runs")
    directory.mkdir(parents=True, exist_ok=False)
    (directory / "main.p").write_text(SOURCE, encoding="utf-8", newline="\n")
    project = directory / "openc.project.json"
    project.write_text(json.dumps({
        "name": "sh27-argument-snapshot", "version": "1.0.0",
        "edition": "OpenC 1.0", "profile": "standard", "target": "windows-x86_64",
        "modules": {"snapshot": ["main.p"]}, "output_directory": "build",
    }), encoding="utf-8")
    builds = []
    for kind in ("exe", "dll"):
        artifact = directory / ("snapshot." + kind)
        builds.append(measured([
            str(compiler), "artifact", f"--project={project}", f"--kind={kind}",
            f"--output={artifact}", "--dll-name=snapshot.dll",
        ], ROOT))
    cases = []
    if all(passed(sample) for sample in builds):
        payloads = [[], ["alpha", "two words", 'a"b', "backslash\\"],
                    ["", "", "Привіт", "世界", "emoji 🐦"], ["x" * 4096]]
        for payload in payloads:
            executable = measured([str(directory / "snapshot.exe"), *payload], directory)
            expected = "".join(f"{index}:{value}\n" for index, value in enumerate(payload)) * 3
            exact = executable["stdout"] == expected and executable["stderr"] == ""
            concurrent = measured([
                sys.executable, str(Path(__file__).resolve()), "--worker",
                str(directory / "snapshot.dll"), *payload,
            ], directory)
            cases.append({
                "payload": payload, "exe": executable, "dll_concurrent": concurrent,
                "passed": passed(executable) and exact and passed(concurrent),
            })
    # This retained short source catches intrinsic constant-budget estimates
    # that a larger generated test source could conceal.
    cli_exe = directory / "retained-cli.exe"
    cli_build = measured([
        str(compiler), "build",
        f"--project={ROOT / 'programs/D_HOSTED_CLI/openc.project.json'}",
        f"--output={cli_exe}",
    ], ROOT)
    cli_run = measured([str(cli_exe), "alpha", "two words"], directory) if passed(cli_build) else None
    cli_passed = (
        cli_run is not None and passed(cli_run)
        and cli_run["stdout"] == "arguments: 2\n0: alpha\n1: two words\n"
        and cli_run["stderr"] == ""
    )
    balance = (dll_reference_balance(directory / "snapshot.dll", directory / "native-dll-reference-balance")
               if all(passed(sample) for sample in builds) else {"status": "FAIL", "error": "snapshot build failed"})
    success = all(passed(sample) for sample in builds) and len(cases) == 4 and all(c["passed"] for c in cases) and cli_passed and balance["status"] == "PASS"
    report = {"schema": "openc.sh27.argument_snapshot.v1", "status": "PASS" if success else "FAIL",
              "compiler_sha256": sha256(compiler), "builds": builds, "cases": cases,
              "retained_cli": {"build": cli_build, "run": cli_run, "passed": cli_passed},
              "dll_reference_balance": balance}
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"SH-27 argument snapshot: {report['status']}; cases={sum(c['passed'] for c in cases)}/4; report={output}")
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(main())
