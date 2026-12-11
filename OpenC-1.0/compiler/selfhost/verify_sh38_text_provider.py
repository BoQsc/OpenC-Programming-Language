"""Check Core text construction without a mapped standard-library formatter."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import shutil
import struct
import subprocess


def display(value):
    if math.isnan(value):
        return 'nan'
    if math.isinf(value):
        return '-inf' if value < 0 else 'inf'
    if value == 0:
        return '-0.0' if math.copysign(1, value) < 0 else '0.0'
    sign = '-' if value < 0 else ''
    value = abs(value)
    exponent = 0
    while value >= 10:
        value /= 10
        exponent += 1
    while value < 1:
        value *= 10
        exponent -= 1
    digits = ''
    for position in range(17):
        whole = 0
        while value >= 1 and whole < 9:
            value -= 1
            whole += 1
        digits += str(whole)
        value *= 10
        if value == 0:
            if position == 0:
                digits += '.0'
            break
        if position == 0:
            digits += '.'
    return sign + digits + ('e' + str(exponent) if exponent else '')


def source():
    patterns = {
        64: [0, 1, 0x8000000000000000, 0x8000000000000001,
             0x000FFFFFFFFFFFFF, 0x0010000000000000, 0x3FF0000000000000,
             0x3FF4000000000000, 0x3FB999999999999A, 0xBFF4000000000000,
             0x4000000000000000, 0x4024000000000000, 0x408F400000000000,
             0x7FEFFFFFFFFFFFFF, 0xFFEFFFFFFFFFFFFF,
             0x7FF0000000000000, 0xFFF0000000000000,
             0x7FF8000000000001, 0xFFF8000000000001],
        32: [0, 1, 0x80000000, 0x80000001, 0x007FFFFF, 0x00800000,
             0x3F800000, 0x3FA00000, 0x3DCCCCCD, 0xBFA00000,
             0x7F7FFFFF, 0xFF7FFFFF, 0x7F800000, 0xFF800000,
             0x7FC00001, 0xFFC00001],
    }
    lines = ['i32 main() {', '    unsafe {']
    vectors = []
    for bits, values in patterns.items():
        for raw in values:
            value = struct.unpack('<d' if bits == 64 else '<f', raw.to_bytes(bits // 8, 'little'))[0]
            expected = display(value)
            identity = len(vectors) + 1
            lines.append(f'        u{bits} raw_{identity} = {raw};')
            lines.append(f'        if text(reinterpret(f{bits}, raw_{identity})) != "{expected}" {{ return {identity}; }}')
            vectors.append({'bits': bits, 'raw': raw, 'expected': expected})
    lines.extend(['    }', '    return 0;', '}'])
    return '\n'.join(lines) + '\n', vectors


def observe(arguments, directory):
    result = subprocess.run([str(value) for value in arguments], cwd=directory,
        stdin=subprocess.DEVNULL, capture_output=True, timeout=120,
        creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
    return {'exit_code': result.returncode, 'stdout': result.stdout.decode('utf-8', 'replace'),
            'stderr': result.stderr.decode('utf-8', 'replace')}


def verify(executable, output):
    executable = Path(executable).resolve(strict=True)
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=False)
    authored, vectors = source()
    path = output / 'core.p'
    path.write_text(authored, encoding='utf-8', newline='\n')
    manifest = output / 'openc.project.json'
    manifest.write_text(json.dumps({'edition': 'OpenC 1.0', 'profile': 'standard',
        'target': 'windows-x86_64', 'modules': {'application.core': ['core.p']}}, indent=2) + '\n', encoding='utf-8')
    report = {'status': 'FAIL', 'partial': False, 'cases': [], 'vectors': vectors,
              'compiler_sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'scope': 'Core constructor provider without any mapped SDK module'}
    try:
        for kind in ('native', 'module-coff'):
            program = output / (kind + '.exe')
            if kind == 'native':
                command = [executable, 'build', '--project=' + str(manifest), '--output=' + str(program), '--no-cache']
            else:
                command = [executable, 'artifact', '--project=' + str(manifest), '--kind=module-coff-set',
                    '--output=' + str(output / 'objects'), '--linked-exe=' + str(program)]
            built = observe(command, output)
            row = {'id': 'core-text-provider:' + kind, 'status': 'FAIL', 'build': built,
                   'vector_count': len(vectors)}
            report['cases'].append(row)
            if built['exit_code'] or not program.is_file():
                raise ValueError('Core provider build failed: ' + json.dumps(built))
            copied = output / ('alone-' + kind)
            copied.mkdir()
            target = copied / 'program.exe'
            shutil.copyfile(program, target)
            row['execution'] = observe([target], copied)
            if row['execution'] != {'exit_code': 0, 'stdout': '', 'stderr': ''}:
                raise ValueError('Core constructor differs from display oracle: ' + json.dumps(row))
            row['status'] = 'PASS'
        report['status'] = 'PASS'
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report['error'] = str(error)
    (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    result = verify(arguments.executable, arguments.output)
    print(json.dumps({key: result[key] for key in ('status', 'cases')}))
    raise SystemExit(result['status'] != 'PASS')
