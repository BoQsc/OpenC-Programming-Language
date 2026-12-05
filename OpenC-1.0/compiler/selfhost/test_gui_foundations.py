import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("gui_foundation_generator", ROOT / "scripts/generate_gui_foundations.py")
GENERATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(GENERATOR)


class FoundationSourceTests(unittest.TestCase):
    def test_six_lessons_share_the_exact_host(self):
        outputs = GENERATOR.generate(ROOT)
        host = (ROOT / GENERATOR.BASE / "host.p.in").read_text(encoding="utf-8")
        manifest = json.loads(outputs["docs/sh29_examples/manifest.json"])
        lessons = [row for row in manifest["examples"] if row["id"].startswith("gui-")]
        self.assertEqual(len(lessons), 6)
        for lesson in lessons:
            folder = "docs/sh29_examples/" + lesson["id"]
            source = outputs[folder + "/task.p"]
            provenance = json.loads(outputs[folder + "/provenance.json"])
            self.assertEqual(provenance["host_sha256"], hashlib.sha256(host.encode()).hexdigest())
            self.assertEqual(provenance["source_sha256"], hashlib.sha256(source).hexdigest())
            self.assertFalse(provenance["execution_verified"])
            self.assertNotIn(b"@CONFIG@", source)
            self.assertEqual(lesson["args"], ["--hidden"])
            self.assertEqual(lesson["cases"][0]["expected_stdout"], lesson["id"] + " result=0\n")

    def test_generation_is_deterministic_and_preserves_existing_lessons(self):
        self.assertEqual(GENERATOR.generate(ROOT), GENERATOR.generate(ROOT))
        originals = json.loads((ROOT / "docs/sh29_examples/manifest.json").read_text())["examples"]
        generated = json.loads(GENERATOR.generate(ROOT)["docs/sh29_examples/manifest.json"])["examples"]
        self.assertEqual([row for row in originals if not row["id"].startswith("gui-")],
                         [row for row in generated if not row["id"].startswith("gui-")])

    def invalid_catalog(self, change):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            folder = root / GENERATOR.BASE
            folder.mkdir(parents=True)
            catalog = json.loads((ROOT / GENERATOR.BASE / "catalog.json").read_text())
            change(catalog)
            (folder / "catalog.json").write_text(json.dumps(catalog))
            (folder / "host.p.in").write_bytes((ROOT / GENERATOR.BASE / "host.p.in").read_bytes())
            (root / "docs/sh29_examples/manifest.json").write_text('{"examples": []}')
            with self.assertRaises(ValueError):
                GENERATOR.generate(root)

    def test_duplicate_identity_rejected(self):
        self.invalid_catalog(lambda catalog: catalog["examples"].append(catalog["examples"][0]))

    def test_traversal_rejected(self):
        self.invalid_catalog(lambda catalog: catalog["examples"][0].update(id="gui-../../outside"))

    def test_unbounded_workload_rejected(self):
        self.invalid_catalog(lambda catalog: catalog["examples"][0].update(rows=1000000000))

    def test_fractional_workload_rejected(self):
        self.invalid_catalog(lambda catalog: catalog["examples"][0].update(rows=1.5))

    def test_boolean_workload_rejected(self):
        self.invalid_catalog(lambda catalog: catalog["examples"][0].update(rows=True))

    def test_idle_wait_and_backpressure_are_explicit(self):
        source = (ROOT / GENERATOR.BASE / "host.p.in").read_text()
        self.assertNotIn("Sleep", source)
        self.assertNotIn("SetTimer", source)
        self.assertIn("received = get_message", source)
        self.assertIn("batch < 8", source)
        self.assertIn("events == posted", source)
        self.assertIn("scope close_window(window)", source)
        self.assertIn("scope close_window(temporary)", source)

    def test_check_rejects_missing_or_changed_sources_without_repairing(self):
        for missing in (False, True):
            with self.subTest(missing=missing), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                folder = root / GENERATOR.BASE
                folder.mkdir(parents=True)
                for name in ("catalog.json", "host.p.in"):
                    (folder / name).write_bytes((ROOT / GENERATOR.BASE / name).read_bytes())
                manifest = root / "docs/sh29_examples/manifest.json"
                manifest.write_bytes((ROOT / "docs/sh29_examples/manifest.json").read_bytes())
                for name, raw in GENERATOR.generate(root).items():
                    target = root / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(raw)
                changed = root / "docs/sh29_examples/gui-idle/task.p"
                if missing:
                    changed.unlink()
                else:
                    changed.write_bytes(b"not the canonical lesson\n")
                with patch.object(GENERATOR, "ROOT", root), patch("sys.argv", ["generate", "--check"]):
                    with self.assertRaisesRegex(ValueError, "Stale GUI foundation outputs"):
                        GENERATOR.main()
                if missing:
                    self.assertFalse(changed.exists())
                else:
                    self.assertEqual(changed.read_bytes(), b"not the canonical lesson\n")


if __name__ == "__main__":
    unittest.main()
