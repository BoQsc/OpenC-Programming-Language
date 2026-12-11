"""Exercise OpenC networking against independent HTTP, TLS and socket oracles."""
import argparse
import asyncio
from array import array
import contextlib
import ctypes
import datetime
import hashlib
import http.client
import http.server
import json
import math
import os
from pathlib import Path
import platform
import queue
import socket
import ssl
import subprocess
import struct
import sys
import tempfile
import threading
import time
import urllib.request

from windows_process_measure import _open_process, _process_memory, _job_api, _create_job
from verify_sh38_documents import compiler_command

ROOT = Path(__file__).resolve().parents[2]
PAYLOAD = "network 世界🙂\n".encode() + bytes(range(256))
COVERAGE = ['https-validation', 'redirect-policy', 'download-publication', 'timeouts-cancellation',
            'http1-server', 'async-ownership', 'backpressure', 'shutdown', 'active-2000-connections']
CLIENT = '''import system.http;
import system.memory;
import system.text;
import system.process;
import system.io;
external(c, "CreateEventW") unsafe usize create_event(ptr byte security, i32 manual, i32 initial, ptr const byte name);
external(c, "CloseHandle") unsafe i32 close_event(usize handle);
void release_event(usize handle) { unsafe { if handle != 0 { close_event(handle); } } }
i32 main() {
    if process.argument_count() != 7 { return 2; }
    http.Options options = http.defaults();
    u64 limit; status limit_read = text.parse_u64(process.argument(3), out limit); if !limit_read.ok { return 2; }
    u64 timeout; status timeout_read = text.parse_u64(process.argument(4), out timeout); if !timeout_read.ok { return 2; }
    options.byte_limit = cast(usize, limit); options.timeout_ms = cast(u32, timeout); options.allow_http = process.argument(5) == "http";
    usize event = 0;
    if text.byte_length(process.argument(6)) != 0 {
        memory.Bytes name; status encoded = text.encode_utf16(process.argument(6), true, out name); if !encoded.ok { return 2; } scope memory.bytes_destroy(name);
        unsafe { event = create_event(null, 1, 0, name.data); } if event == 0 { return 3; }
    }
    scope release_event(event); options.cancel_event = event;
    if process.argument(0) == "download" || process.argument(0) == "replace" {
        usize count; status downloaded = http.download(process.argument(1), process.argument(2), process.argument(0) == "replace", options, out count);
        io.print("status="); io.print(downloaded.code);
        if downloaded.ok { io.print(" bytes="); io.print(count); } io.println(""); return 0;
    }
    u32 code; memory.Bytes body; status received = http.get(process.argument(1), options, out code, out body);
    io.print("status="); io.print(received.code);
    if !received.ok { io.println(""); return 0; } scope memory.bytes_destroy(body);
    io.print(" code="); io.print(code); io.print(" bytes="); io.print(body.length); io.println("");
    status written = io.write_chunk(body, body.length, false); if !written.ok { return 3; } return 0;
}
'''


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        while chunk := stream.read(1024*1024):
            digest.update(chunk)
    return digest.hexdigest()


def patterned_file(path):
    digest = hashlib.sha256()
    block = bytes(range(256)) * 256
    for repeat in range(16):
        digest.update(block)
    return path.stat().st_size == 1048576 and sha(path) == digest.hexdigest()


class Oracle(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    waiting = threading.Event()

    def log_message(self, *_arguments):
        pass

    def do_GET(self):
        try:
            if self.path == '/wait':
                self.waiting.set()
                time.sleep(2)
            if self.path == '/redirect':
                self.send_response(302)
                self.send_header('Location', '/payload')
                body = b'redirect-not-followed'
            elif self.path == '/missing':
                self.send_response(404)
                body = b'missing'
            elif self.path == '/empty':
                self.send_response(200)
                body = b''
            elif self.path == '/large':
                self.send_response(200)
                body = None
            else:
                self.send_response(200)
                body = PAYLOAD
            self.send_header('Content-Length', str(1048576 if body is None else len(body)))
            self.send_header('Connection', 'close')
            self.end_headers()
            if body is None:
                block = bytes(range(256)) * 256
                for repeat in range(16):
                    self.wfile.write(block)
            else:
                self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
            pass


@contextlib.contextmanager
def oracle(tls=False):
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Oracle)
    server.daemon_threads = True
    if tls:
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        fixtures = ROOT / 'standard_library/system.http/tests'
        context.load_cert_chain(fixtures / 'certificate.pem', fixtures / 'key.pem')
        server.socket = context.wrap_socket(server.socket, server_side=True)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        yield ('https' if tls else 'http') + '://127.0.0.1:' + str(server.server_port)
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=3)


def command(arguments, *, cwd=ROOT, timeout=120, environment=None):
    return subprocess.run([str(value) for value in arguments], capture_output=True, cwd=cwd,
                          timeout=timeout, env=environment, creationflags=subprocess.CREATE_NO_WINDOW)


def manifest(directory, source):
    modules = {'app.main': [source.resolve().as_posix()]}
    for name in ('io', 'memory', 'process', 'text', 'file', 'path', 'http', 'net'):
        modules['system.' + name] = ['@openc/' + path.relative_to(ROOT).as_posix() for path in sorted(
            (ROOT / 'standard_library' / ('system.' + name) / 'source').glob('*.p'))]
    path = directory / 'openc.project.json'
    path.write_text(json.dumps({'name': directory.name, 'edition': 'OpenC 1.0', 'profile': 'standard',
                                'target': 'windows-x86_64', 'modules': modules}, indent=2) + '\n', encoding='utf-8')
    return path


def build(compiler, directory, source, mode):
    directory.mkdir(parents=True)
    entry = directory / 'main.p'
    entry.write_text(source, encoding='utf-8')
    project = manifest(directory, entry)
    checked, _elapsed = compiler_command([compiler, 'check', '--project=' + str(project)], timeout=120)
    with (directory / 'check-compiler.json').open('w', encoding='utf-8') as resource:
        json.dump(checked.measurement, resource, indent=2)
    assert checked.returncode == 0, checked.stderr.decode('utf-8', 'replace')
    if mode == 'script':
        entry.write_text(source + '\nprocess.exit(main());\n', encoding='utf-8')
        return [compiler, 'script', entry, '--'], directory
    executable = directory / 'program.exe'
    built, _elapsed = compiler_command([compiler, 'build', '--project=' + str(project), '--output=' + str(executable), '--no-cache'], timeout=120)
    with (directory / 'build-compiler.json').open('w', encoding='utf-8') as resource:
        json.dump(built.measurement, resource, indent=2)
    assert built.returncode == 0, built.stderr.decode('utf-8', 'replace')
    return [executable], directory


@contextlib.contextmanager
def service(arguments, directory, capacity, timeout):
    child = subprocess.Popen([str(value) for value in [*arguments, '0', str(capacity), str(timeout)]],
                             cwd=directory, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             creationflags=subprocess.CREATE_NO_WINDOW)
    kernel = _job_api()
    job = _create_job(kernel, 256 * 1024 * 1024)
    if not kernel.AssignProcessToJobObject(job, int(child._handle)):
        child.kill()
        kernel.CloseHandle(job)
        raise ctypes.WinError(ctypes.get_last_error())
    lines = queue.Queue()
    threading.Thread(target=lambda: lines.put(child.stdout.readline()), daemon=True).start()
    try:
        first = lines.get(timeout=60)
        assert first.startswith(b'PORT='), (first, child.poll())
        port = int(first[5:])
        yield child, port
        connection = http.client.HTTPConnection('127.0.0.1', port, timeout=10)
        connection.request('GET', '/stop')
        response = connection.getresponse()
        assert response.status == 200 and response.read() == b'OpenC SH-38\n'
        connection.close()
        child.wait(timeout=10)
        assert child.returncode == 0, child.stderr.read().decode('utf-8', 'replace')
    finally:
        if child.poll() is None:
            child.kill()
            child.wait(timeout=10)
        child.stdout.close()
        child.stderr.close()
        kernel.CloseHandle(job)


def functional(compiler, output, report, trusted_https_url):
    with oracle() as base, oracle(True) as untrusted:
        for mode in ('native', 'script'):
            client, directory = build(compiler, output / ('client-' + mode), CLIENT, mode)

            def case(name, url, expected, *, operation='get', destination='', limit=4096, timeout=5000,
                     allow_http=True, event_name=''):
                row = {'name': name, 'mode': mode, 'status': 'FAIL'}
                report['functional'].append(row)
                begin = time.perf_counter()
                result = command([*client, operation, url, destination, str(limit), str(timeout),
                                  'http' if allow_http else 'https', event_name], cwd=directory, timeout=20)
                row.update(exit=result.returncode, elapsed_ms=(time.perf_counter() - begin) * 1000,
                           stdout_sha256=hashlib.sha256(result.stdout).hexdigest(), stderr=result.stderr.decode('utf-8', 'replace'))
                assert result.returncode == 0 and result.stdout == expected and not result.stderr, (row, result.stdout)
                row['status'] = 'PASS'

            wanted = ('status=0 code=200 bytes=' + str(len(PAYLOAD)) + '\n').encode() + PAYLOAD
            case('get-raw-bytes', base + '/payload', wanted)
            case('exact-limit', base + '/payload', wanted, limit=len(PAYLOAD))
            case('body-limit', base + '/payload', b'status=5\n', limit=len(PAYLOAD) - 1)
            case('http-opt-in', base + '/payload', b'status=2\n', allow_http=False)
            case('reject-credentials', base.replace('://', '://user:password@') + '/payload', b'status=2\n')
            case('reject-fragment', base + '/payload#fragment', b'status=2\n')
            case('reject-file-url', 'file:///C:/Windows/win.ini', b'status=2\n')
            case('reject-zero-limit', base + '/payload', b'status=2\n', limit=0)
            case('redirect-not-followed', base + '/redirect', b'status=0 code=302 bytes=21\nredirect-not-followed')
            case('http-status-not-transport-error', base + '/missing', b'status=0 code=404 bytes=7\nmissing')
            case('empty-response', base + '/empty', b'status=0 code=200 bytes=0\n')
            case('untrusted-certificate', untrusted + '/payload', b'status=7\n', allow_http=False)
            case('deadline', base + '/wait', b'status=4\n', timeout=200)
            destination = directory / 'download 世界🙂.bin'
            case('download-atomic', base + '/payload', ('status=0 bytes=' + str(len(PAYLOAD)) + '\n').encode(),
                 operation='download', destination=destination)
            assert destination.read_bytes() == PAYLOAD
            case('download-preserves-existing', base + '/payload', b'status=3\n', operation='download', destination=destination)
            case('download-limit-preserves-existing', base + '/payload', b'status=5\n', operation='download', destination=destination, limit=1)
            case('download-redirect-preserves-existing', base + '/redirect', b'status=8\n', operation='download', destination=destination)
            case('download-cert-preserves-existing', untrusted + '/payload', b'status=7\n', operation='download', destination=destination, allow_http=False)
            assert destination.read_bytes() == PAYLOAD and not list(directory.glob('*.openc-*'))
            case('download-replace-explicit', base + '/empty', b'status=0 bytes=0\n', operation='replace', destination=destination)
            assert destination.read_bytes() == b''
            large_destination = directory / 'streamed.bin'
            case('download-streaming-chunks', base + '/large', b'status=0 bytes=1048576\n', operation='download', destination=large_destination, limit=1048576)
            assert patterned_file(large_destination)
            assert not list(directory.glob('*.openc-*'))
            kernel = ctypes.WinDLL('kernel32', use_last_error=True)
            kernel.CreateEventW.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_wchar_p]
            kernel.CreateEventW.restype = ctypes.c_void_p
            kernel.SetEvent.argtypes = [ctypes.c_void_p]
            kernel.CloseHandle.argtypes = [ctypes.c_void_p]
            event_name = 'Local\\OpenC-SH38-' + str(os.getpid()) + '-' + mode
            cancel = kernel.CreateEventW(None, 1, 1, event_name)
            assert cancel
            try:
                case('cancel-before-request', base + '/payload', b'status=6\n', event_name=event_name)
            finally:
                kernel.CloseHandle(cancel)
            cancel = kernel.CreateEventW(None, 1, 0, event_name)
            try:
                Oracle.waiting.clear()
                def cancel_after_receive():
                    if Oracle.waiting.wait(timeout=15):
                        time.sleep(.1)
                        kernel.SetEvent(cancel)
                timer = threading.Thread(target=cancel_after_receive, daemon=True)
                timer.start()
                case('cancel-during-receive', base + '/wait', b'status=6\n', event_name=event_name)
                timer.join()
            finally:
                kernel.CloseHandle(cancel)
            trust_check = "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $url=$env:OPENC_SH38_HTTPS_ORACLE_URL; if(([Uri]$url).Scheme -ne 'https'){throw 'HTTPS required'}; $response=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 15; Write-Output ([int]$response.StatusCode)"
            trusted = command(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', trust_check],
                              environment=dict(os.environ, OPENC_SH38_HTTPS_ORACLE_URL=trusted_https_url), timeout=25)
            assert trusted.returncode == 0 and 200 <= int(trusted.stdout.strip()) < 300, trusted.stderr.decode('utf-8', 'replace')
            row = {'name': 'trusted-https', 'mode': mode, 'status': 'FAIL'}
            report['functional'].append(row)
            result = command([*client, 'get', trusted_https_url, '', '1048576', '15000', 'https', ''], cwd=directory, timeout=25)
            first = result.stdout.split(b'\n', 1)[0]
            assert result.returncode == 0 and first.startswith(b'status=0 code=2') and not result.stderr, (first, result.stderr)
            row['status'] = 'PASS'
            server_source = (ROOT / 'programs/SH38_HTTP_SERVICE/main.p').read_text(encoding='utf-8')
            arguments, server_directory = build(compiler, output / ('server-' + mode), server_source, mode)
            with service(arguments, server_directory, 8, 1000) as (_child, port):
                connection = http.client.HTTPConnection('127.0.0.1', port, timeout=20)
                for method, path, status_code in [('GET', '/health', 200), ('HEAD', '/health', 200), ('GET', '/missing', 404), ('GET', '/health', 200)]:
                    connection.request(method, path)
                    response = connection.getresponse()
                    assert response.status == status_code and response.read() == (b'' if method == 'HEAD' else b'OpenC SH-38\n')
                connection.close()
                report['functional'].append({'name': 'server-keepalive-head-status', 'mode': mode, 'status': 'PASS'})
                with socket.create_connection(('127.0.0.1', port), timeout=20) as fragmented:
                    fragmented.sendall(b'GET /health HTTP/1.1\r\nHo')
                    time.sleep(.02)
                    fragmented.sendall(b'st: localhost\r\nConnection: close\r\n\r\n')
                    assert b'OpenC SH-38\n' in drain(fragmented)
                report['functional'].append({'name': 'server-fragmented-request', 'mode': mode, 'status': 'PASS'})
                malformed = [b'GET / HTTP/1.1\r\n\r\n', b'GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n',
                             b'GET / HTTP/1.1\r\nHost: a\r\nContent-Length: 1\r\n\r\nx',
                             b'GET / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: chunked\r\n\r\n',
                             b'GET / HTTP/1.1\r\nHost: a\r\nContent-Length: 0\r\nContent-Length: 0\r\n\r\n',
                             b'GET / HTTP/1.1\r\nHost: a\r\n\r\nGET / HTTP/1.1\r\nHost: a\r\n\r\n',
                             b'GET / HTTP/1.1\r\nHost: a\r\nX: ' + b'x' * 8192]
                for index, request in enumerate(malformed):
                    with socket.create_connection(('127.0.0.1', port), timeout=20) as invalid:
                        invalid.sendall(request)
                        assert drain(invalid) == b''
                    report['functional'].append({'name': 'server-reject-' + str(index), 'mode': mode, 'status': 'PASS'})
                with socket.create_connection(('127.0.0.1', port), timeout=20) as slow:
                    slow.sendall(b'GET /health HTTP/1.1\r\nHost:')
                    begin = time.monotonic()
                    assert drain(slow) == b'' and time.monotonic() - begin < 4
                report['functional'].append({'name': 'server-slow-header-deadline', 'mode': mode, 'status': 'PASS'})
                with socket.create_connection(('127.0.0.1', port), timeout=20) as cancelled:
                    cancelled.sendall(b'GET /cancel HTTP/1.1\r\nHost: localhost\r\n\r\n')
                    assert drain(cancelled) == b''
                report['functional'].append({'name': 'server-explicit-cancel', 'mode': mode, 'status': 'PASS'})
                with socket.create_connection(('127.0.0.1', port), timeout=20) as slow:
                    slow.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1024)
                    for _index in range(5):
                        try:
                            slow.sendall(b'GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n')
                        except (ConnectionResetError, ConnectionAbortedError, BrokenPipeError):
                            break
                        time.sleep(.1)
                    time.sleep(2)
                    drain(slow, retain=False)
                alive = http.client.HTTPConnection('127.0.0.1', port, timeout=10)
                alive.request('GET', '/health')
                response = alive.getresponse()
                assert response.status == 200 and response.read() == b'OpenC SH-38\n'
                alive.close()
                report['functional'].append({'name': 'server-slow-reader-backpressure', 'mode': mode, 'status': 'PASS'})
            report['functional'].append({'name': 'server-shutdown-drains-pending', 'mode': mode, 'status': 'PASS'})


def drain(stream, *, retain=True):
    chunks = []
    while True:
        try:
            data = stream.recv(65536)
        except (ConnectionResetError, ConnectionAbortedError):
            break
        if not data:
            break
        if retain:
            chunks.append(data)
    return b''.join(chunks)


async def traffic(port, connections, duration):
    loop = asyncio.get_running_loop()
    semaphore = asyncio.Semaphore(128)
    streams = []

    async def connect():
        async with semaphore:
            connection = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            connection.setblocking(False)
            try:
                async with asyncio.timeout(30):
                    await loop.sock_connect(connection, ('127.0.0.1', port))
                streams.append(connection)
            except BaseException:
                connection.close()
                raise

    await asyncio.gather(*(connect() for _index in range(connections)))
    samples = LatencySpool()
    counts = [0] * connections
    started = time.monotonic()
    deadline = started + duration

    async def requests(index, connection):
        pending = bytearray()
        while time.monotonic() < deadline:
            begin = time.perf_counter()
            await loop.sock_sendall(connection, b'GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n')
            async with asyncio.timeout(10):
                await health_response(loop, connection, pending)
            samples.append((time.perf_counter() - begin) * 1000)
            counts[index] += 1
            await asyncio.sleep(.02)

    async def adversary():
        async def open_stream():
            return await asyncio.open_connection('127.0.0.1', port)
        reader, writer = await open_stream()
        writer.write(b'GET / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: chunked\r\n\r\n')
        await writer.drain()
        assert await asyncio.wait_for(reader.read(), 5) == b''
        writer.close()
        await writer.wait_closed()
        for _index in range(32):
            _reader, writer = await open_stream()
            writer.write(b'GET /health HTTP/1.1\r\nHost:')
            await writer.drain()
            writer.close()
            await writer.wait_closed()
        reader, writer = await open_stream()
        writer.write(b'GET /cancel HTTP/1.1\r\nHost: localhost\r\n\r\n')
        await writer.drain()
        assert await asyncio.wait_for(reader.read(), 5) == b''
        writer.close()
        await writer.wait_closed()
        slow = []
        for _index in range(4):
            reader, writer = await open_stream()
            writer.get_extra_info('socket').setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1024)
            writer.write(b'GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n')
            await writer.drain()
            slow.append((reader, writer))
        await asyncio.sleep(.2)
        for _reader, writer in slow:
            writer.write(b'GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n')
            await writer.drain()
        await asyncio.sleep(max(0, deadline - time.monotonic()))
        for _reader, writer in slow:
            writer.close()
        await asyncio.gather(*(writer.wait_closed() for _reader, writer in slow), return_exceptions=True)
        return {'active-traffic': 'PASS', 'slow-readers': 'PASS', 'disconnects': 'PASS',
                'malformed-input': 'PASS', 'cancellation': 'PASS'}

    workers = [asyncio.create_task(requests(index, connection)) for index, connection in enumerate(streams)]
    workers.append(asyncio.create_task(adversary()))
    try:
        observations = await asyncio.gather(*workers)
        percentiles = samples.summary()
    finally:
        for worker in workers:
            if not worker.done():
                worker.cancel()
        for connection in streams:
            connection.close()
        await asyncio.gather(*workers, return_exceptions=True)
        samples.close()
    return {'connections': len(streams), 'simultaneous_connections': len(streams), 'duration_seconds': time.monotonic() - started,
            'requests': sum(counts), 'minimum_requests_per_connection': min(counts),
            'completed_requests': sum(counts), 'p99_latency_ms': percentiles['p99_ms'],
            'requests_per_second': sum(counts) / (time.monotonic() - started),
            **percentiles, 'scenarios': observations[-1]}


async def health_response(loop, connection, pending):
    while True:
        boundary = pending.find(b'\r\n\r\n')
        if boundary >= 0:
            assert boundary <= 65536, 'HTTP response header exceeds stream limit'
            break
        assert len(pending) <= 65536, 'HTTP response header exceeds stream limit'
        chunk = await loop.sock_recv(connection, 4096)
        assert chunk, 'Connection closed before complete response header'
        pending.extend(chunk)
    header = bytes(memoryview(pending)[:boundary + 4])
    assert header.startswith(b'HTTP/1.1 200 '), header
    fields = dict(line.split(b': ', 1) for line in header.split(b'\r\n')[1:-2])
    count = int(fields[b'Content-Length'])
    assert count == len(b'OpenC SH-38\n'), fields
    end = boundary + 4 + count
    while len(pending) < end:
        chunk = await loop.sock_recv(connection, 4096)
        assert chunk, 'Connection closed before complete response body'
        pending.extend(chunk)
    assert pending[boundary + 4:end] == b'OpenC SH-38\n'
    del pending[:end]


class LatencySpool:
    BLOCK_ITEMS = 4096

    def __init__(self):
        self.stream = tempfile.TemporaryFile()
        self.buffer = array('d')
        self.count = 0
        self.maximum = 0.0

    def __enter__(self):
        return self

    def __exit__(self, *exception):
        self.close()

    def close(self):
        self.stream.close()

    def append(self, value):
        if self.stream.closed:
            raise ValueError('Latency spool is closed')
        if not math.isfinite(value) or value < 0:
            raise ValueError('Latency must be finite and nonnegative')
        self.buffer.append(0.0 if value == 0 else value)
        self.count += 1
        self.maximum = max(self.maximum, value)
        if len(self.buffer) == self.BLOCK_ITEMS:
            self.flush()

    def flush(self):
        if self.buffer:
            if self.buffer.itemsize != 8 or sys.byteorder != 'little':
                raise ValueError('Latency spool requires little-endian binary64 storage')
            self.stream.write(memoryview(self.buffer).cast('B'))
            del self.buffer[:]

    def summary(self):
        if not self.count:
            raise ValueError('Latency observations are empty')
        self.flush()
        self.stream.seek(0, 2)
        if self.stream.tell() != self.count * 8:
            raise ValueError('Latency spool observation count changed')
        median_rank = self.count // 2
        ranks = {median_rank, int(self.count * .95), int(self.count * .99)}
        if self.count % 2 == 0:
            ranks.add(median_rank - 1)
        selected = {rank: (0, rank) for rank in ranks}
        for shift in range(56, -1, -8):
            histograms = {prefix: [0] * 256 for prefix, _rank in selected.values()}
            self.stream.seek(0)
            while block := self.stream.read(self.BLOCK_ITEMS * 8):
                for bits, in struct.iter_unpack('<Q', block):
                    histogram = histograms.get(bits >> (shift + 8))
                    if histogram is not None:
                        histogram[(bits >> shift) & 255] += 1
            for identity, (prefix, rank) in selected.items():
                for ordinal, frequency in enumerate(histograms[prefix]):
                    if rank < frequency:
                        selected[identity] = ((prefix << 8) | ordinal, rank)
                        break
                    rank -= frequency
                else:
                    raise ValueError('Latency spool quantile is missing')
        values = {rank: struct.unpack('<d', struct.pack('<Q', prefix))[0]
            for rank, (prefix, _remaining) in selected.items()}
        median = values[median_rank]
        if self.count % 2 == 0:
            median = (median + values[median_rank - 1]) / 2
        return {'median_ms': median, 'p95_ms': values[int(self.count * .95)],
            'p99_ms': values[int(self.count * .99)], 'max_ms': self.maximum}


def select_latency(values, index):
    first = 0
    last = len(values) - 1
    while first < last:
        pivot = values[(first + last) // 2]
        lower = first
        upper = last
        while lower <= upper:
            while values[lower] < pivot:
                lower += 1
            while values[upper] > pivot:
                upper -= 1
            if lower <= upper:
                values[lower], values[upper] = values[upper], values[lower]
                lower += 1
                upper -= 1
        if index <= upper:
            last = upper
        elif index >= lower:
            first = lower
        else:
            return values[index]
    return values[index]


def latency_summary(values):
    assert values
    count = len(values)
    maximum = max(values)
    median = select_latency(values, count // 2)
    if count % 2 == 0:
        median = (median + select_latency(values, count // 2 - 1)) / 2
    return {'median_ms': median, 'p95_ms': select_latency(values, int(count * .95)),
            'p99_ms': select_latency(values, int(count * .99)), 'max_ms': maximum}


def load(compiler, output, report, connections, duration, profile_path):
    assert 2000 <= connections <= 2040 and duration >= 30
    profile = json.loads(profile_path.read_text(encoding='utf-8'))
    driver = Path(__file__).resolve()
    assert profile['schema'] in ('openc.sh38.network_host_profile.v1', 'openc.sh38.network_load_resolved.v1')
    assert profile['status'] == 'FROZEN' and profile['independent_of_openc'] is True
    assert profile['driver_sha256'] == sha(driver)
    assert (ROOT / profile['driver_source']).resolve() == driver
    assert profile['hardware'] == hardware(), 'Load machine differs from frozen profile'
    source = (ROOT / 'programs/SH38_HTTP_SERVICE/main.p').read_text(encoding='utf-8')
    arguments, directory = build(compiler, output / 'server-load', source, 'native')
    row = {'status': 'FAIL', 'target_connections': connections, 'target_seconds': duration,
           'memory_limit_bytes': 256 * 1024 * 1024, 'p95_limit_ms': 1000, 'p99_limit_ms': 1000,
           'hardware': profile['hardware'],
           'template': profile.get('template', {'path': str((ROOT / profile.get('base_profile', {}).get('path', '')).resolve()),
                                               'sha256': profile.get('base_profile', {}).get('sha256')}),
           'profile_frozen_monotonic_ns': profile.get('frozen_monotonic_ns'),
           'profile_frozen_at_utc': profile.get('frozen_at_utc', profile.get('frozen_utc')),
           'source_fingerprint': profile.get('source_fingerprint'),
           'compiler_execution_started_monotonic_ns': report['compiler_execution_started_monotonic_ns'],
           'profile': {'path': str(profile_path.resolve()), 'sha256': sha(profile_path)},
           'driver': {'path': str(driver), 'sha256': sha(driver)}}
    report['load'] = row
    with service(arguments, directory, 2048, 300000) as (child, port):
        handle = _open_process(child.pid)
        kernel = _job_api()
        process_handles = ctypes.WinDLL('kernel32').GetProcessHandleCount
        process_handles.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong)]
        process_handles.restype = ctypes.c_int
        stop = threading.Event()
        memory = []
        handles = []
        sample_errors = []

        def sample():
            try:
                while not stop.is_set():
                    counters = _process_memory(handle)
                    memory.append((int(counters.PrivateUsage), int(counters.WorkingSetSize)))
                    count = ctypes.c_ulong()
                    assert process_handles(handle, ctypes.byref(count))
                    handles.append(count.value)
                    stop.wait(.02)
            except Exception as error:
                sample_errors.append(repr(error))

        worker = threading.Thread(target=sample, daemon=True)
        worker.start()
        try:
            row.update(asyncio.run(traffic(port, connections, duration)))
            time.sleep(1)
        finally:
            stop.set()
            worker.join(timeout=3)
            kernel.CloseHandle(handle)
        assert not sample_errors and memory and handles, sample_errors
        row.update(peak_private_bytes=max(value[0] for value in memory),
                   peak_server_private_bytes=max(value[0] for value in memory),
                   peak_working_set_bytes=max(value[1] for value in memory),
                   starting_handles=handles[0], ending_handles=handles[-1], peak_handles=max(handles))
        assert row['minimum_requests_per_connection'] >= 10, row
        assert row['completed_requests'] >= profile['minimum_completed_requests'], row
        assert row['simultaneous_connections'] >= profile['minimum_simultaneous_connections'], row
        assert row['duration_seconds'] >= profile['minimum_duration_seconds'], row
        assert row['p99_latency_ms'] <= profile['maximum_p99_latency_ms'], row
        assert row['peak_server_private_bytes'] <= profile['maximum_server_private_bytes'], row
        assert row['p95_ms'] <= row['p95_limit_ms'] and row['p99_ms'] <= row['p99_limit_ms'], row
        assert max(row['peak_private_bytes'], row['peak_working_set_bytes']) <= row['memory_limit_bytes'], row
        assert row['ending_handles'] <= row['starting_handles'] + 32, row
        row['scenarios']['bounded-memory'] = 'PASS'
    row['scenarios']['clean-shutdown'] = 'PASS'
    row['status'] = 'PASS'


def hardware():
    query = "[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); $cpu=Get-CimInstance Win32_Processor | Select-Object -First 1; $os=Get-CimInstance Win32_OperatingSystem; $system=Get-CimInstance Win32_ComputerSystem; @{cpu=$cpu.Name; logical_processors=$system.NumberOfLogicalProcessors; memory_bytes=$system.TotalPhysicalMemory; windows=$os.Caption; build=$os.BuildNumber}|ConvertTo-Json -Compress"
    result = command(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', query], timeout=30)
    assert result.returncode == 0, result.stderr
    value = json.loads(result.stdout)
    value['architecture'] = platform.machine().upper()
    return value


def freeze_profile(template_path, output_path):
    template = json.loads(template_path.read_text(encoding='utf-8'))
    driver = Path(__file__).resolve()
    assert template['schema'] == 'openc.sh38.network_load_profile.v1' and template['status'] == 'FROZEN'
    assert template['driver_sha256'] == sha(driver)
    assert template['minimum_simultaneous_connections'] >= 2000 and template['minimum_completed_requests'] >= 20000
    assert template['minimum_duration_seconds'] >= 30 and 0 < template['maximum_p99_latency_ms'] <= 1000
    assert 0 < template['maximum_server_private_bytes'] <= 256 * 1024 * 1024
    observed = hardware()
    required = template['hardware_requirements']
    assert observed['architecture'] == required['architecture'] and ctypes.sizeof(ctypes.c_void_p) == 8
    assert observed['logical_processors'] >= required['minimum_logical_processors']
    assert observed['memory_bytes'] >= required['minimum_memory_bytes']
    assert int(observed['build']) >= required['minimum_windows_build']
    frozen = dict(template)
    frozen.update(schema='openc.sh38.network_host_profile.v1', hardware=observed,
                  template={'path': str(template_path.resolve()), 'sha256': sha(template_path)},
                  frozen_monotonic_ns=time.monotonic_ns(), frozen_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
    output_path.write_text(json.dumps(frozen, indent=2) + '\n', encoding='utf-8')
    return frozen


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--compiler', '--executable', dest='compiler', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--load-only', action='store_true')
    parser.add_argument('--functional-only', action='store_true')
    parser.add_argument('--connections', type=int, default=2000)
    parser.add_argument('--load-seconds', type=int, default=30)
    parser.add_argument('--trusted-https-url', default='https://example.com/')
    parser.add_argument('--load-profile', '--profile-template', dest='load_profile', type=Path,
                        default=ROOT / 'proposals/0002-friendly-scripting/fixtures/network-load-profile.json')
    arguments = parser.parse_args()
    assert os.name == 'nt', 'Windows x64 is the qualified networking target'
    assert not (arguments.load_only and arguments.functional_only)
    compiler = arguments.compiler.resolve()
    output = arguments.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    digest = sha(compiler)
    report = {'status': 'FAIL', 'compiler_sha256': digest, 'compiler_bytes': compiler.stat().st_size,
              'library_source': 'embedded',
              'functional': [], 'load': None, 'platform': platform.platform(), 'gui': False,
              'partial': arguments.load_only or arguments.functional_only, 'coverage': [],
              'scope': 'load' if arguments.load_only else 'functional' if arguments.functional_only else 'complete',
              'deadline_policy': 'cooperative; synchronous phases capped at 1000ms; not hard in-flight interrupt'}
    try:
        assert compiler.stat().st_size <= 12 * 1024 * 1024
        host_profile = output / 'network-host-profile.json'
        if not arguments.functional_only:
            supplied = json.loads(arguments.load_profile.read_text(encoding='utf-8'))
            if supplied.get('schema') == 'openc.sh38.network_load_resolved.v1':
                from verify_sh38_final import network_profile_binding
                frozen, _driver, host_profile = network_profile_binding(arguments.load_profile, observed_hardware=hardware())
                assert datetime.datetime.fromisoformat(frozen['frozen_at_utc']) <= datetime.datetime.now(datetime.timezone.utc)
            else:
                frozen = freeze_profile(arguments.load_profile, host_profile)
            report['host_profile'] = {'path': str(host_profile), 'sha256': sha(host_profile)}
        report['compiler_execution_started_monotonic_ns'] = time.monotonic_ns()
        if not arguments.functional_only and 'frozen_monotonic_ns' in frozen:
            assert frozen['frozen_monotonic_ns'] < report['compiler_execution_started_monotonic_ns']
        if not arguments.load_only:
            functional(compiler, output, report, arguments.trusted_https_url)
        if not arguments.functional_only:
            load(compiler, output, report, arguments.connections, arguments.load_seconds, host_profile)
        assert sha(compiler) == digest
        report['status'] = 'PASS'
        report['coverage'] = COVERAGE if not report['partial'] else COVERAGE[:-1] if arguments.functional_only else ['active-2000-connections']
    except Exception as error:
        report['error'] = repr(error)
    report['cases'] = report['functional'] + ([{'name': 'active-2000-connections', 'mode': 'native', 'status': report['load']['status']}] if report['load'] else [])
    report['compiler_resource_observations'] = [json.loads(path.read_text(encoding='utf-8'))
        for path in sorted(output.rglob('*-compiler.json'))]
    for name in ('network.json', 'report.json'):
        with (output / name).open('w', encoding='utf-8') as stream:
            json.dump(report, stream, indent=2)
            stream.write('\n')
    print(json.dumps({'status': report['status'], 'scope': report['scope'], 'functional_cases': len(report['functional']),
                      'load': report['load'], 'error': report.get('error')}))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
