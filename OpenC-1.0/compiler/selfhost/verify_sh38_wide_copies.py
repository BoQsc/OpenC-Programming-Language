"""Verify wide aggregate values and actual emitted Win64 copy sequences."""
import argparse
import ctypes
import hashlib
import json
from pathlib import Path
import struct
import sys

from windows_process_measure import run_measured

MIB = 1024 * 1024
OPERATIONS = ('threshold-127', 'threshold-128', 'threshold-129', 'unaligned-guards',
              'argument-snapshot', 'return-out-self', 'nested-copies', 'block-word-tails')
COPY_SIZES = (127, 128, 129, 131, 136, 144, 152, 159)
DECLARATIONS = '''import system.io;
import system.process;
struct WideFrame { byte before; u8[129] values; byte after; }
struct WideNested { WideFrame first; WideFrame second; }
WideFrame wide_return(WideFrame value) { return value; }
status wide_publish(ref const WideFrame value, out WideFrame result) { result = value; return status{code = 0}; }
u32 wide_mutate(ref u8[129] value) { value[0] = 99; value[128] = 42; return 0; }
u32 wide_observe(u8[129] value, u32 ignored) {
    if value[0] != 7 || value[128] != 8 { return 1; }
    value[1] = 77; return 0;
}
'''


def source_text(script=False):
    declarations = DECLARATIONS
    operations = []
    for size in (127, 128, 129):
        zeros = ','.join(['0'] * size)
        operations.append(f'''if operation == "threshold-{size}" {{
            u8[{size}] original = {{{zeros}}}; usize index = 0;
            while index < {size} {{ original[index] = cast(u8, index % 251); index = index + 1; }}
            u8[{size}] copied = original; original[0] = 99;
            index = 0; while index < {size} {{ if copied[index] != cast(u8, index % 251) {{ return 1; }} index = index + 1; }}
            copied = copied; if copied[0] != 0 {{ return 2; }}
            io.println("threshold-{size}-ok"); return 0;
        }}''')
    zeros = ','.join(['0'] * 129)
    setup = f'''u8[129] values = {{{zeros}}}; usize index = 0;
        while index < 129 {{ values[index] = cast(u8, index % 251); index = index + 1; }}
        WideFrame original = WideFrame{{before = 65, values = values, after = 90}};'''
    operations.extend([
        '''if operation == "unaligned-guards" {''' + setup + '''
            if size_of(WideFrame) != 131 { return 1; }
            WideFrame copied = original; original.values[0] = 99;
            if copied.before != 65 || copied.after != 90 { return 2; }
            index = 0; while index < 129 { if copied.values[index] != cast(u8, index % 251) { return 3; } index = index + 1; }
            io.println("unaligned-guards-ok"); return 0;
        }''',
        f'''if operation == "argument-snapshot" {{
            u8[129] values = {{{zeros}}}; values[0] = 7; values[128] = 8;
            u32 observed = wide_observe(values, wide_mutate(values));
            if observed != 0 || values[0] != 99 || values[1] != 0 || values[128] != 42 {{ return 1; }}
            io.println("argument-snapshot-ok"); return 0;
        }}''',
        '''if operation == "return-out-self" {''' + setup + '''
            WideFrame returned = wide_return(original); returned.values[0] = 99;
            if original.values[0] != 0 || returned.before != 65 || returned.after != 90 { return 1; }
            WideFrame output; status published = wide_publish(original, out output); if !published.ok { return 4; }
            original.values[0] = 31; if output.values[0] != 0 || output.before != 65 || output.after != 90 { return 2; }
            output = output; index = 0;
            while index < 129 { if output.values[index] != cast(u8, index % 251) { return 3; } index = index + 1; }
            io.println("return-out-self-ok"); return 0;
        }''',
        '''if operation == "nested-copies" {''' + setup + '''
            WideNested nested = WideNested{first = original, second = original}; WideNested copied = nested;
            nested.first.values[0] = 99; copied.second.values[128] = 77;
            if copied.first.values[0] != 0 || nested.second.values[128] != 128 { return 1; }
            if copied.first.before != 65 || copied.first.after != 90 || copied.second.before != 65 || copied.second.after != 90 { return 2; }
            index = 0; while index < 129 { if copied.first.values[index] != cast(u8, index % 251) { return 3; } index = index + 1; }
            io.println("nested-copies-ok"); return 0;
        }'''])
    tails = []
    for size in COPY_SIZES[4:]:
        zeros = ','.join(['0'] * size)
        tails.append(f'''u8[{size}] original{size} = {{{zeros}}}; usize index{size} = 0;
            while index{size} < {size} {{ original{size}[index{size}] = cast(u8, index{size} % 251); index{size} = index{size} + 1; }}
            u8[{size}] copied{size} = original{size}; original{size}[0] = 99; copied{size} = copied{size};
            index{size} = 0; while index{size} < {size} {{ if copied{size}[index{size}] != cast(u8, index{size} % 251) {{ return 1; }} index{size} = index{size} + 1; }}''')
    operations.append('if operation == "block-word-tails" {\n' + '\n'.join(tails) + '\nio.println("block-word-tails-ok"); return 0; }')
    result = declarations + '\ni32 main() { text operation = process.argument(0);\n' + '\n'.join(operations) + '\nreturn 99; }\n'
    return result + ('process.exit(main());\n' if script else '')


def memory_operand(register, base, displacement):
    mode = 0 if displacement == 0 else (1 if displacement <= 127 else 2)
    result = bytes([mode * 64 + (register & 7) * 8 + (base & 7)])
    if base & 7 == 4:
        result += b'\x24'
    if mode == 1:
        result += bytes([displacement])
    if mode == 2:
        result += struct.pack('<I', displacement)
    return result


def word_copy(offset):
    return b'\x49\x8b' + memory_operand(0, 11, offset) + b'\x49\x89' + memory_operand(0, 10, offset)


def byte_copy(offset):
    return b'\x41\x0f\xb6' + memory_operand(0, 11, offset) + b'\x41\x88' + memory_operand(0, 10, offset)


def copy_templates(size):
    tail = b''.join(byte_copy(offset) for offset in range(size // 8 * 8, size))
    unrolled = b''.join(word_copy(offset) for offset in range(0, size // 8 * 8, 8)) + tail
    yield 'unrolled', unrolled
    if size >= 128:
        loop = b''.join(word_copy(offset) for offset in range(0, 32, 8))
        loop += b'\x4d\x8d\x5b\x20\x4d\x8d\x52\x20\x48\x8d\x49\xff\xe3\x02'
        loop += b'\xeb' + struct.pack('<b', -(len(loop) + 2))
        compact = b'\x48\x89\x8c\x24' + struct.pack('<I', 1296) + b'\xb9' + struct.pack('<I', size // 32)
        compact += loop + b'\x4d\x8d\x9b' + struct.pack('<I', (-(size // 32 * 32)) & 0xffffffff)
        compact += b'\x4d\x8d\x92' + struct.pack('<I', (-(size // 32 * 32)) & 0xffffffff)
        compact += b'\x48\x8b\x8c\x24' + struct.pack('<I', 1296)
        compact += b''.join(word_copy(offset) for offset in range(size // 32 * 32, size // 8 * 8, 8)) + tail
        yield 'volatile-compact', compact


def extracted_copies(path, allow_unrolled=False):
    data = path.read_bytes()
    pe_offset = struct.unpack_from('<I', data, 60)[0]
    section_start = pe_offset + 24 + struct.unpack_from('<H', data, pe_offset + 20)[0]
    text = None
    for index in range(struct.unpack_from('<H', data, pe_offset + 6)[0]):
        offset = section_start + index * 40
        if data[offset:offset + 8].rstrip(b'\0') == b'.text':
            length, address, raw_length, raw_offset = struct.unpack_from('<IIII', data, offset + 8)
            text = data[raw_offset:raw_offset + length]
    if text is None:
        raise ValueError('PE has no text section')
    copies = []
    for size in COPY_SIZES:
        matches = [(strategy, sequence, text.find(sequence)) for strategy, sequence in copy_templates(size)]
        matches = [match for match in matches if match[2] >= 0]
        if size >= 128 and not allow_unrolled:
            matches = [match for match in matches if match[0] == 'volatile-compact']
        if not matches:
            raise ValueError(f'No recognized actual {size}-byte copy in {path}')
        strategy, sequence, offset = matches[-1]
        copies.append({'size': size, 'strategy': strategy, 'rva': address + offset,
                       'bytes': text[offset:offset + len(sequence)].hex()})
    return copies


def abi_probe(specification):
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    kernel.VirtualAlloc.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_ulong, ctypes.c_ulong]
    kernel.VirtualAlloc.restype = ctypes.c_void_p
    kernel.VirtualFree.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_ulong]
    kernel.VirtualProtect.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong)]
    kernel.FlushInstructionCache.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t]
    prototype = ctypes.WINFUNCTYPE(None, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint64)
    allocations = []

    def executable_code(code):
        address = kernel.VirtualAlloc(None, len(code), 0x3000, 4)
        if not address:
            raise ctypes.WinError(ctypes.get_last_error())
        allocations.append(address)
        ctypes.memmove(address, code, len(code))
        previous = ctypes.c_ulong()
        if not kernel.VirtualProtect(address, len(code), 0x20, ctypes.byref(previous)):
            raise ctypes.WinError(ctypes.get_last_error())
        kernel.FlushInstructionCache(ctypes.c_void_p(-1), address, len(code))
        return address

    rows = []
    try:
        for copy in specification:
            size = copy['size']
            callee = b'\x48\x8d\xa4\x24' + struct.pack('<i', -1544)
            callee += bytes.fromhex(copy['bytes']) + b'\x48\x8d\xa4\x24' + struct.pack('<I', 1544) + b'\xc3'
            target = executable_code(callee)
            caller = b'\x48\x83\xec\x58\x48\x89\x74\x24\x20\x48\x89\x7c\x24\x28\x49\x89\xca\x49\x89\xd3'
            caller += b'\x48\xbe' + struct.pack('<Q', 0x123456789abcdef0) + b'\x48\xbf' + struct.pack('<Q', 0xfedcba9876543210)
            caller += b'\x48\xb9' + struct.pack('<Q', 0x3456789abcdef012)
            caller += b'\x66\x49\x0f\x6e\xc1\x48\x39\xc0\xf9\x9c\x58\x49\x89\x00'
            caller += b'\x48\xb8' + struct.pack('<Q', target) + b'\xff\xd0'
            caller += b'\x49\x89\x48\x08\x49\x89\x70\x10\x49\x89\x78\x18\x4d\x89\x50\x20\x4d\x89\x58\x28'
            caller += b'\x49\x89\x40\x30\x9c\x58\x49\x89\x40\x38\x49\x89\x50\x40\x66\x41\x0f\xd6\x40\x48\x4d\x89\x48\x50'
            caller += b'\x48\x8b\x74\x24\x20\x48\x8b\x7c\x24\x28\x48\x83\xc4\x58\xc3'
            function = prototype(executable_code(caller))
            for displacement in (0, 1, -1, 7, -7, 15, -15, size + 17):
                source_offset = size + 35
                destination_offset = source_offset + displacement
                length = max(source_offset, destination_offset) + size + 37
                expected = bytearray((index * 37 + 19) % 256 for index in range(length))
                storage = (ctypes.c_ubyte * length).from_buffer_copy(expected)
                state = (ctypes.c_uint64 * 11)()
                last_payload = 0
                for offset in range(0, size // 8 * 8, 8):
                    chunk = bytes(expected[source_offset + offset:source_offset + offset + 8])
                    last_payload = int.from_bytes(chunk, 'little')
                    expected[destination_offset + offset:destination_offset + offset + 8] = chunk
                for offset in range(size // 8 * 8, size):
                    last_payload = expected[source_offset + offset]
                    expected[destination_offset + offset] = last_payload
                destination = ctypes.addressof(storage) + destination_offset
                source = ctypes.addressof(storage) + source_offset
                function(destination, source, ctypes.addressof(state), 0xabcdef0123456789)
                assert bytes(storage) == bytes(expected), (size, displacement, 'payload/canary')
                assert state[0] == state[7], (size, displacement, 'flags')
                assert tuple(state[index] for index in (1, 2, 3)) == (0x3456789abcdef012, 0x123456789abcdef0, 0xfedcba9876543210), (size, displacement, 'RCX/RSI/RDI')
                assert (state[4], state[5], state[6], state[8], state[9], state[10]) == (destination, source, last_payload, source, 0xabcdef0123456789, 0xabcdef0123456789), (size, displacement, 'R10/R11/RAX/RDX/XMM0/R9')
                rows.append({'size': size, 'displacement': displacement, 'strategy': copy['strategy'], 'status': 'PASS'})
    finally:
        for address in allocations:
            kernel.VirtualFree(address, 0, 0x8000)
    return {'status': 'PASS', 'cases': rows, 'actual_emitted_sequences': specification,
            'caller': 'Win64 native CALL, shadow space, saved caller nonvolatiles',
            'oracle': 'independent forward-word/tail model; complete buffer canaries and register sentinels'}


def verify(executable, output, execution='both', allow_unrolled=False):
    executable = Path(executable).resolve(strict=True)
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    report = {'status': 'FAIL', 'sha256': digest, 'partial': execution != 'both' or allow_unrolled,
              'allow_unrolled_baseline': allow_unrolled, 'libraries': 'embedded',
              'cases': [], 'abi': [], 'artifacts': []}

    def observe(name, arguments, directory, build=False, expected=None):
        measurement = run_measured([str(argument) for argument in arguments], cwd=directory,
            timeout_seconds=120, max_private_bytes=(256 if build else 64) * MIB,
            max_working_set_bytes=64 * MIB, max_captured_output_bytes=MIB, sample_interval=.01)
        row = {'name': name, 'status': 'FAIL', 'measurement': measurement}
        report['cases'].append(row)
        assert measurement['exit_code'] == 0 and not measurement['stderr'], row
        assert not any(measurement[key] for key in ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated')), row
        if expected is not None:
            assert measurement['stdout'].splitlines() == expected, row
        row['status'] = 'PASS'
        return row

    try:
        modes = ('native', 'module-coff', 'script') if execution == 'both' else (('native', 'module-coff') if execution == 'native' else ('script',))
        for mode in modes:
            directory = output / mode
            directory.mkdir()
            source = directory / 'main.p'
            source.write_text(source_text(mode == 'script'), encoding='utf-8')
            project = directory / 'openc.project.json'
            project.write_text(json.dumps({'edition': 'OpenC 1.0', 'profile': 'standard', 'target': 'windows-x86_64',
                'modules': {'app.main': [source.as_posix()], **{'system.' + name:
                    ['@openc/standard_library/system.' + name + '/source/' + name + '.p']
                    for name in ('io', 'memory', 'process', 'text')}}}, indent=2) + '\n')
            if mode != 'script':
                program = directory / 'program.exe'
                command = [executable, 'build', '--project=' + str(project), '--output=' + str(program), '--no-cache']
                if mode == 'module-coff':
                    command = [executable, 'artifact', '--project=' + str(project), '--kind=module-coff-set', '--output=' + str(directory / 'objects'), '--linked-exe=' + str(program)]
                observe(mode + ':build', command, directory, True)
                report['artifacts'].append({'mode': mode, 'path': str(program),
                    'sha256': hashlib.sha256(program.read_bytes()).hexdigest()})
                invocation = [program]
            else:
                invocation = [executable, 'script', source, '--']
            for operation in OPERATIONS:
                observe(mode + ':' + operation, [*invocation, operation], directory, expected=[operation + '-ok'])
            if mode != 'script':
                specification = directory / 'copy-sequences.json'
                image_digest = hashlib.sha256(program.read_bytes()).hexdigest()
                specification.write_text(json.dumps(extracted_copies(program, allow_unrolled), indent=2))
                observed = observe(mode + ':win64-copy-abi', [sys.executable, '-B', Path(__file__).resolve(), '--abi-probe', specification], directory)
                result = json.loads(observed['measurement']['stdout'])
                assert result['status'] == 'PASS' and len(result['cases']) == len(COPY_SIZES) * 8, result
                assert hashlib.sha256(program.read_bytes()).hexdigest() == image_digest
                report['abi'].append({'mode': mode, 'image_sha256': image_digest, 'result': result})
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        report['status'] = 'PASS'
    except Exception as error:
        report['error'] = str(error)
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    return report


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] == '--abi-probe':
        print(json.dumps(abi_probe(json.loads(Path(sys.argv[2]).read_text()))))
        raise SystemExit(0)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--execution', choices=('both', 'native', 'script'), default='both')
    parser.add_argument('--allow-unrolled', action='store_true', help='Old-baseline diagnostic only; always marked partial')
    arguments = parser.parse_args()
    result = verify(arguments.executable, arguments.output, arguments.execution, arguments.allow_unrolled)
    print(json.dumps({'status': result['status'], 'cases': len(result['cases']), 'error': result.get('error', '')[-1500:]}))
    raise SystemExit(result['status'] != 'PASS')
