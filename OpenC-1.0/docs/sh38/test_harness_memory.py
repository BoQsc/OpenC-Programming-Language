"""Pure-Python regressions for bounded verifier memory; not compiler qualification."""
from array import array
import asyncio
import hashlib
import io
import math
from pathlib import Path
import random
import statistics
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'compiler/selfhost'))
import verify_sh38_binary as binary
import verify_sh38_documents as documents
import verify_sh38_network as network


class TracedReader(io.BytesIO):
    def __init__(self, data):
        super().__init__(data)
        self.read_sizes = []
        self.seek_positions = []

    def read(self, size=-1):
        if not 0 <= size <= 1024*1024:
            raise AssertionError('Unbounded or oversized verifier read')
        self.read_sizes.append(size)
        return super().read(size)

    def seek(self, offset, whence=0):
        self.seek_positions.append((offset, whence))
        return super().seek(offset, whence)


class TracedPath:
    def __init__(self, data):
        self.reader = TracedReader(data)

    def open(self, mode):
        if mode != 'rb':
            raise AssertionError('Expected binary read')
        return self.reader

    def read_bytes(self):
        raise AssertionError('Whole-file reads are forbidden')


class WriteRecorder:
    def __init__(self, stream, sizes):
        self.stream = stream
        self.sizes = sizes

    def __enter__(self):
        return self

    def __exit__(self, *exception):
        self.stream.close()

    def write(self, data):
        self.sizes.append(len(data))
        return self.stream.write(data)


class TracedDestination:
    def __init__(self, path):
        self.path = path
        self.write_sizes = []

    def open(self, mode):
        return WriteRecorder(self.path.open(mode), self.write_sizes)

    def stat(self):
        return self.path.stat()


class FakeLoop:
    def __init__(self, chunks):
        self.chunks = iter(chunks)
        self.read_sizes = []

    async def sock_recv(self, connection, size):
        self.read_sizes.append(size)
        if size != 4096:
            raise AssertionError('Network receive allocation changed')
        data = next(self.chunks, b'')
        if len(data) > size:
            raise AssertionError('Fake socket exceeded requested read')
        return data


def response():
    return b'HTTP/1.1 200 OK\r\nContent-Length: 12\r\nConnection: keep-alive\r\n\r\nOpenC SH-38\n'


class StreamingHelpers(unittest.TestCase):
    def test_hash_streams_full_content_in_one_mib_chunks(self):
        payload = b'OpenC\0\xff' * 310000
        expected = hashlib.sha256(payload).hexdigest()
        for helper in (binary.sha, network.sha):
            with self.subTest(helper=helper.__module__):
                path = TracedPath(payload)
                self.assertEqual(helper(path), expected)
                self.assertGreater(len(path.reader.read_sizes), 2)
                self.assertEqual(set(path.reader.read_sizes), {1024*1024})

    def test_empty_hash(self):
        for helper in (binary.sha, network.sha):
            self.assertEqual(helper(TracedPath(b'')), hashlib.sha256(b'').hexdigest())

    def test_padded_fixture_preserves_prefix_and_zero_tail(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            prefix = root / 'prefix.bin'
            header = bytes(range(256))
            prefix.write_bytes(header)
            output = root / 'padded.bin'
            traced = TracedDestination(output)
            size = 2*1024*1024 + 19
            binary.padded_fixture(traced, size, prefix)
            self.assertEqual(output.stat().st_size, size)
            self.assertTrue(traced.write_sizes)
            self.assertLessEqual(max(traced.write_sizes), 1024*1024)
            with output.open('rb') as stream:
                self.assertEqual(stream.read(len(header)), header)
                while chunk := stream.read(1024*1024):
                    self.assertFalse(any(chunk))

    def test_zero_and_exact_prefix_fixture(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            empty = root / 'empty.bin'
            binary.padded_fixture(empty, 0)
            self.assertEqual(empty.stat().st_size, 0)
            prefix = root / 'prefix.bin'
            prefix.write_bytes(b'header')
            output = root / 'same.bin'
            binary.padded_fixture(output, 6, prefix)
            with output.open('rb') as stream:
                self.assertEqual(stream.read(7), b'header')

    def test_oversized_prefix_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            prefix = root / 'prefix.bin'
            prefix.write_bytes(b'header')
            with self.assertRaises(AssertionError):
                binary.padded_fixture(root / 'short.bin', 5, prefix)

    def test_pe_reader_reads_only_offset_and_section_count(self):
        path = TracedPath(binary.pe_fixture())
        self.assertEqual(binary.pe_section_count(path), 1)
        self.assertEqual(path.reader.read_sizes, [4, 2])
        self.assertEqual(path.reader.seek_positions, [(60, 0), (134, 0)])

    def test_truncated_pe_rejected(self):
        with self.assertRaises(struct.error):
            binary.pe_section_count(TracedPath(bytes(63)))
        invalid = bytearray(64)
        struct.pack_into('<I', invalid, 60, 0xffffffff)
        with self.assertRaises(struct.error):
            binary.pe_section_count(TracedPath(invalid))


class NetworkMemoryHelpers(unittest.TestCase):
    def test_packed_percentiles_exactly_match_previous_statistics(self):
        generator = random.Random(3842)
        for count in (1, 2, 3, 7, 16, 31, 128, 513):
            cases = ([generator.random()*1000 for index in range(count)],
                [1.0]*count, list(map(float, range(count))), list(map(float, range(count-1, -1, -1))))
            for samples in cases:
                with self.subTest(count=count, first=samples[0]):
                    ordered = sorted(samples)
                    packed = array('d', samples)
                    expected = {'median_ms': statistics.median(samples),
                        'p95_ms': ordered[int(count*.95)], 'p99_ms': ordered[int(count*.99)], 'max_ms': max(samples)}
                    self.assertEqual(network.latency_summary(packed), expected)
                    self.assertEqual(packed.itemsize, 8)

    def test_empty_percentiles_rejected(self):
        with self.assertRaises(AssertionError):
            network.latency_summary(array('d'))

    def test_fragmented_header_and_body(self):
        for size in (1, 2, 7, len(response())):
            with self.subTest(fragment=size):
                pending = bytearray()
                loop = FakeLoop([response()[index:index+size] for index in range(0, len(response()), size)])
                asyncio.run(network.health_response(loop, None, pending))
                self.assertFalse(pending)
                self.assertEqual(set(loop.read_sizes), {4096})

    def test_coalesced_response_remains_available(self):
        pending = bytearray(response()+response())
        loop = FakeLoop([])
        asyncio.run(network.health_response(loop, None, pending))
        self.assertEqual(pending, response())
        asyncio.run(network.health_response(loop, None, pending))
        self.assertFalse(pending)
        self.assertFalse(loop.read_sizes)

    def test_bad_status_wrong_length_bad_body_and_early_eof_rejected(self):
        for data in (response().replace(b'200 OK', b'500 Error'),
                     response().replace(b'Length: 12', b'Length: 99'),
                     response().replace(b'OpenC', b'wrong'), response()[:-1]):
            with self.subTest(data=data):
                with self.assertRaises(AssertionError):
                    asyncio.run(network.health_response(FakeLoop([data]), None, bytearray()))

    def test_header_limit_is_enforced(self):
        oversized = b'X'*65537+b'\r\n\r\n'
        loop = FakeLoop([oversized[index:index+4096] for index in range(0, len(oversized), 4096)])
        with self.assertRaises(AssertionError):
            asyncio.run(network.health_response(loop, None, bytearray()))


class BoundedSpoolStream:
    def __init__(self, stream, failure=None):
        self.stream = stream
        self.failure = failure
        self.read_sizes = []
        self.write_sizes = []
        self.written_bytes = 0

    @property
    def closed(self):
        return self.stream.closed

    def read(self, size=-1):
        if not 0 <= size <= 32768:
            raise AssertionError('Unbounded or oversized latency spool read')
        self.read_sizes.append(size)
        if self.failure == 'read':
            raise OSError('injected read failure')
        return self.stream.read(size)

    def readinto(self, buffer):
        data = self.read(memoryview(buffer).nbytes)
        memoryview(buffer).cast('B')[:len(data)] = data
        return len(data)

    def write(self, data):
        size = memoryview(data).nbytes
        if not 0 <= size <= 32768:
            raise AssertionError('Unbounded or oversized latency spool write')
        self.write_sizes.append(size)
        if self.failure == 'write':
            raise OSError('injected write failure')
        written = self.stream.write(data)
        self.written_bytes += written
        return written

    def seek(self, offset, whence=0):
        return self.stream.seek(offset, whence)

    def tell(self):
        return self.stream.tell()

    def flush(self):
        return self.stream.flush()

    def close(self):
        return self.stream.close()


class LatencySpoolTests(unittest.TestCase):
    def assert_buffer_bound(self, spool):
        self.assertIsInstance(spool.buffer, array)
        self.assertEqual(spool.buffer.typecode, 'd')
        self.assertEqual(spool.buffer.itemsize, 8)
        self.assertLessEqual(len(spool.buffer), 4096)
        self.assertLessEqual(len(spool.buffer)*spool.buffer.itemsize, 32768)

    def assert_spool_summary(self, samples):
        ordered = sorted(samples)
        count = len(samples)
        expected = {'median_ms': statistics.median(samples),
            'p95_ms': ordered[int(count*.95)], 'p99_ms': ordered[int(count*.99)],
            'max_ms': max(samples)}
        with network.LatencySpool() as spool:
            self.assertEqual(spool.BLOCK_ITEMS, 4096)
            for value in samples:
                spool.append(value)
                self.assert_buffer_bound(spool)
            self.assertEqual(spool.count, count)
            self.assertEqual(spool.maximum, expected['max_ms'])
            self.assertEqual(spool.summary(), expected)
            self.assert_buffer_bound(spool)
        self.assertTrue(spool.stream.closed)

    def test_single_pair_even_and_odd_exact_percentiles(self):
        for samples in ([0.0], [17.25], [9.5, 1.25], [7.0, 3.0, 1.0],
                        [11.0, 1.0, 5.0, 3.0], [8.0, 2.0, 6.0, 4.0, 0.0]):
            with self.subTest(samples=samples):
                self.assert_spool_summary(samples)

    def test_seeded_random_exact_percentiles_across_flush_boundaries(self):
        generator = random.Random(38384096)
        for count in (19, 100, 513, 4095, 4096, 4097, 8193):
            with self.subTest(count=count):
                self.assert_spool_summary([generator.random()*1000 for index in range(count)])

    def test_random_finite_binary64_values_preserve_exact_radix_order(self):
        generator = random.Random(383864)
        samples = [struct.unpack('<d', struct.pack('<Q',
            generator.randrange(0x7ff0000000000000)))[0] for index in range(5003)]
        self.assert_spool_summary(samples)

    def test_monotonic_and_reverse_samples_are_not_capped(self):
        samples = [float(index) for index in range(12291)]
        for direction in ('ascending', 'descending'):
            with self.subTest(direction=direction):
                self.assert_spool_summary(samples)
            samples.reverse()

    def test_duplicates_and_late_tail_observations_are_all_counted(self):
        cases = ([3.125]*8193,
            [0.0]*4096 + [1.0]*3900 + [2.0]*190 + [1000000.0]*107,
            [1000000.0]*107 + [2.0]*190 + [1.0]*3900 + [0.0]*4096)
        for samples in cases:
            with self.subTest(count=len(samples), first=samples[0]):
                self.assert_spool_summary(samples)

    def test_extreme_finite_values_and_adjacent_doubles(self):
        smallest = float.fromhex('0x0.0000000000001p-1022')
        cases = ([0.0, smallest], [smallest, smallest*2, sys.float_info.min],
            [sys.float_info.max], [sys.float_info.max, sys.float_info.max],
            [sys.float_info.max, sys.float_info.min, 0.0, smallest,
             math.nextafter(1.0, 0.0), 1.0, math.nextafter(1.0, math.inf),
             math.nextafter(sys.float_info.max, 0.0), 1e-200, 1e200])
        for samples in cases:
            with self.subTest(samples=samples):
                self.assert_spool_summary(samples)

    def test_negative_zero_is_normalized_in_buffer_summary_and_storage(self):
        with network.LatencySpool() as spool:
            for value in (-0.0, 0.0, -0.0):
                spool.append(value)
            self.assertTrue(all(math.copysign(1.0, value) == 1.0 for value in spool.buffer))
            summary = spool.summary()
            self.assertEqual(summary, dict.fromkeys(('median_ms', 'p95_ms', 'p99_ms', 'max_ms'), 0.0))
            self.assertTrue(all(math.copysign(1.0, value) == 1.0 for value in summary.values()))
            self.assertEqual(math.copysign(1.0, spool.maximum), 1.0)
            spool.stream.seek(0)
            self.assertEqual(spool.stream.read(24), bytes(24))

    def test_invalid_values_do_not_change_observations(self):
        with network.LatencySpool() as spool:
            for value in (1.0, 2.0, 3.0):
                spool.append(value)
            for invalid in (-1.0, -sys.float_info.max,
                            -float.fromhex('0x0.0000000000001p-1022'),
                            math.nan, math.inf, -math.inf):
                with self.subTest(value=invalid):
                    before = (spool.count, spool.maximum, spool.buffer.tobytes(), spool.stream.tell())
                    with self.assertRaises(ValueError):
                        spool.append(invalid)
                    self.assertEqual((spool.count, spool.maximum,
                        spool.buffer.tobytes(), spool.stream.tell()), before)
            self.assertEqual(spool.summary(),
                {'median_ms': 2.0, 'p95_ms': 3.0, 'p99_ms': 3.0, 'max_ms': 3.0})

    def test_empty_summary_raises_without_closing_live_spool(self):
        with network.LatencySpool() as spool:
            with self.assertRaises(ValueError):
                spool.summary()
            self.assertEqual(spool.count, 0)
            self.assertFalse(spool.buffer)
            self.assertFalse(spool.stream.closed)
            spool.append(4.0)
            self.assertEqual(spool.summary(),
                {'median_ms': 4.0, 'p95_ms': 4.0, 'p99_ms': 4.0, 'max_ms': 4.0})

    def test_real_temporary_spool_has_bounded_reads_writes_and_buffer(self):
        samples = [float((index*7919) % 5003) for index in range(50003)]
        ordered = sorted(samples)
        with tempfile.TemporaryFile() as backing:
            spy = BoundedSpoolStream(backing)
            with patch.object(network.tempfile, 'TemporaryFile', return_value=spy) as factory:
                with network.LatencySpool() as spool:
                    self.assertIs(spool.stream, spy)
                    for value in samples:
                        spool.append(value)
                        self.assert_buffer_bound(spool)
                    summary = spool.summary()
                    self.assertEqual(summary, {'median_ms': statistics.median(samples),
                        'p95_ms': ordered[int(len(samples)*.95)],
                        'p99_ms': ordered[int(len(samples)*.99)], 'max_ms': max(samples)})
                    self.assertEqual(spool.count, len(samples))
                    self.assert_buffer_bound(spool)
                    self.assertEqual(spy.written_bytes, len(samples)*8)
                    self.assertEqual(spy.seek(0, 2), len(samples)*8)
                    self.assertTrue(spy.read_sizes)
                    self.assertTrue(spy.write_sizes)
                    self.assertLessEqual(max(spy.read_sizes), 32768)
                    self.assertLessEqual(max(spy.write_sizes), 32768)
                factory.assert_called_once()
                self.assertTrue(spy.closed)
                self.assertTrue(backing.closed)

    def test_repeated_summary_and_append_after_summary_keep_all_observations(self):
        with network.LatencySpool() as spool:
            samples = [float(index) for index in range(4097)]
            for value in samples:
                spool.append(value)
            first = spool.summary()
            self.assertEqual(spool.summary(), first)
            more = [0.25]*4097
            for value in more:
                spool.append(value)
                self.assert_buffer_bound(spool)
            samples.extend(more)
            ordered = sorted(samples)
            self.assertEqual(spool.summary(), {'median_ms': statistics.median(samples),
                'p95_ms': ordered[int(len(samples)*.95)],
                'p99_ms': ordered[int(len(samples)*.99)], 'max_ms': max(samples)})
            self.assertEqual(spool.count, len(samples))

    def test_context_closes_on_normal_exit_and_caller_exception(self):
        with network.LatencySpool() as spool:
            spool.append(1.0)
        self.assertTrue(spool.stream.closed)
        with self.assertRaisesRegex(RuntimeError, 'caller failed'):
            with network.LatencySpool() as spool:
                spool.append(2.0)
                raise RuntimeError('caller failed')
        self.assertTrue(spool.stream.closed)

    def test_context_closes_on_summary_io_failure(self):
        for operation in ('read', 'write'):
            with self.subTest(operation=operation), tempfile.TemporaryFile() as backing:
                spy = BoundedSpoolStream(backing, failure=operation)
                with patch.object(network.tempfile, 'TemporaryFile', return_value=spy):
                    with self.assertRaisesRegex(OSError, f'injected {operation} failure'):
                        with network.LatencySpool() as spool:
                            spool.append(1.0)
                            spool.summary()
                    self.assertTrue(spy.closed)
                    self.assertTrue(backing.closed)

    def test_close_is_idempotent_and_closed_append_cannot_change_count(self):
        spool = network.LatencySpool()
        self.addCleanup(spool.close)
        spool.append(1.0)
        spool.close()
        spool.close()
        self.assertTrue(spool.stream.closed)
        with self.assertRaises(ValueError):
            spool.append(2.0)
        self.assertEqual(spool.count, 1)


class CompilerGuardProducer(unittest.TestCase):
    def test_compiler_command_requests_original_limits_and_keeps_measurement(self):
        observed = {'exit_code': 0, 'stdout': 'checked\n', 'stderr': '', 'elapsed_seconds': .1,
            'timed_out': False, 'memory_limit_exceeded': False, 'stdout_truncated': False, 'stderr_truncated': False}
        with tempfile.TemporaryDirectory() as directory:
            compiler = Path(directory) / 'candidate.exe'
            compiler.write_bytes(b'guarded compiler identity')
            with patch.object(documents, 'run_measured', return_value=observed) as measured:
                result, elapsed = documents.compiler_command([compiler, 'check'], timeout=17)
            self.assertEqual(observed['compiler_sha256'], hashlib.sha256(compiler.read_bytes()).hexdigest())
        self.assertEqual(measured.call_args.kwargs['max_private_bytes'], 256*1024*1024)
        self.assertEqual(measured.call_args.kwargs['max_working_set_bytes'], 64*1024*1024)
        self.assertEqual(measured.call_args.kwargs['timeout_seconds'], 17)
        self.assertEqual(result.stdout, b'checked\n')
        self.assertIs(result.measurement, observed)
        self.assertEqual(elapsed, 100)

    def test_failed_resource_observation_never_becomes_a_build_result(self):
        for failure in ('timed_out', 'memory_limit_exceeded', 'stdout_truncated', 'stderr_truncated'):
            observed = {'exit_code': 0, 'stdout': '', 'stderr': '', 'elapsed_seconds': .1,
                'timed_out': False, 'memory_limit_exceeded': False, 'stdout_truncated': False, 'stderr_truncated': False}
            observed[failure] = True
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as directory:
                compiler = Path(directory) / 'candidate.exe'
                compiler.write_bytes(b'guarded compiler identity')
                with patch.object(documents, 'run_measured', return_value=observed):
                    with self.assertRaises(AssertionError):
                        documents.compiler_command([compiler, 'build'])

    def test_compiler_identity_change_rejected(self):
        observed = {'exit_code': 0, 'stdout': '', 'stderr': '', 'elapsed_seconds': .1,
            'timed_out': False, 'memory_limit_exceeded': False, 'stdout_truncated': False, 'stderr_truncated': False}
        with tempfile.TemporaryDirectory() as directory:
            compiler = Path(directory) / 'candidate.exe'
            compiler.write_bytes(b'before')

            def replace_compiler(*arguments, **options):
                compiler.write_bytes(b'after')
                return observed

            with patch.object(documents, 'run_measured', side_effect=replace_compiler):
                with self.assertRaisesRegex(AssertionError, 'Compiler changed during guarded command'):
                    documents.compiler_command([compiler, 'check'])


if __name__ == '__main__':
    unittest.main()
