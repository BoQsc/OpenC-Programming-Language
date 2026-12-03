import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

import verify_sh27_worker_pool as verifier


class PatchLocationTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        source = self.root / "compiler/selfhost/source"
        source.mkdir(parents=True)
        self.names = ["source_without_initial_bom", "record_stride", *(
            value[0] for value in verifier.PHASES.values())]
        self.source = "\n".join(f"unsafe usize {name}() {{ return 0; }}" for name in self.names)
        (source / "main.p").write_text(self.source, encoding="utf-8")
        (source.parent / "openc.project.json").write_text(json.dumps({
            "modules": {"openc.selfhost.main": ["source/main.p"]}}), encoding="utf-8")
        runtime_entries = getattr(self, "runtime_entries", 3)
        if runtime_entries == 4:
            (source / "backend_native_image.p").write_text("    pe32_put_u32(pdata, layout.text_rva + 256);\n")
            (source.parent / "openc.project.json").write_text(json.dumps({
                "modules": {"openc.selfhost.main": ["source/main.p", "source/backend_native_image.p"]}}))
        functions = len(self.names) + runtime_entries
        text_bytes = functions * 192
        self.pdata_raw = 512 + text_bytes
        pdata_bytes = (functions * 12 + 63) // 64 * 64
        rdata_raw = self.pdata_raw + pdata_bytes
        self.image = bytearray(rdata_raw + 128)
        self.image[:2] = b"MZ"
        struct.pack_into("<I", self.image, 60, 64)
        self.image[64:68] = b"PE\0\0"
        struct.pack_into("<HH", self.image, 68, 0x8664, 3)
        struct.pack_into("<H", self.image, 84, 240)
        struct.pack_into("<H", self.image, 88, 0x20B)
        for index, (name, size, rva, raw_size, raw) in enumerate([
            (b".text", text_bytes, 4096, text_bytes, 512),
            (b".pdata", functions * 12, 8192, pdata_bytes, self.pdata_raw),
            (b".rdata", 128, 12288, 128, rdata_raw),
        ]):
            at = 328 + index * 40
            self.image[at:at + len(name)] = name
            struct.pack_into("<IIII", self.image, at + 8, size, rva, raw_size, raw)
        for index in range(functions):
            struct.pack_into("<III", self.image, self.pdata_raw + index * 12,
                4096 + index * 192, 4096 + (index + 1) * 192, 16384)
        if runtime_entries == 4:
            for index in range(3):
                struct.pack_into("<III", self.image, self.pdata_raw + index * 12,
                                 4096 + index * 64, 4096 + (index + 1) * 64, 16384)
            struct.pack_into("<III", self.image, self.pdata_raw + 36,
                             4096 + 256, 4096 + 4 * 192, 16384)
        for index, (_, count) in enumerate(verifier.PHASES.values()):
            offset = 512 + (index + 2 + runtime_entries) * 192
            for number in range(count):
                at = offset + number * 16
                self.image[at:at + len(verifier.CREATE_CALL)] = verifier.CREATE_CALL

    def locate(self):
        with patch.object(verifier, "ROOT", self.root):
            return verifier.patch_locations(bytes(self.image))

    def test_exact_function_and_call_site_joins(self):
        sections, locations, hashes = self.locate()
        self.assertEqual(set(sections), {".text", ".pdata", ".rdata"})
        self.assertEqual({name: len(value) for name, value in locations.items()},
            {name: count for name, (_, count) in verifier.PHASES.items()})
        self.assertEqual(locations["flow"], [1664, 1680, 1696, 1712])
        self.assertEqual(hashes["source/main.p"], hashlib.sha256(
            (self.root / "compiler/selfhost/source/main.p").read_bytes()).hexdigest())

    def test_rejects_non_pe(self):
        self.image[:2] = b"XX"
        with self.assertRaises(ValueError):
            self.locate()

    def test_sh28_console_entry_shifts_authored_function_join(self):
        self.runtime_entries = 4
        self.setUp()
        _, locations, _ = self.locate()
        self.assertEqual(locations["flow"], [1856, 1872, 1888, 1904])
        (self.root / "compiler/selfhost/source/backend_native_image.p").write_text("    pe32_put_u32(pdata, layout.text_rva + 512);\n")
        struct.pack_into("<I", self.image, self.pdata_raw + 36, 4096 + 512)
        self.assertEqual(self.locate()[1]["flow"], [1856, 1872, 1888, 1904])
        struct.pack_into("<I", self.image, self.pdata_raw + 36, 4096 + 257)
        with self.assertRaisesRegex(ValueError, "console entry"):
            self.locate()

    def test_rejects_wrong_architecture(self):
        struct.pack_into("<H", self.image, 68, 0x14C)
        with self.assertRaises(ValueError):
            self.locate()

    def test_rejects_section_outside_file(self):
        struct.pack_into("<I", self.image, 328 + 80 + 20, len(self.image))
        with self.assertRaises(ValueError):
            self.locate()

    def test_rejects_unwind_range_overlap(self):
        struct.pack_into("<I", self.image, self.pdata_raw + 12, 4096)
        with self.assertRaises(ValueError):
            self.locate()

    def test_rejects_changed_creation_encoding(self):
        self.image[1664] = 0x90
        with self.assertRaises(ValueError):
            self.locate()

    def test_rejects_source_order_anchor_change(self):
        (self.root / "compiler/selfhost/source/main.p").write_text(
            self.source.replace("record_stride", "renamed_stride"), encoding="utf-8")
        with self.assertRaises(ValueError):
            self.locate()

    def test_rejects_source_function_count_change(self):
        (self.root / "compiler/selfhost/source/main.p").write_text(
            self.source + "\nunsafe usize extra() { return 0; }", encoding="utf-8")
        with self.assertRaises(ValueError):
            self.locate()


class FallbackPhaseTests(unittest.TestCase):
    def test_publication_failure_preserves_earlier_frontend_preparation(self):
        observed = {"object_cache": {"prepare_parallel": True, "publish_parallel": False},
                    "frontend_cache": {"prepare_parallel": True, "identity_parallel": True}}
        for ordinal in (1, 2):
            name = f"publication-create-{ordinal}"
            self.assertTrue(verifier.fallback_observed(name, observed, True))
            for section, field, wrong in (("object_cache", "publish_parallel", True),
                                          ("object_cache", "prepare_parallel", False),
                                          ("frontend_cache", "prepare_parallel", False),
                                          ("frontend_cache", "identity_parallel", False)):
                with self.subTest(ordinal=ordinal, field=field):
                    broken = copy.deepcopy(observed)
                    broken[section][field] = wrong
                    self.assertFalse(verifier.fallback_observed(name, broken, True))

    def test_missing_api_and_identity_faults_still_require_their_own_fallbacks(self):
        missing = {"flow_threads_launched": False,
                   "native_parallel_profile": {"launch_completed": False},
                   "object_cache": {"prepare_parallel": False, "publish_parallel": False},
                   "frontend_cache": {"prepare_parallel": False, "identity_parallel": False}}
        for api in verifier.APIS:
            self.assertTrue(verifier.fallback_observed("missing-cold-" + api, missing, True))
        broken = copy.deepcopy(missing)
        broken["object_cache"]["publish_parallel"] = True
        self.assertFalse(verifier.fallback_observed("missing-cold-CreateThreadpoolWork", broken, True))
        identity = {"object_cache": {"prepare_parallel": True, "publish_parallel": True},
                    "frontend_cache": {"prepare_parallel": True, "identity_parallel": False}}
        self.assertTrue(verifier.fallback_observed("identity-create-1", identity, True))
        identity["frontend_cache"]["identity_parallel"] = True
        self.assertFalse(verifier.fallback_observed("identity-create-1", identity, True))
        self.assertFalse(verifier.fallback_observed("native-create-1", {}, False))
        self.assertFalse(verifier.fallback_observed("flow-create-1", {}, False))


if __name__ == "__main__":
    unittest.main()
