"""Validate authored SH-38 export contracts and generate source-bound reference metadata."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re

from generate_api_reference import declarations, mask, TOKEN

ROOT = Path(__file__).resolve().parents[1]
SPEC = 'docs/sh38/library_contracts.json'
MODULES = ('system.binary', 'system.data', 'system.document', 'system.http', 'system.net',
           'system.numeric', 'system.script', 'system.task', 'system.utility')
LEGACY = {'system.file', 'system.io', 'system.memory', 'system.path', 'system.process', 'system.text'}
READING_ORDER = ['docs/REFERENCE.md', 'docs/sh38/generated/API_REFERENCE.md', 'docs/sh38/SCRIPTING.md']
FAMILY_NAMES = ('text', 'print', 'println', 'write', 'append')
FAMILY_PROFILES = ['Core with explicit imports', 'native-script', 'CLI-script', 'interactive']
INDEX_MARKER = '<!-- SH38-CONTRACT-INDEX -->'


def sha(value):
    return hashlib.sha256(value).hexdigest()


def read(root, relative):
    path = (root / relative).resolve(strict=True)
    if not path.is_relative_to(root.resolve()) or '\\' in relative or ':' in relative:
        raise ValueError('Unsafe contract path: ' + relative)
    return path.read_bytes()


def normalized(value):
    return value.replace('\r\n', '\n').replace('\r', '\n').strip()


def signature_hash(value):
    return sha(normalized(value).encode('utf-8'))


def documentation_signature(value):
    value = re.sub(r'\bexport\s+', '', value).replace('memory.Bytes', 'Bytes')
    return re.sub(r'\s+', '', value)


def fields(declaration):
    if declaration.kind not in ('resource', 'struct'):
        return []
    source = declaration.text
    begin = source.index('{') + 1
    end = source.rindex('}')
    tokens = list(TOKEN.finditer(mask(source[begin:end])))
    rows = []
    first = 0
    depth = 0
    for token in tokens:
        value = token.group()
        if value in ('(', '[', '{'):
            depth += 1
        elif value in (')', ']', '}'):
            depth -= 1
        elif value == ';' and depth == 0:
            signature = source[begin + first:begin + token.end()].strip()
            left = mask(signature).split('=', 1)[0].rstrip(';').strip()
            identifiers = re.findall(r'[A-Za-z_]\w*', left)
            if not identifiers:
                raise ValueError('Unrecognized public field: ' + signature)
            rows.append({'name': identifiers[-1], 'signature': signature,
                         'signature_sha256': signature_hash(signature)})
            first = token.end()
    if len(rows) != declaration.members or len({row['name'] for row in rows}) != len(rows):
        raise ValueError('Field coverage differs: ' + declaration.name)
    return rows


def inventory(root):
    project = json.loads(read(root, 'standard_library/openc.project.json'))
    modules = project['modules']
    if {name for name in modules if name.startswith('system.') and name not in LEGACY} != set(MODULES):
        raise ValueError('New public module inventory differs from SH-38 contract coverage')
    result = {}
    seen_sources = set()
    for module in MODULES:
        sources = modules.get(module)
        if not isinstance(sources, list) or not sources or len(set(sources)) != len(sources):
            raise ValueError('Missing/duplicate module sources: ' + module)
        discovered = sorted(path.relative_to(root / 'standard_library').as_posix()
            for path in (root / 'standard_library' / module / 'source').glob('*.p'))
        if sorted(sources) != discovered:
            raise ValueError('Incomplete multi-source membership: ' + module)
        rows = []
        for source in sources:
            relative = 'standard_library/' + source
            if source in seen_sources:
                raise ValueError('Source registered more than once: ' + source)
            seen_sources.add(source)
            raw = read(root, relative)
            if len(raw) > 131072:
                raise ValueError('Public unit exceeds 128 KiB: ' + source)
            text = raw.decode('utf-8-sig').replace('\r\n', '\n')
            exported, excluded, parity = declarations(text)
            rows.extend({'declaration': declaration, 'source': relative, 'source_sha256': sha(raw),
                         'excluded_private_externals': excluded, 'lexical_export_parity': parity}
                        for declaration in exported)
        counts = Counter(row['declaration'].name for row in rows)
        for row in rows:
            declaration = row['declaration']
            identifier = module + '.' + declaration.name
            if counts[declaration.name] > 1:
                identifier += '-' + signature_hash(declaration.text)[:12]
            row['api_id'] = identifier
        if len({row['api_id'] for row in rows}) != len(rows):
            raise ValueError('Duplicate public declaration: ' + module)
        result[module] = rows
    return result


def sections(value):
    matches = list(re.finditer(r'^#{1,6}\s+(.+?)\s*$', value, re.MULTILINE))
    result = {}
    for index, match in enumerate(matches):
        name = match[1].replace('`', '')
        if name in result:
            raise ValueError('Ambiguous README heading: ' + name)
        result[name] = value[match.end():matches[index + 1].start() if index + 1 < len(matches) else len(value)]
    return result


def binding(module, row):
    name = row['declaration'].name
    if module == 'system.data':
        if name in ('TextBuilder', 'builder', 'builder_destroy', 'append', 'finish'):
            return ['TextBuilder']
        if name == 'TextList' or name.startswith('list_') or name == 'text_list':
            return ['TextList']
        return ['Pure duration values'] if name == 'Duration' or name.startswith('duration_') else ['Strict owned JSON']
    if module == 'system.http':
        return ['Client'] if row['source'].endswith('/http.p') else ['HTTP/1.1 server']
    if module == 'system.net':
        return ['system.net']
    if module == 'system.numeric':
        return ['Public API', 'Parsing' if name == 'parse_f64' else 'Serialization']
    if module == 'system.utility':
        return ['Clock types and duration bounds'] if name in ('Instant', 'Deadline', 'WallTime', 'monotonic', 'elapsed', 'deadline_limit_ms', 'deadline', 'remaining', 'expired', 'wall_time', 'sleep_limit_ms', 'sleep') else ['Encodings and digest']
    if module == 'system.script':
        return ['Public declarations', 'Failures and cleanup']
    if module == 'system.task':
        return ['Public API', 'Launch contract', 'Scheduling and backpressure']
    if module == 'system.document':
        if name.startswith('json_'):
            return ['Public interface', 'JSON adapter']
        if name in ('FileWatch', 'FileChange', 'save_checked') or name.startswith('watch'):
            return ['Public interface', 'External observation and checked saves', 'Status values']
        return ['Public interface', 'Lifetime and bounds', 'Save policy' if name == 'save' else 'Status values']
    return ['Public interface', 'Metadata', 'Hostile-input limits and rejection']


def readme_anchor(module, declaration, field=None):
    identifier = module + '.' + (declaration.name.replace('_', '-') if declaration.kind == 'function' else declaration.name)
    return identifier + ('.' + field if field else '')


def anchor_index(module, rows):
    groups = {}
    for row in rows:
        declaration = row['declaration']
        identifier = readme_anchor(module, declaration)
        groups.setdefault(identifier, []).append(normalized(declaration.text))
        for field in fields(declaration):
            groups.setdefault(readme_anchor(module, declaration, field['name']), []).append(field['signature'])
    lines = [INDEX_MARKER, '', '## Generated source contract index', '',
        'Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not '
        'additional frontend overloads or proof of execution. The authored sections above define the detailed '
        'limits, ownership and failure policy; final execution qualification is separate.', '']
    for identifier, signatures in groups.items():
        field = identifier.count('.') > 2
        lines += ['<a id="' + identifier + '"></a>', '', '### `' + identifier + '`', '',
                  '```openc', '\n'.join(signatures), '```', '',
                  'Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: '
                  'the authored module sections above. ' + ('Stored field, not a call. ' if field else '') + 'No execution claim.', '']
    return '\n'.join(lines).rstrip() + '\n'


def draft(root=ROOT):
    authored = {'schema': 'openc.sh38.library_contracts.v1', 'evidence_state': 'AUTHORED_NOT_QUALIFIED',
                'reading_order': READING_ORDER, 'modules': {}, 'compiler_families': [
        {'name': name, 'source_export': False, 'kind': 'language-constructor' if name == 'text' else 'frontend-closed-family',
         'source_adapter': None if name == 'text' else 'system.script.' + name,
         'profiles': FAMILY_PROFILES,
         'minimum_arguments': 1 if name in ('write', 'append') else 0,
         'path_arguments': 1 if name in ('write', 'append') else 0,
         'maximum_arguments': 257 if name in ('write', 'append') else 256,
         'maximum_parts': 256, 'maximum_result_bytes': 1048576,
         'documentation': ['Text construction and multi-part output']} for name in FAMILY_NAMES]}
    for module, rows in inventory(root).items():
        entries = []
        for row in rows:
            declaration = row['declaration']
            entries.append({'api_id': row['api_id'], 'kind': declaration.kind, 'name': declaration.name,
                'signature': normalized(declaration.text), 'signature_sha256': signature_hash(declaration.text),
                'documentation': binding(module, row), 'fields': fields(declaration)})
        authored['modules'][module] = {'readme': 'standard_library/' + module + '/README.md',
            'sources': list(dict.fromkeys(row['source'] for row in rows)),
            'target': 'windows-x86_64', 'execution_claim': 'REQUIRES_SAME_BINARY_QUALIFICATION',
            'declarations': entries}
    return authored


def generate(root=ROOT):
    root = Path(root).resolve(strict=True)
    spec = json.loads(read(root, SPEC))
    if spec.get('schema') != 'openc.sh38.library_contracts.v1' or spec.get('evidence_state') != 'AUTHORED_NOT_QUALIFIED':
        raise ValueError('Unsupported or misleading contract evidence state')
    if spec.get('reading_order') != READING_ORDER or set(spec.get('modules', {})) != set(MODULES):
        raise ValueError('Full reference must remain first and all new modules must be covered')
    actual = inventory(root)
    entries = []
    counts = Counter()
    indexed_readmes = {}
    families = spec.get('compiler_families', [])
    if [entry.get('name') for entry in families] != list(FAMILY_NAMES):
        raise ValueError('Missing canonical compiler-family contract')
    script_sections = sections(read(root, 'standard_library/system.script/README.md').decode('utf-8'))
    for family in families:
        name = family['name']
        expected_kind = 'language-constructor' if name == 'text' else 'frontend-closed-family'
        if family.get('source_export') is not False or family.get('kind') != expected_kind or family.get('source_adapter') != (None if name == 'text' else 'system.script.' + name) or family.get('maximum_arguments') != (257 if name in ('write', 'append') else 256) or family.get('maximum_parts') != 256 or family.get('maximum_result_bytes') != 1048576 or family.get('minimum_arguments') != (1 if name in ('write', 'append') else 0) or family.get('path_arguments') != (1 if name in ('write', 'append') else 0) or any(name not in script_sections for name in family['documentation']):
            raise ValueError('Invalid compiler-family bounds/documentation')
        if family.get('profiles') != FAMILY_PROFILES:
            raise ValueError('Compiler-family Core/native/script profile metadata differs')
        if name != 'text':
            adapters = [row for row in actual['system.script'] if row['declaration'].kind == 'function'
                and row['declaration'].name == name and 'ref const Bytes' not in row['declaration'].text]
            if len(adapters) != 1:
                raise ValueError('Missing canonical source adapter: ' + name)
            family['adapter_api_id'] = adapters[0]['api_id']
            family['adapter_signature_sha256'] = signature_hash(adapters[0]['declaration'].text)
    lines = ['# SH-38 public API reference', '', '[Full reference](../../REFERENCE.md) first · '
             '[Practical scripting](../SCRIPTING.md) · [Contract authoring](../library_contracts.json)', '',
             'Generated from actual exported declarations and reviewed README bindings. This is declaration/field '
             'coverage, not a blanket claim of execution, ABI support, or final qualification. Private provider '
             'externals are not public functions. Compiler convenience families are recorded separately.', '',
             '## Frontend text constructor and closed families', '',
             '`text(parts...)` is a public language constructor, including ordinary Core; it is not a guessed '
             'source function. Parts are ordered typed text/primitive values, evaluated once left-to-right, without '
             'inserted separators. These families do not imply general variadics, dynamic coercion or implicit GC.', '',
             '| Frontend call | Arguments | Backing source declaration |', '| --- | --- | --- |']
    for family in families:
        spelling = family['name'] + ('(path, parts...)' if family['path_arguments'] else '(parts...)')
        lines.append('| `' + spelling + '` | ' + str(family['minimum_arguments']) + '..' + str(family['maximum_arguments']) + ' total, 0..256 parts; at most 1 MiB UTF-8 | '
            + ('Language constructor, not a source export' if family['source_adapter'] is None else '`' + family['source_adapter'] + '` adapter') + ' |')
    lines += ['', 'For `write`/`append` the path counts toward the total. The ordinary `write(path, ref const Bytes)` '
              'overload remains separate. [Full frontend/ownership contract](../../../standard_library/system.script/README.md).', '']
    for module in MODULES:
        contract = spec['modules'][module]
        readme = contract['readme']
        prose = read(root, readme).decode('utf-8-sig').replace('\r\n', '\n').split(INDEX_MARKER)[0].rstrip() + '\n'
        available = sections(prose)
        indexed = prose.rstrip() + '\n\n' + anchor_index(module, actual[module])
        indexed_readmes[readme] = indexed.encode('utf-8')
        expected = contract['declarations']
        by_id = {entry['api_id']: entry for entry in expected}
        if len(by_id) != len(expected) or set(by_id) != {row['api_id'] for row in actual[module]}:
            raise ValueError('Missing, duplicate or unreviewed declaration contract: ' + module)
        if contract['sources'] != list(dict.fromkeys(row['source'] for row in actual[module])):
            raise ValueError('Authored multi-source contract differs: ' + module)
        lines += ['## ' + module, '', '[Detailed lifetime, limits and failure contract](../../../' + readme + ').', '']
        for row in actual[module]:
            declaration = row['declaration']
            entry = by_id[row['api_id']]
            if entry['kind'] != declaration.kind or entry['name'] != declaration.name or entry['signature'] != normalized(declaration.text) or entry['signature_sha256'] != signature_hash(declaration.text):
                raise ValueError('Signature drift requires reviewed contract change: ' + row['api_id'])
            members = fields(declaration)
            if entry.get('fields') != members:
                raise ValueError('Field drift or missing field contract: ' + row['api_id'])
            references = entry.get('documentation')
            if not isinstance(references, list) or not references or any(name not in available or not available[name].strip() for name in references):
                raise ValueError('Missing detailed README contract: ' + row['api_id'])
            if declaration.kind == 'function' and documentation_signature(declaration.text) not in documentation_signature(prose):
                raise ValueError('Missing source signature in README: ' + row['api_id'])
            base = {'api_id': row['api_id'], 'module': module, 'kind': declaration.kind,
                'signature': normalized(declaration.text), 'signature_sha256': entry['signature_sha256'],
                'source': row['source'], 'source_line': declaration.line, 'source_sha256': row['source_sha256'],
                'readme': readme, 'readme_sha256': sha(indexed.encode()), 'readme_anchor': readme_anchor(module, declaration), 'documentation': references,
                'contract_sha256': sha(json.dumps(entry, sort_keys=True).encode()),
                'execution_verified': False, 'execution_evidence': None, 'coverage_kind': 'declaration'}
            if module == 'system.script' and declaration.name in FAMILY_NAMES[1:] and 'ref const Bytes' not in declaration.text:
                base['coverage_kind'] = 'source-adapter-declaration'
                base['frontend_family'] = declaration.name
            entries.append(base)
            counts[declaration.kind] += 1
            lines += ['### `' + row['api_id'] + '`', '', '```openc', normalized(declaration.text), '```', '',
                '[Source](../../../' + row['source'] + '#L' + str(declaration.line) + ') · '
                '[Detailed contract](../../../' + readme + ')', '']
            for member in members:
                field = dict(base, api_id=row['api_id'] + '.' + member['name'], kind='field',
                    signature=member['signature'], signature_sha256=member['signature_sha256'],
                    readme_anchor=readme_anchor(module, declaration, member['name']),
                    coverage_kind='stored-field', field_role='implementation-owned; do not forge' if declaration.kind == 'resource' else 'typed value/metadata; follow the detailed lifetime contract')
                entries.append(field)
                counts['field'] += 1
    coverage = {'schema': 'openc.sh38.api_contract_coverage.v1', 'evidence_state': 'AUTHORED_NOT_QUALIFIED',
        'reading_order': READING_ORDER, 'counts': dict(sorted(counts.items())),
        'compiler_families': families, 'entries': entries, 'execution_verified': False}
    outputs = {'docs/sh38/generated/API_CONTRACT_COVERAGE.json': (json.dumps(coverage, ensure_ascii=False, sort_keys=True, separators=(',', ':')) + '\n').encode(),
               'docs/sh38/generated/API_REFERENCE.md': ('\n'.join(lines).rstrip() + '\n').encode()}
    outputs.update(indexed_readmes)
    if any(len(value) > 262144 for value in outputs.values()):
        raise ValueError('SH-38 reference output exceeds the unchanged 256 KiB per-resource limit')
    return outputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--validate-only', action='store_true', help='validate authored inputs without writing or requiring generated outputs')
    parser.add_argument('--root', type=Path, default=ROOT)
    arguments = parser.parse_args()
    root = arguments.root.resolve(strict=True)
    outputs = generate(root)
    stale = []
    for relative, content in outputs.items():
        path = root / relative
        if arguments.validate_only:
            continue
        if arguments.check:
            if not path.is_file() or path.read_bytes() != content:
                stale.append(relative)
        else:
            if relative.startswith('standard_library/'):
                original = path.read_text(encoding='utf-8-sig').replace('\r\n', '\n').split(INDEX_MARKER)[0].rstrip()
                expected = content.decode('utf-8').split(INDEX_MARKER)[0].rstrip()
                if original != expected:
                    raise SystemExit('Authored README changed during generation; retry without overwriting: ' + relative)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
    if stale:
        raise SystemExit('Stale SH-38 generated reference: ' + ', '.join(stale))
    print(json.dumps({'status': 'PASS', 'mode': 'validate-only' if arguments.validate_only else 'check' if arguments.check else 'generate', 'outputs': len(outputs), 'execution_verified': False}))


if __name__ == '__main__':
    main()
