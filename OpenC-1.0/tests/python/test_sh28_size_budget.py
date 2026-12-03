"""The SH-28 gate counts overlays and rejects malformed PE layouts."""
import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

MODULE = Path(__file__).resolve().parents[2] / "compiler/selfhost/sh28_size_budget.py"
SPEC = importlib.util.spec_from_file_location("sh28_size_budget", MODULE)
BUDGET = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUDGET)


def image() -> bytearray:
    raw = bytearray(1024)
    raw[:2] = b"MZ"
    struct.pack_into("<I", raw, 60, 128)
    raw[128:132] = b"PE\0\0"
    struct.pack_into("<HH", raw, 132, 0x8664, 1)
    struct.pack_into("<H", raw, 148, 240)
    struct.pack_into("<H", raw, 152, 0x20b)
    struct.pack_into("<I", raw, 212, 512)
    raw[392:397] = b".text"
    struct.pack_into("<IIII", raw, 400, 512, 4096, 512, 512)
    return raw


class SizeBudgetTests(unittest.TestCase):
    def inspect(self, data: bytes) -> dict:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "openc.exe"
            path.write_bytes(data)
            return BUDGET.inspect(path)

    def test_complete_file_boundary_includes_overlay(self):
        raw = image()
        raw.extend(bytes(BUDGET.HARD_LIMIT_BYTES - len(raw)))
        accepted = self.inspect(raw)
        self.assertEqual("PASS", accepted["status"])
        self.assertFalse(accepted["within_target"])
        self.assertEqual(0, accepted["remaining_hard_limit_bytes"])
        rejected = self.inspect(raw + b"x")
        self.assertEqual("FAIL", rejected["status"])
        self.assertTrue(rejected["valid_pe32_plus"])
        self.assertEqual(-1, rejected["remaining_hard_limit_bytes"])

    def test_overlapping_sections_rejected(self):
        raw = image()
        struct.pack_into("<H", raw, 134, 2)
        raw[432:437] = b".data"
        struct.pack_into("<IIII", raw, 440, 256, 8192, 256, 640)
        result = self.inspect(raw)
        self.assertEqual("FAIL", result["status"])
        self.assertIn("overlapping", result["error"])

    def test_section_cannot_escape_file(self):
        raw = image()
        struct.pack_into("<I", raw, 412, 1024)
        self.assertEqual("FAIL", self.inspect(raw)["status"])

    def test_truncated_or_foreign_executable_rejected(self):
        for raw in (b"", b"MZ", image()[:400]):
            self.assertEqual("FAIL", self.inspect(raw)["status"])
        raw = image()
        struct.pack_into("<H", raw, 132, 0x14c)
        self.assertEqual("FAIL", self.inspect(raw)["status"])


if __name__ == "__main__":
    unittest.main()
