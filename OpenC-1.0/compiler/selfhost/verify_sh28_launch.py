"""Exercise context-sensitive Windows startup with real hidden consoles.

The probe keeps the candidate's actual main driver and platform implementation.
Only GUI/TUI entry bodies are replaced with observable exits, so this test never
opens an editor or changes foreground focus. A no-argument fresh-console launch
selects GUI and detaches only its own console; shared/redirected launches show
help. Explicit file-open detachment is checked by the same GUI stub.
"""
from __future__ import annotations

import argparse
import ctypes as C
from ctypes import wintypes as W
import json
import os
from pathlib import Path
import subprocess

from benchmark_sh27_production import ROOT, copy_compiler_project, sha256
from windows_process_measure import run_measured


PROBE = r'''import system.memory;
import system.process;
import system.text;
unsafe usize sh28_launch_api(usize kernel, text name) {
    usize address; status found = sh28_platform_symbol(kernel, name, out address);
    if !found.ok { return 0; }
    return address;
}
unsafe i32 sh28_gui_command() {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return 90; }
    scope sh28_platform_library_close(kernel);
    usize get_list = sh28_launch_api(kernel, "GetConsoleProcessList");
    ptr byte args = memory.alloc(16); scope memory.free(args);
    ptr byte ids = memory.alloc(8); scope memory.free(ids);
    write_usize(args, 0, sh28_platform_word(ids)); write_usize(args, 8, 1);
    if sh28_platform_call(get_list, args, 2) != 0 { return 73; }
    return 72;
}
unsafe i32 sh28_tui_command() { return 71; }
unsafe i32 sh28_launch_shared_probe() {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return 91; }
    scope sh28_platform_library_close(kernel);
    ptr byte args = memory.alloc(80); scope memory.free(args);
    ptr byte startup = memory.alloc(104); scope memory.free(startup);
    ptr byte child = memory.alloc(24); scope memory.free(child);
    ptr byte code = memory.alloc(8); scope memory.free(code);
    ptr byte application = sh28_platform_utf16(process.argument(1)); scope memory.free(application);
    usize extra = 0;
    if process.argument_count() > 3 { extra = text.byte_length(process.argument(3)) + 16; }
    DBuffer quoted = d_buffer_create(text.byte_length(process.argument(1)) + extra + 3);
    d_put(quoted, "\""); d_put(quoted, process.argument(1)); d_put(quoted, "\"");
    if process.argument_count() > 3 {
        if process.argument(2) == "open" { d_put(quoted, " --open"); }
        d_put(quoted, " \""); d_put(quoted, process.argument(3)); d_put(quoted, "\"");
    }
    ptr byte command = sh28_platform_utf16(d_buffer_text(quoted));
    d_buffer_destroy(quoted); scope memory.free(command);
    write_usize(startup, 0, 104);
    usize nul = 0;
    if process.argument_count() > 2 && (process.argument(2) == "input" || process.argument(2) == "output") {
        // Redirect precisely one handle while retaining the other console
        // handle. This catches an input-only terminal predicate.
        ptr byte name = sh28_platform_utf16("NUL"); scope memory.free(name);
        write_usize(args, 0, sh28_platform_word(name)); write_usize(args, 8, 3221225472);
        write_usize(args, 16, 7); write_usize(args, 24, 0); write_usize(args, 32, 3);
        write_usize(args, 40, 128); write_usize(args, 48, 0);
        nul = sh28_platform_call(sh28_launch_api(kernel, "CreateFileW"), args, 7);
        if nul == 0 || nul == ~cast(usize,0) { return 92; }
        write_usize(args, 0, nul); write_usize(args, 8, 1); write_usize(args, 16, 1);
        if sh28_platform_call(sh28_launch_api(kernel, "SetHandleInformation"), args, 3) == 0 { return 93; }
        usize stream = 0;
        while stream < 3 {
            write_usize(args, 0, 4294967286 - stream);
            usize handle = sh28_platform_call(sh28_launch_api(kernel, "GetStdHandle"), args, 1);
            if (stream == 0 && process.argument(2) == "input") ||
                (stream == 1 && process.argument(2) == "output") { handle = nul; }
            write_usize(startup, 80 + stream * 8, handle);
            stream = stream + 1;
        }
        // DWORD dwFlags at byte 60; the adjacent fields stay zero.
        *(startup + 61) = cast(byte, 1);
    }
    write_usize(args, 0, sh28_platform_word(application)); write_usize(args, 8, sh28_platform_word(command));
    write_usize(args, 16, 0); write_usize(args, 24, 0); write_usize(args, 32, 1);
    write_usize(args, 40, 0); write_usize(args, 48, 0); write_usize(args, 56, 0);
    write_usize(args, 64, sh28_platform_word(startup)); write_usize(args, 72, sh28_platform_word(child));
    usize created = sh28_platform_call(sh28_launch_api(kernel, "CreateProcessW"), args, 10);
    usize close = sh28_launch_api(kernel, "CloseHandle");
    if nul != 0 { write_usize(args, 0, nul); sh28_platform_call(close, args, 1); }
    if created == 0 { return 94; }
    write_usize(args, 0, read_usize(child, 0)); write_usize(args, 8, 10000);
    usize waited = sh28_platform_call(sh28_launch_api(kernel, "WaitForSingleObject"), args, 2);
    if waited != 0 {
        write_usize(args, 8, 95);
        sh28_platform_call(sh28_launch_api(kernel, "TerminateProcess"), args, 2);
    }
    write_usize(args, 0, read_usize(child, 0)); write_usize(args, 8, sh28_platform_word(code));
    sh28_platform_call(sh28_launch_api(kernel, "GetExitCodeProcess"), args, 2);
    write_usize(args, 0, read_usize(child, 8)); sh28_platform_call(close, args, 1);
    write_usize(args, 0, read_usize(child, 0)); sh28_platform_call(close, args, 1);
    if waited != 0 { return 95; }
    return cast(i32, read_usize(code, 0));
}
'''


def hidden_console(command: list[str], cwd: Path, timeout_ms: int = 15000) -> int:
    """Use a genuine fresh console without inheriting verifier pipe handles."""
    class Startup(C.Structure):
        _fields_ = [("cb", W.DWORD), ("reserved", W.LPWSTR),
                    ("desktop", W.LPWSTR), ("title", W.LPWSTR),
                    ("x", W.DWORD), ("y", W.DWORD), ("cx", W.DWORD),
                    ("cy", W.DWORD), ("charsx", W.DWORD), ("charsy", W.DWORD),
                    ("fill", W.DWORD), ("flags", W.DWORD), ("show", W.WORD),
                    ("reserved2size", W.WORD), ("reserved2", C.c_void_p),
                    ("stdin", W.HANDLE), ("stdout", W.HANDLE), ("stderr", W.HANDLE)]
    class Process(C.Structure):
        _fields_ = [("process", W.HANDLE), ("thread", W.HANDLE),
                    ("pid", W.DWORD), ("tid", W.DWORD)]
    k = C.WinDLL("kernel32", use_last_error=True)
    k.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, C.c_void_p, C.c_void_p,
        W.BOOL, W.DWORD, C.c_void_p, W.LPCWSTR, C.POINTER(Startup), C.POINTER(Process)]
    k.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
    k.GetExitCodeProcess.argtypes = [W.HANDLE, C.POINTER(W.DWORD)]
    k.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
    k.CloseHandle.argtypes = [W.HANDLE]
    startup = Startup(cb=C.sizeof(Startup), flags=1, show=0)
    child = Process()
    line = C.create_unicode_buffer(subprocess.list2cmdline(command))
    if not k.CreateProcessW(None, line, None, None, False, 0x10,
                            None, str(cwd), C.byref(startup), C.byref(child)):
        raise C.WinError(C.get_last_error())
    try:
        if k.WaitForSingleObject(child.process, timeout_ms) != 0:
            k.TerminateProcess(child.process, 96)
            raise RuntimeError("hidden launch probe timed out")
        code = W.DWORD()
        if not k.GetExitCodeProcess(child.process, C.byref(code)):
            raise C.WinError(C.get_last_error())
        return code.value
    finally:
        k.CloseHandle(child.thread)
        k.CloseHandle(child.process)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--compiler", type=Path, required=True)
    p.add_argument("--source-project", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"status": "FAIL", "compiler_sha256": sha256(args.compiler), "checks": [],
              "build_budget_scope": "instrumented console-subsystem compatibility fixture, not shipping GUI or self-bootstrap",
              "fixture_private_limit_bytes": 256*1024*1024,
              "fixture_working_set_limit_bytes": 96*1024*1024}
    try:
        fixture = out / "fixture"; fixture.mkdir()
        project, provenance = copy_compiler_project(args.source_project, fixture)
        project['subsystem']='console'
        report["source_project"] = provenance
        driver = fixture / "source/main_driver.p"
        text = driver.read_text(encoding="utf-8")
        assert "return sh28_default_command();" in text
        marker = '    if primary_argument == "--sh28-session-worker"'
        assert text.count(marker) == 1
        text = text.replace(marker, '    if primary_argument == "--launch-shared-probe" { return sh28_launch_shared_probe(); }\n' + marker)
        driver.write_text(text, encoding="utf-8", newline="\n")
        probe = fixture / "source/launch_probe.p"
        probe.write_text(PROBE, encoding="utf-8", newline="\n")
        project['modules']['openc.selfhost.main'].append(str(probe))
        for filename, name in (("sh28_gui.p", "sh28_gui_command"),
                               ("sh28_terminal_tui.p", "sh28_tui_command")):
            source = fixture / "source" / filename
            text = source.read_text(encoding="utf-8")
            marker = "unsafe i32 " + name + "()"
            assert text.count(marker) == 1
            source.write_text(text.replace(marker, "unsafe i32 " + name + "_real_host()"), encoding="utf-8", newline="\n")
        path = fixture / "openc.project.json"
        path.write_text(json.dumps(project, indent=2) + "\n", encoding="utf-8")
        exe = out / "launch-probe.exe"
        measured = run_measured([str(args.compiler.resolve()), "build", "--project=" + str(path),
            "--output=" + str(exe), "--no-cache", "--timings=" + str(out / 'build-timings.json')], cwd=ROOT, sample_interval=.01,
            max_private_bytes=report['fixture_private_limit_bytes'], max_working_set_bytes=report['fixture_working_set_limit_bytes'],
            max_captured_output_bytes=4*1024*1024, timeout_seconds=120)
        report["build"] = measured
        assert measured["exit_code"] == 0 and not any(measured[k] for k in
            ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated")), measured
        cmd_probe = out / "launch-from-cmd.cmd"
        cmd_probe.write_text('@"' + str(exe) + '"\n@exit /b %errorlevel%\n', encoding="utf-8")
        source_file = out / "Unicode 世界 source.P"
        source_file.write_text('import system.file; unsafe i32 main() { file.write_text("must-not-execute.txt", "EXECUTED"); return 0; }\n', encoding="utf-8")
        for name, command, expected in (
            ("new-console-gui-detached", [str(exe)], 72),
            ("new-console-explicit-help", [str(exe), "--help"], 0),
            ("existing-console-help", [str(exe), "--launch-shared-probe", str(exe)], 0),
            ("cmd-console-help", [os.environ["COMSPEC"], "/d", "/c", str(cmd_probe)], 0),
            ("redirect-input-only-help", [str(exe), "--launch-shared-probe", str(exe), "input"], 0),
            ("redirect-output-only-help", [str(exe), "--launch-shared-probe", str(exe), "output"], 0),
            ("explicit-gui-keeps-console", [str(exe), "gui"], 73),
            ("explicit-tui", [str(exe), "tui"], 71),
            ("open-file-new-console", [str(exe), "--open", str(source_file)], 72),
            ("bare-upper-extension-no-editor", [str(exe), str(source_file)], 0),
            ("open-file-inherited-console", [str(exe), "--launch-shared-probe", str(exe), "open", str(source_file)], 73),
            ("bare-file-inherited-console", [str(exe), "--launch-shared-probe", str(exe), "bare", str(source_file)], 0)):
            code = hidden_console(command, out)
            report["checks"].append({"name": name, "exit_code": code, "expected": expected, "passed": code == expected})
        # Pipe handles do not imply DETACHED_PROCESS. These children inherit
        # the verifier's console attachment, even while all streams are pipes.
        # Establish that independent launch precondition before running them.
        kernel = C.WinDLL("kernel32", use_last_error=True)
        kernel.GetConsoleProcessList.argtypes = [C.POINTER(W.DWORD), W.DWORD]
        kernel.GetConsoleProcessList.restype = W.DWORD
        parent_id = W.DWORD()
        parent_clients = kernel.GetConsoleProcessList(C.byref(parent_id), 1)
        report["redirected_parent_console_clients"] = parent_clients
        redirected_gui_exit = 73 if parent_clients else 72
        for name, command, data, expected in (("redirect-both-help", [str(exe)], b"", 0),
                                    ("explicit-help", [str(exe), "--help"], b"", 0),
                                    ("explicit-version", [str(exe), "version"], b"", 0),
                                    ("explicit-repl", [str(exe), "repl"], b":quit\n", 0),
                                    ("explicit-eval", [str(exe), "eval", "1 + 2"], b"", 0),
                                    ("open-file-redirected", [str(exe), "--open", str(source_file)], b"", redirected_gui_exit),
                                    ("bare-file-redirected", [str(exe), str(source_file)], b"", 0),
                                    ("open-missing-argument", [str(exe), "--open"], b"", 64),
                                    ("associate-invalid-option", [str(exe), "associate", "--unknown"], b"", 1)):
            result = subprocess.run(command, input=data, capture_output=True, timeout=15, cwd=out)
            (out / (name + ".stdout")).write_bytes(result.stdout)
            (out / (name + ".stderr")).write_bytes(result.stderr)
            passed = result.returncode == expected
            if name in ("redirect-both-help", "explicit-help"):
                passed = passed and b"--open FILE.p" in result.stdout and b"openc associate" in result.stdout
            if name == "explicit-eval": passed = passed and result.stdout.strip() == b"3"
            report["checks"].append({"name": name, "exit_code": result.returncode,
                "expected": expected, "passed": passed})
        report["opened_source_not_executed"] = not (out / "must-not-execute.txt").exists()
        assert report["opened_source_not_executed"]
        assert len(report["checks"]) == 21 and all(row["passed"] for row in report["checks"])
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = repr(error)
    (out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: value for key, value in report.items() if key not in ("source_project", "build")}, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
