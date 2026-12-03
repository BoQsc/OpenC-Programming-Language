"""Exercise the shipping session transport, including malformed binary input."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import struct
import subprocess

HEADER = struct.Struct("<4sIII")


def request(cell: str) -> bytes:
    payload = cell.encode("utf-8")
    return HEADER.pack(b"SH28", 1, 1, len(payload)) + payload


def frames(data: bytes) -> list[tuple[int, bytes]]:
    result = []
    position = 0
    while position < len(data):
        assert len(data) - position >= HEADER.size, "truncated response header"
        magic, version, kind, size = HEADER.unpack_from(data, position)
        position += HEADER.size
        assert magic == b"SH28" and version == 1, "unframed response"
        assert kind in (2, 3, 4, 5, 6), "unknown response kind"
        assert size <= 1048576 and size <= len(data) - position, "invalid response size"
        result.append((kind, data[position:position + size]))
        position += size
    return result


def verify(compiler: Path) -> dict:
    cases = [
        ("persistent-no-replay", b"".join(map(request, [
            'i32 x = 1; io.println("once");', 'x = x + 1; x', ':type x + 2', ':vars', ':quit'])), 0),
        ("compile-failure-retains-session", b"".join(map(request, [
            'i32 x = 7;', 'unknown_binding + 1', 'x', ':quit'])), 0),
        ("payload-cannot-forge-frame", request('io.println("SH28");') + request(':quit'), 0),
        ("stderr-is-framed", request('io.error("warning\\n");') + request(':quit'), 0),
        ("runtime-fault-ends-worker", request('1 / 0') + request('42'), 1),
        ("partial-header", b"SH", 2),
        ("invalid-magic", HEADER.pack(b"BAD!", 1, 1, 0), 2),
        ("invalid-version", HEADER.pack(b"SH28", 2, 1, 0), 2),
        ("invalid-kind", HEADER.pack(b"SH28", 1, 99, 0), 2),
        ("oversized-request", HEADER.pack(b"SH28", 1, 1, 65537), 2),
        ("truncated-payload", HEADER.pack(b"SH28", 1, 1, 20) + b"short", 2),
    ]
    rows = []
    for name, data, expected in cases:
        process = subprocess.run([str(compiler), "--sh28-session-worker"], input=data,
                                 capture_output=True, timeout=30)
        error = ""
        try:
            decoded = frames(process.stdout)
            assert process.returncode == expected, f"exit {process.returncode}, expected {expected}"
            assert process.stderr == b"", "worker emitted unframed stderr"
            if name == "persistent-no-replay":
                assert b"".join(payload for kind, payload in decoded if kind == 2) == b"once\ni32\nx : i32 = 2\n"
                assert [payload for kind, payload in decoded if kind == 4] == [b"2"]
                assert sum(kind == 5 for kind, _ in decoded) == 5
            if name == "compile-failure-retains-session":
                assert any(kind == 3 and payload for kind, payload in decoded)
                assert [payload for kind, payload in decoded if kind == 4] == [b"7"]
            if name == "payload-cannot-forge-frame":
                assert any(kind == 2 and payload == b"SH28\n" for kind, payload in decoded)
            if name == "stderr-is-framed":
                assert any(kind == 6 and payload == b"warning\n" for kind, payload in decoded)
            if name == "runtime-fault-ends-worker":
                assert any(kind == 3 and payload for kind, payload in decoded)
                assert not any(kind == 4 and payload == b"42" for kind, payload in decoded)
        except (AssertionError, struct.error) as failure:
            error = str(failure)
        rows.append({"case": name, "passed": not error, "error": error,
                     "exit_code": process.returncode, "stdout_hex": process.stdout.hex(),
                     "stderr": process.stderr.decode("utf-8", errors="replace")})
    return {"schema": "openc.sh28.worker_transport.v1", "status": "PASS" if all(row["passed"] for row in rows) else "FAIL", "cases": rows}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = verify(args.compiler.resolve(strict=True))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "failed": [row for row in report["cases"] if not row["passed"]]}, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
