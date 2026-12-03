"""Measure shipping VM sessions inside a pre-resume 128 MiB Windows Job.

The guarded process is this script's small Python relay. Its normal child
inherits the Job, so the 128 MiB limit covers BOTH Python and the VM worker.
This is stricter than a worker-only limit; no relay overhead is subtracted.
Exact binary frames are saved separately because run_measured decodes stdout
as text. The suite has a 120-second deadline; each case allows at most 4 MiB
combined output. Input and raw output artifacts stay in the evidence directory.
Reset checkpoints sample the live worker before submitting the next cell.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import threading
import time

HEADER = struct.Struct("<4sIII")
MIB = 1024 * 1024
PRIVATE_LIMIT = 128 * MIB
CAPTURE_LIMIT = 4 * MIB
CELL_LIMIT = 64 * 1024
SOURCE_LIMIT = 128 * 1024


def write(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def exact(stream, count: int) -> bytes:
    result = bytearray()
    while len(result) < count:
        part = stream.read(count - len(result))
        if not part:
            break
        result.extend(part)
    return bytes(result)


def relay(compiler: Path, input_file: Path) -> int:
    """One request at a time: completion memory samples cannot race next input."""
    import ctypes
    from ctypes import wintypes
    from windows_process_measure import _process_memory

    directory = input_file.parent
    state = {"status": "FAIL", "creation_flags": 0, "checkpoints": [],
             "combined_output_bytes": 0, "output_limit_exceeded": False}
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.IsProcessInJob.argtypes = [wintypes.HANDLE, wintypes.HANDLE, ctypes.POINTER(wintypes.BOOL)]
    kernel.IsProcessInJob.restype = wintypes.BOOL
    kernel.GetCurrentProcess.restype = wintypes.HANDLE

    def in_job(handle):
        answer = wintypes.BOOL()
        if not kernel.IsProcessInJob(handle, None, ctypes.byref(answer)):
            raise ctypes.WinError(ctypes.get_last_error())
        return bool(answer.value)

    process = None
    errors = []
    lock = threading.Lock()
    try:
        state["relay_in_job_before_worker_launch"] = in_job(kernel.GetCurrentProcess())
        if not state["relay_in_job_before_worker_launch"]:
            raise ValueError("relay must already belong to the guarded Job")
        state["relay_private_bytes_before_worker_launch"] = int(_process_memory(kernel.GetCurrentProcess()).PrivateUsage)
        write(directory / "relay-start.json", state)
        process = subprocess.Popen([str(compiler), "--sh28-session-worker"],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            creationflags=0, bufsize=0)
        state["worker_in_inherited_job"] = in_job(process._handle)
        if not state["worker_in_inherited_job"]:
            raise ValueError("worker did not inherit the relay Job")
        write(directory / "relay-start.json", state)

        def capture(data, target, console):
            with lock:
                if state["combined_output_bytes"] + len(data) > CAPTURE_LIMIT:
                    state["output_limit_exceeded"] = True
                    process.kill()
                    raise ValueError("combined worker output exceeds 4 MiB")
                state["combined_output_bytes"] += len(data)
                target.write(data)
                console.write(data)
                console.flush()

        def error_reader():
            try:
                with (directory / "worker-stderr.bin").open("wb") as target:
                    while True:
                        data = process.stderr.read(8192)
                        if not data:
                            break
                        capture(data, target, sys.stderr.buffer)
            except BaseException as error:
                errors.append(str(error))

        reader = threading.Thread(target=error_reader, daemon=True)
        reader.start()
        with (
            input_file.open("rb") as source,
            (directory / "worker-stdout.bin").open("wb") as target,
            (directory / "checkpoints.jsonl").open("w", encoding="utf-8") as journal,
        ):
            index = 0
            while True:
                header = exact(source, HEADER.size)
                if not header:
                    break
                if len(header) != HEADER.size:
                    raise ValueError("truncated local request header")
                magic, version, kind, size = HEADER.unpack(header)
                if (magic, version, kind) != (b"SH28", 1, 1) or size > CELL_LIMIT:
                    raise ValueError("invalid local request")
                payload = exact(source, size)
                if len(payload) != size:
                    raise ValueError("truncated local request payload")
                try:
                    process.stdin.write(header + payload)
                    process.stdin.flush()
                except (BrokenPipeError, OSError):
                    break
                done = False
                while True:
                    response = exact(process.stdout, HEADER.size)
                    if not response:
                        break
                    if len(response) != HEADER.size:
                        capture(response, target, sys.stdout.buffer)
                        raise ValueError("truncated worker response header")
                    magic, version, kind, size = HEADER.unpack(response)
                    if magic != b"SH28" or version != 1 or kind not in (2, 3, 4, 5, 6) or size > MIB:
                        capture(response, target, sys.stdout.buffer)
                        raise ValueError("invalid worker response header")
                    body = exact(process.stdout, size)
                    capture(response + body, target, sys.stdout.buffer)
                    if len(body) != size:
                        raise ValueError("truncated worker response payload")
                    if kind == 5:
                        if size != 4:
                            raise ValueError("done payload must contain one u32")
                        counters = _process_memory(process._handle)
                        checkpoint = {"cell": index,
                            "done": struct.unpack("<I", body)[0],
                            "private_bytes": int(counters.PrivateUsage),
                            "peak_private_bytes": int(counters.PeakPagefileUsage),
                            "working_set_bytes": int(counters.WorkingSetSize),
                            "peak_working_set_bytes": int(counters.PeakWorkingSetSize)}
                        state["checkpoints"].append(checkpoint)
                        journal.write(json.dumps(checkpoint) + "\n")
                        journal.flush()
                        target.flush()
                        done = True
                        break
                index += 1
                if not done:
                    break
            process.stdin.close()
            # Retain unexpected trailing data too; the parent must reject it.
            while True:
                data = process.stdout.read(8192)
                if not data:
                    break
                capture(data, target, sys.stdout.buffer)
        state["worker_exit_code"] = process.wait()
        reader.join()
        if errors:
            raise ValueError("; ".join(errors))
        state["status"] = "PASS"
    except BaseException as error:
        state["error"] = str(error)
        if process is not None and process.poll() is None:
            process.kill()
            process.wait()
    finally:
        write(directory / "relay.json", state)
    return 0 if state["status"] == "PASS" else 90


def cell(source: str, *, done: int = 0, stdout: bytes = b"", stderr: bytes = b"",
         result: bytes | None = None, diagnostic: bytes | None = None) -> dict:
    return {"source": source, "done": done, "stdout": stdout, "stderr": stderr,
            "result": result, "diagnostic": diagnostic}


def padded(prefix: str, suffix: str, length: int) -> str:
    value = prefix + "p" * (length - len(prefix) - len(suffix)) + suffix
    if len(value.encode()) != length or length > CELL_LIMIT:
        raise ValueError("invalid padded fixture")
    return value


def cases() -> list[dict]:
    long = [cell('i32 n=0; io.println("ONCE");', stdout=b"ONCE\n")]
    long.extend(cell("n=n+1;") for _ in range(1100))
    long.extend([cell("n", result=b"1100"), cell(":vars", stdout=b"n : i32 = 1100\n"), cell(":quit")])
    rollback = [cell('i32 n=7; io.println("ONCE");', stdout=b"ONCE\n")]
    for _ in range(128):
        rollback.extend([cell("n=n+999; i32 leaked=resource_missing;", done=1, diagnostic=b"SH28-CHECK"),
                         cell("n", result=b"7")])
    rollback.extend([cell(":vars", stdout=b"n : i32 = 7\n"), cell("n=n+1;"),
                     cell("n", result=b"8"), cell(":quit")])
    resets = [cell(":reset")]
    reset_pairs = []
    for _ in range(8):
        resets.extend([cell("unsafe { ptr byte r=memory.alloc(12582912); memory.store_usize(r,123); }"),
                       cell("unsafe { ptr byte r=memory.alloc(12582912); memory.store_usize(r,456); }")])
        before = len(resets) - 1
        resets.extend([cell(":reset"), cell(":vars")])
        reset_pairs.append((before, before + 1))
    resets.extend([cell("i32 n=9;"), cell("n", result=b"9"), cell(":quit")])
    anchor = "i32 cap_anchor=7;\n"
    declaration = padded("void resource_pad() { /*", "*/ }\n", CELL_LIMIT)
    statement = padded("if false { /*", "*/ }\n", CELL_LIMIT - len(anchor))
    retained = (declaration + anchor + statement).encode()
    assert len(retained) == SOURCE_LIMIT
    source_limit = [cell(":reset"), cell(anchor), cell(declaration), cell(statement),
        cell(":export retained-before.p"), cell("i32 overflow_guard=1;", done=1, diagnostic=b"SH28-LIMIT"),
        cell(":vars", stdout=b"cap_anchor : i32 = 7\n"), cell(":export retained-after.p"),
        cell(":reset"), cell(":vars"), cell("42", result=b"42"), cell(":quit")]
    output = 'text block="' + "x" * 1024 + '"; usize i=0; while i<1024 { CALL(block); i=i+1; }'
    result = [{"name": "long-session-1100-cells", "cells": long, "exit": 0},
              {"name": "compile-failure-rollback", "cells": rollback, "exit": 0},
              {"name": "reset-reclaims-allocations", "cells": resets, "exit": 0, "reset_pairs": reset_pairs},
              {"name": "retained-source-128k-boundary", "cells": source_limit, "exit": 0,
               "exports": {"retained-before.p": retained, "retained-after.p": retained}}]
    for name, call, channel in (("stdout", "io.print", "stdout"), ("stderr", "io.error", "stderr")):
        body = output.replace("CALL", call)
        result.append({"name": name + "-1m-boundary", "exit": 0,
            "cells": [cell(body, **{channel: b"x" * MIB}),
                      cell(call + '("Y");', **{channel: b"Y"}), cell(":quit")]})
        result.append({"name": name + "-1m-overflow", "exit": 1,
            "cells": [cell(body + call + '("Y");', done=1, diagnostic=b"SH28-RUNTIME", **{channel: b"x" * MIB}),
                      cell('io.println("UNREACHABLE");')], "completed": 1})
    result.append({"name": "runtime-fault-ends-worker", "exit": 1, "completed": 1,
        "cells": [cell("1 / 0", done=1, diagnostic=b"SH28-RUNTIME"), cell("42", result=b"42")]})
    return result


def decode(data: bytes) -> list[list[tuple[int, bytes]]]:
    groups = []
    group = []
    position = 0
    while position < len(data):
        if len(data) - position < HEADER.size:
            raise ValueError("truncated response header")
        magic, version, kind, length = HEADER.unpack_from(data, position)
        position += HEADER.size
        if magic != b"SH28" or version != 1 or kind not in (2, 3, 4, 5, 6) or length > MIB:
            raise ValueError("invalid response header")
        if length > len(data) - position:
            raise ValueError("truncated response payload")
        payload = data[position:position + length]
        position += length
        group.append((kind, payload))
        if kind == 5:
            if length != 4:
                raise ValueError("invalid completion status length")
            groups.append(group)
            group = []
    if group:
        raise ValueError("response without completion status")
    return groups


def verify_case(compiler: Path, output: Path, spec: dict, timeout_seconds: float = 120) -> dict:
    from windows_process_measure import run_measured

    directory = output / spec["name"]
    directory.mkdir()
    input_file = directory / "requests.bin"
    with input_file.open("wb") as stream:
        for request in spec["cells"]:
            payload = request["source"].encode("utf-8")
            if len(payload) > CELL_LIMIT:
                raise ValueError("fixture exceeds request size limit")
            stream.write(HEADER.pack(b"SH28", 1, 1, len(payload)) + payload)
    write(directory / "requests.json", {"cells": [{"source": item["source"], "expected_done": item["done"]}
                                                  for item in spec["cells"]]})
    command = [sys.executable, "-u", str(Path(__file__).resolve()), "--relay", str(compiler), str(input_file)]
    row = {"case": spec["name"], "status": "FAIL", "command": command,
           "request_count": len(spec["cells"]), "input_sha256": digest(input_file), "errors": []}
    try:
        measurement = run_measured(command, cwd=directory, sample_interval=.01,
            max_private_bytes=PRIVATE_LIMIT, max_captured_output_bytes=CAPTURE_LIMIT,
            timeout_seconds=min(120, timeout_seconds))
        # The relay writes exact bytes. Decoded measurement text cannot be a protocol oracle.
        measurement["stdout_decoded_characters"] = len(measurement.pop("stdout"))
        measurement["stderr_preview"] = measurement.pop("stderr")[:2048]
        row["measurement"] = measurement
        # A guard kill can prevent relay.json's finally block. The flushed
        # journal still locates the last completed cell; it never grants PASS.
        journal = directory / "checkpoints.jsonl"
        if journal.is_file():
            recovered = []
            for line in journal.read_text(encoding="utf-8").splitlines():
                try:
                    recovered.append(json.loads(line))
                except ValueError:
                    break
            row["last_flushed_checkpoint"] = recovered[-1] if recovered else None
            row["flushed_completion_count"] = len(recovered)
        for key in ("exit_code", "memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"):
            if measurement[key]:
                row["errors"].append(f"guard {key}: {measurement[key]}")
        if not measurement["job_assigned_before_child_execution"]:
            row["errors"].append("relay was not assigned to its Job before execution")
        state = json.loads((directory / "relay.json").read_text(encoding="utf-8"))
        row["relay"] = state
        if state["status"] != "PASS" or not state.get("relay_in_job_before_worker_launch") or not state.get("worker_in_inherited_job"):
            row["errors"].append("relay/worker Job or transport failure: " + state.get("error", ""))
        if state.get("worker_exit_code") != spec["exit"]:
            row["errors"].append(f"worker exit {state.get('worker_exit_code')}; expected {spec['exit']}")
        raw_path = directory / "worker-stdout.bin"
        data = raw_path.read_bytes()
        row["stdout_bytes"] = len(data)
        row["stdout_sha256"] = digest(raw_path)
        if (directory / "worker-stderr.bin").read_bytes():
            row["errors"].append("worker emitted unframed stderr")
        groups = decode(data)
        expected_count = spec.get("completed", len(spec["cells"]))
        row["completed_cells"] = len(groups)
        if len(groups) != expected_count or len(state["checkpoints"]) != expected_count:
            row["errors"].append(f"completed {len(groups)} cells; expected {expected_count}")
        for index, (frames, expected) in enumerate(zip(groups, spec["cells"])):
            def payloads(kind):
                return [payload for current, payload in frames if current == kind]
            problems = []
            if payloads(5) != [struct.pack("<I", expected["done"])]:
                problems.append("completion status")
            for kind, field in ((2, "stdout"), (6, "stderr")):
                if b"".join(payloads(kind)) != expected[field]:
                    problems.append(field + " differs")
            wanted = [] if expected["result"] is None else [expected["result"]]
            if payloads(4) != wanted:
                problems.append("result differs")
            diagnostic = b"".join(payloads(3))
            if expected["diagnostic"] is None:
                if diagnostic:
                    problems.append("unexpected diagnostic: " + diagnostic[:200].decode("utf-8", "replace"))
            elif expected["diagnostic"] not in diagnostic:
                problems.append("required diagnostic missing: " + diagnostic[:200].decode("utf-8", "replace"))
            if problems:
                row["errors"].append(f"cell {index}: " + "; ".join(problems))
        checkpoints = state["checkpoints"]
        if checkpoints:
            row["worker_peak_private_bytes"] = max(item["peak_private_bytes"] for item in checkpoints)
            row["worker_peak_working_set_bytes"] = max(item["peak_working_set_bytes"] for item in checkpoints)
        if "reset_pairs" in spec and len(checkpoints) == expected_count:
            releases = [checkpoints[before]["private_bytes"] - checkpoints[after]["private_bytes"]
                        for before, after in spec["reset_pairs"]]
            row["reset_released_private_bytes"] = releases
            # Two 12 MiB tracked allocations must visibly release at least half.
            if min(releases) < 12 * MIB:
                row["errors"].append("reset did not release at least 12 MiB of the 24 MiB allocation fixture")
            row["reset_baseline_private_bytes"] = checkpoints[0]["private_bytes"]
        for filename, wanted in spec.get("exports", {}).items():
            exported = (directory / filename).read_bytes()
            if exported != wanted:
                row["errors"].append(f"{filename}: retained-source boundary/rollback differs")
        if not row["errors"]:
            row["status"] = "PASS"
    except (OSError, ValueError, RuntimeError, KeyError) as error:
        row["errors"].append(str(error))
    write(directory / "result.json", row)
    return row


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "--relay":
        if len(sys.argv) != 4:
            return 90
        return relay(Path(sys.argv[2]).resolve(strict=True), Path(sys.argv[3]).resolve(strict=True))
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True, help="fresh evidence directory")
    args = parser.parse_args()
    compiler = args.compiler.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    identity = {"path": str(compiler), "bytes": compiler.stat().st_size, "sha256": digest(compiler)}
    report = {"schema": "openc.sh28.worker_resources.v1", "status": "FAIL", "compiler": identity,
        "limits": {"job_private_bytes": PRIVATE_LIMIT, "combined_output_bytes_per_case": CAPTURE_LIMIT,
                   "timeout_seconds_per_case": 120, "timeout_seconds_suite": 120,
                   "request_payload_bytes": CELL_LIMIT,
                   "retained_source_bytes": SOURCE_LIMIT, "output_payload_bytes_per_channel_per_cell": MIB},
        "measurement_scope": "128 MiB hard Job covers Python relay plus inherited VM worker; no overhead subtracted",
        "worker_high_water_scope": "Windows PeakPagefileUsage at each completion, before next request; incomplete cases may lack final worker sample; Job high-water remains authoritative",
        "cases": []}
    write(output / "report.json", report)
    started = time.monotonic()
    for spec in cases():
        remaining = 120 - (time.monotonic() - started)
        if remaining <= 0:
            row = {"case": spec["name"], "status": "FAIL", "errors": ["120-second suite deadline exhausted"]}
        else:
            row = verify_case(compiler, output, spec, remaining)
        report["cases"].append(row)
        write(output / "report.json", report)
        print(row["status"], row["case"], "; ".join(row["errors"][:3]), flush=True)
    report["compiler_unchanged"] = identity["sha256"] == digest(compiler)
    report["elapsed_seconds"] = round(time.monotonic() - started, 6)
    report["status"] = "PASS" if report["compiler_unchanged"] and all(row["status"] == "PASS" for row in report["cases"]) else "FAIL"
    peaks = [row["measurement"]["peak_job_private_bytes"] for row in report["cases"] if "measurement" in row]
    report["peak_job_private_bytes"] = max(peaks) if peaks else None
    write(output / "report.json", report)
    print(json.dumps({"status": report["status"], "peak_job_private_bytes": report["peak_job_private_bytes"],
                      "report": str(output / "report.json")}), flush=True)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
