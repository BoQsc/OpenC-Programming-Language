"""Inspect the complete Windows executable and enforce SH-28's shipping limit."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct

TARGET_BYTES = 10 * 1024 * 1024
HARD_LIMIT_BYTES = 12 * 1024 * 1024


def inspect(path: Path) -> dict:
    size = path.stat().st_size
    result = {"schema": "openc.sh28.executable_size.v1", "status": "FAIL",
              "path": str(path.resolve()), "bytes": size,
              "target_bytes": TARGET_BYTES, "hard_limit_bytes": HARD_LIMIT_BYTES,
              "within_target": size <= TARGET_BYTES, "within_hard_limit": size <= HARD_LIMIT_BYTES,
              "remaining_hard_limit_bytes": HARD_LIMIT_BYTES - size, "sections": []}
    if size > 64 * 1024 * 1024:
        result["error"] = "executable exceeds inspection budget"
        return result
    data = path.read_bytes()
    result["sha256"] = hashlib.sha256(data).hexdigest()
    try:
        if len(data) < 64 or data[:2] != b"MZ":
            raise ValueError("missing DOS header")
        pe = struct.unpack_from("<I", data, 60)[0]
        if pe + 24 > size or data[pe:pe+4] != b"PE\0\0":
            raise ValueError("missing PE header")
        machine, count = struct.unpack_from("<HH", data, pe+4)
        optional_bytes = struct.unpack_from("<H", data, pe+20)[0]
        if machine != 0x8664 or not 1 <= count <= 96 or optional_bytes < 112:
            raise ValueError("not a supported x64 PE image")
        optional = pe+24
        table = optional+optional_bytes
        if table+40*count > size or struct.unpack_from("<H", data, optional)[0] != 0x20b:
            raise ValueError("invalid PE32+ section table")
        headers = struct.unpack_from("<I", data, optional+60)[0]
        if headers > size or headers < table+40*count:
            raise ValueError("invalid image headers size")
        regions = []
        for index in range(count):
            at = table+40*index
            name = data[at:at+8].split(b"\0", 1)[0].decode("ascii", errors="strict")
            virtual_bytes, rva, file_bytes, offset = struct.unpack_from("<IIII", data, at+8)
            if file_bytes and (offset < headers or offset+file_bytes > size):
                raise ValueError("section outside complete executable")
            if file_bytes:
                regions.append((offset, offset+file_bytes))
            result["sections"].append({"name": name, "rva": rva,
                "virtual_bytes": virtual_bytes, "file_bytes": file_bytes, "offset": offset})
        regions.sort()
        if any(left[1] > right[0] for left, right in zip(regions, regions[1:])):
            raise ValueError("overlapping file sections")
        result["headers_bytes"] = headers
        result["section_file_bytes"] = sum(end-start for start,end in regions)
        result["non_section_file_bytes"] = size-result["section_file_bytes"]
        result["valid_pe32_plus"] = True
        if result["within_hard_limit"]:
            result["status"] = "PASS"
        else:
            result["error"] = "complete executable exceeds 12 MiB"
    except (ValueError, UnicodeError, struct.error) as error:
        result["valid_pe32_plus"] = False
        result["error"] = str(error)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    report = inspect(args.executable.resolve(strict=True))
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
