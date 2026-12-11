"""Portable host-profile freezing must not weaken network acceptance budgets."""
import copy
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
import verify_sh38_network as network


class ProfileTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='openc-sh38-host-profile-')
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.template = json.loads((ROOT / 'proposals/0002-friendly-scripting/fixtures/network-load-profile.json').read_text(encoding='utf-8'))
        self.observed = {'architecture': 'AMD64', 'cpu': 'Independent Windows CI host', 'logical_processors': 4,
                         'memory_bytes': 16 * 1024 * 1024 * 1024, 'windows': 'Windows Server 2025', 'build': '26100'}

    def freeze(self, template=None, observed=None):
        source = self.directory / 'template.json'
        source.write_text(json.dumps(template or self.template), encoding='utf-8')
        destination = self.directory / 'host.json'
        with patch.object(network, 'hardware', return_value=observed or self.observed):
            value = network.freeze_profile(source, destination)
        return value, source, destination

    def test_different_cpu_is_valid_and_exact_template_is_bound(self):
        value, source, destination = self.freeze()
        self.assertEqual(value['hardware'], self.observed)
        self.assertEqual(value['schema'], 'openc.sh38.network_host_profile.v1')
        self.assertEqual(value['status'], 'FROZEN')
        self.assertEqual(value['template']['sha256'], hashlib.sha256(source.read_bytes()).hexdigest())
        self.assertEqual(value['template']['path'], str(source.resolve()))
        self.assertGreater(value['frozen_monotonic_ns'], 0)
        self.assertTrue(destination.is_file())
        for key in ('minimum_simultaneous_connections', 'minimum_completed_requests', 'minimum_duration_seconds',
                    'maximum_p99_latency_ms', 'maximum_server_private_bytes'):
            self.assertEqual(value[key], self.template[key])

    def test_insufficient_machine_is_rejected(self):
        observed = dict(self.observed, memory_bytes=1024 * 1024 * 1024)
        with self.assertRaises(AssertionError):
            self.freeze(observed=observed)
        self.assertFalse((self.directory / 'host.json').exists())

    def test_weaker_budgets_are_rejected(self):
        for key, value in (('minimum_simultaneous_connections', 1999), ('minimum_completed_requests', 19999),
                           ('minimum_duration_seconds', 29), ('maximum_p99_latency_ms', 1001),
                           ('maximum_server_private_bytes', 256 * 1024 * 1024 + 1)):
            with self.subTest(key=key):
                template = copy.deepcopy(self.template)
                template[key] = value
                with self.assertRaises(AssertionError):
                    self.freeze(template=template)
                self.assertFalse((self.directory / 'host.json').exists())

    def test_mismatched_driver_is_rejected(self):
        template = dict(self.template, driver_sha256='0' * 64)
        with self.assertRaises(AssertionError):
            self.freeze(template=template)
        self.assertFalse((self.directory / 'host.json').exists())


if __name__ == '__main__':
    unittest.main()
