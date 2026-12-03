"""Exercise the shipping CLI, persistent session and source export directly.

No evaluator prototype or alternate entry point is built. The compiler is copied
alone, its PATH is reduced to Windows system directories, and all program output
is compared with independently specified values. The optional offline gate uses an exact-copy Windows Firewall rule.
"""
from __future__ import annotations

import argparse
from contextlib import nullcontext
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

from windows_process_measure import run_measured
from sh28_offline import offline_copied_executable

MIB = 1024 * 1024


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--offline", action="store_true", help="require exact-copy outbound denial and verified cleanup")
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    foreign = output / "foreign workbench 世界"
    foreign.mkdir()
    copied = foreign / "openc.exe"
    shutil.copyfile(compiler, copied)
    identity = hashlib.sha256(compiler.read_bytes()).hexdigest()
    assert [p.name for p in foreign.iterdir()] == ["openc.exe"]
    env = os.environ.copy()
    env["PATH"] = str(Path(env.get("SystemRoot", r"C:\Windows")) / "System32")
    for key in ("OPENC_HOME", "OPENC_ROOT"):
        env.pop(key, None)
    report = {"schema": "openc.sh28.script_cli.v1", "status": "FAIL", "compiler_sha256": identity,
              "initial_files": ["openc.exe"], "network_isolation_asserted": False, "cases": []}

    def save():
        (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    def observe(name, arguments, stdout, code=0, stdin=None, diagnostic=None, native=False, executable=None):
        command = [str(executable or copied), *map(str, arguments)]
        row = {"case": name, "command": command, "expected_stdout": stdout, "expected_exit": code, "passed": False}
        try:
            if stdin is None:
                result = run_measured(command, cwd=foreign, environment=env, sample_interval=.01,
                    max_private_bytes=256 * MIB, max_working_set_bytes=64 * MIB,
                    max_captured_output_bytes=4 * MIB, timeout_seconds=120)
                row["measurement"] = result
                actual_stdout = result["stdout"].replace("\r\n", "\n")
                actual_stderr = result["stderr"].replace("\r\n", "\n")
                actual_code = result["exit_code"]
                bounded = not any(result[k] for k in ("timed_out", "memory_limit_exceeded", "stdout_truncated", "stderr_truncated"))
            else:
                # The framed worker resource suite separately establishes hard
                # VM memory bounds. Preserve exact piped CLI bytes here.
                result = subprocess.run(command, cwd=foreign, env=env, input=stdin.encode("utf-8"), capture_output=True, timeout=30)
                actual_stdout = result.stdout.decode("utf-8").replace("\r\n", "\n")
                actual_stderr = result.stderr.decode("utf-8").replace("\r\n", "\n")
                actual_code = result.returncode
                bounded = len(result.stdout) + len(result.stderr) <= 4 * MIB
            row.update(stdout=actual_stdout, stderr=actual_stderr, exit_code=actual_code)
            row["passed"] = bounded and actual_code == code and actual_stdout == stdout and (
                actual_stderr == "" if diagnostic is None else any(marker in actual_stderr for marker in diagnostic))
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            row["error"] = str(error)
        report["cases"].append(row)
        save()
        print("PASS" if row["passed"] else "FAIL", name, flush=True)
        return row

    isolation = {"status": "NOT_REQUESTED", "network_isolation_asserted": False, "cleanup_verified": False}
    try:
        with (offline_copied_executable(copied, output / "offline") if args.offline else nullcontext(isolation)) as isolation:
            report["offline"] = isolation
            observe("expression", ["eval", "1 + 2"], "3\n")
            observe("short-circuit", ["eval", "false && (1 / 0 == 0)"], "false\n")
            observe("production-owner-cleanup", ["eval", 'void done(){io.print("done");} scope done(); 1+2'], "done3\n")
            task = foreign / "arguments.p"
            task.write_text('import system.process; import system.io; io.println(process.argument(0)); io.print(process.argument_count());', encoding="utf-8")
            observe("script-unicode-arguments", ["script", task, "--", "Україна 世界", "two words"], "Україна 世界\n2")
            observe("persistent-no-replay", ["repl"], "once\n2\ni32\nx : i32 = 2\n2\n",
                    stdin='i32 x=1; io.println("once");\nx=x+1; x\n:type x+2\n:vars\nx\n:quit\n')
            observe("failed-cell-does-not-execute", ["repl"], "2\n", stdin='i32 x=2;\nio.print("bad"); i32 wrong=true;\nx\n:quit\n', diagnostic=("OPENC-", "SH28-CHECK"))
            observe("duplicate-does-not-commit", ["repl"], "2\n", stdin='i32 x=2;\ni32 x=3;\nx\n:quit\n', diagnostic=("OPENC-", "SH28-CHECK"))
            observe("cross-cell-ref", ["repl"], "9\n", stdin='i32 x=2;\nref i32 r=x;\nr=9;\nx\n:quit\n')
            observe("type-never-executes", ["repl"], "i32\n2\n", stdin='i32 x=2;\n:type x=x+1\nx\n:quit\n')
            observe("multiline", ["repl"], "42\n", stdin='i32 twice(i32 x){\nreturn x*2;\n}\ntwice(21)\n:quit\n')
            observe("incomplete-eof", ["repl"], "", code=1, stdin='i32 twice(i32 x){\n', diagnostic=("SH28-INCOMPLETE",))
            observe("cleanup-after-failure-and-reset", ["repl"], "now\nbye\n", stdin='void bye(){io.println("bye");} scope bye(); io.println("now");\ni32 bad=true;\n:reset\n:quit\n', diagnostic=("OPENC-", "SH28-CHECK"))
            exported = foreign / "exported.p"
            observe("export-session", ["repl"], "start\n6", stdin='void emit(i32 n){io.print(n);} io.println("start"); i32 x=5;\nx=x+1; emit(x);\n:export '+str(exported)+'\n:quit\n')
            observe("export-fresh-equivalence", ["script", exported], "start\n6")
            load = foreign / "load.p"
            load.write_text('io.println("loaded"); i32 loaded=17; loaded', encoding="utf-8")
            observe("load-save", ["repl"], "loaded\n17\n17\n", stdin=':load '+str(load)+'\nloaded\n:save '+str(foreign/'saved.p')+'\n:quit\n')
            observe("saved-fresh-equivalence", ["script", foreign / "saved.p"], "loaded\n")
            native_source = foreign / "hello.p"
            native_source.write_text('import system.io; i32 main(){io.println("native 世界");return 0;}', encoding="utf-8")
            native = foreign / "independent.exe"
            observe("build-file", ["build", native_source, f"--output={native}", "--no-cache"], "")
            observe("run-file", ["run", native_source], "native 世界\n")
            hidden = foreign / "tool-withheld.bin"
            copied.rename(hidden)
            try:
                observe("generated-program-tool-absent", [], "native 世界\n", executable=native)
            finally:
                hidden.rename(copied)
            report["compiler_unchanged"] = identity == hashlib.sha256(compiler.read_bytes()).hexdigest() == hashlib.sha256(copied.read_bytes()).hexdigest()
            report["status"] = "PASS" if report["compiler_unchanged"] and all(row["passed"] for row in report["cases"]) else "FAIL"
        if args.offline and (isolation.get("status") != "PASS" or not isolation.get("cleanup_verified")):
            raise RuntimeError("offline isolation/cleanup did not pass")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report["status"] = "FAIL"
        report["error"] = str(error)
    finally:
        evidence = output / "offline/report.json"
        if args.offline and evidence.is_file():
            isolation = json.loads(evidence.read_text(encoding="utf-8"))
        report["offline"] = isolation
        report["network_isolation_asserted"] = isolation.get("network_isolation_asserted") is True
        if args.offline and isolation.get("status") != "PASS":
            report["status"] = "FAIL"
        save()
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
