"""Generate SH-37 API prose and Hosted contract coverage from authored contracts."""
import argparse
import hashlib
import json
from pathlib import Path
import re

from generate_api_reference import declarations, mask

ROOT = Path(__file__).resolve().parents[1]
MARKER = '<!-- SH37-CONTRACTS -->'
BASELINE_MODULES = {'system.file', 'system.io', 'system.memory', 'system.path', 'system.process', 'system.text'}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def generate(root=ROOT):
    specs = json.loads((root / 'docs/sh37/library_contracts.json').read_text(encoding='utf-8'))
    outputs = {}
    for module, entries in specs.items():
        source = (root/'standard_library'/module/'source'/(module.split('.')[-1]+'.p')).read_text(encoding='utf-8')
        actual = {}
        for declaration in declarations(source)[0]:
            identifier = module+'.'+(declaration.name.replace('_', '-') if declaration.kind == 'function' else declaration.name)
            if module == 'system.io' and declaration.name == 'print':
                identifier += '-'+re.search(r'\bprint\((\w+)\s+', declaration.text)[1]
            actual[identifier] = re.sub(r'\s+', '', declaration.text).rstrip(';')
        for entry in entries:
            if actual.get(entry['api_id']) != re.sub(r'\s+', '', entry['signature']).rstrip(';'):
                raise ValueError('Authored signature differs from source: '+entry['api_id'])
        path = 'standard_library/' + module + '/README.md'
        original = (root / path).read_text(encoding='utf-8').split(MARKER)[0].rstrip()
        blocks = [original, '', MARKER, '', '## SH-37 public APIs', '',
                  'Generated from `docs/sh37/library_contracts.json`. These contracts describe',
                  'source behavior; execution qualification is recorded separately.', '']
        expanded = []
        for entry in entries:
            expanded.append(entry)
            for name, field in entry.get('fields', {}).items():
                expanded.append({'api_id': entry['api_id'] + '.' + name, 'signature': field['signature'],
                                 'parameters': 'This is a stored field, not a callable operation.',
                                 'results_failures': field['description'], 'ownership_encoding': entry['ownership_encoding'],
                                 'target_execution_modes': entry['target_execution_modes'],
                                 'example': 'Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.'})
        for entry in expanded:
            blocks.extend(['<a id="' + entry['api_id'] + '"></a>', '', '## `' + entry['api_id'] + '`', '',
                           '```openc', entry['signature'], '```', ''])
            for title, key in (('Parameters', 'parameters'), ('Results and failures', 'results_failures'),
                               ('Ownership and encoding', 'ownership_encoding'), ('Target and execution modes', 'target_execution_modes'),
                               ('Example', 'example')):
                blocks.extend(['### ' + title, '', entry[key], ''])
        outputs[path] = '\n'.join(blocks).rstrip() + '\n'
    project = json.loads((root / 'standard_library/openc.project.json').read_text(encoding='utf-8'))
    if not BASELINE_MODULES.issubset(project['modules']):
        raise ValueError('Retained Hosted baseline module registration is incomplete')
    rows = []
    counts = {'functions': 0, 'resources': 0, 'structs': 0, 'fields': 0}
    for module, files in sorted(project['modules'].items()):
        if module not in BASELINE_MODULES:
            continue
        readme = 'standard_library/' + module + '/README.md'
        prose = outputs.get(readme, (root / readme).read_text(encoding='utf-8'))
        anchors = list(re.finditer(r'<a\s+id=["\']([^"\']+)["\'][^>]*>\s*</a>', prose))
        sections = {anchor[1]: prose[anchor.end():anchors[index + 1].start() if index + 1 < len(anchors) else len(prose)]
                    for index, anchor in enumerate(anchors)}
        for filename in files:
            source_path = 'standard_library/' + filename
            raw = (root / source_path).read_bytes()
            source = raw.decode('utf-8')
            exported, _, _ = declarations(source)
            for declaration in exported:
                identifier = module + '.' + (declaration.name.replace('_', '-') if declaration.kind == 'function' else declaration.name)
                if module == 'system.io' and declaration.name == 'print':
                    identifier += '-' + re.search(r'\bprint\((\w+)\s+', declaration.text)[1]
                entries = [(identifier, declaration.kind, declaration.text)]
                if declaration.kind in ('struct', 'resource'):
                    body = declaration.text[declaration.text.index('{') + 1:declaration.text.rindex('}')]
                    for field in mask(body).split(';'):
                        if field.strip():
                            entries.append((identifier + '.' + re.findall(r'[A-Za-z_]\w*', field)[-1], 'field', field.strip() + ';'))
                for api_id, kind, signature in entries:
                    if api_id not in sections:
                        raise ValueError('Missing authored contract: ' + api_id)
                    rows.append({'api_id': api_id, 'module': module, 'kind': kind, 'signature': signature,
                                 'source': source_path, 'source_sha256': sha(raw), 'source_line': declaration.line,
                                 'readme': readme, 'anchor': api_id, 'contract_sha256': sha(sections[api_id].encode()),
                                 'sections': ['parameters', 'results_failures', 'ownership_encoding', 'target_execution_modes', 'example'],
                                 'example_status': 'illustrative', 'execution_verified': False})
                    if kind == 'function':
                        counts['functions'] += 1
                    elif kind == 'resource':
                        counts['resources'] += 1
                    elif kind == 'struct':
                        counts['structs'] += 1
                    elif kind == 'field':
                        counts['fields'] += 1
    coverage = {'schema': 'openc.sh29.hosted_contract_coverage.v1',
                'authority': 'Source exports define declaration inventory; README prose is authored explanatory coverage, not execution evidence.',
                'counts': counts, 'entries': rows}
    outputs['docs/reference/HOSTED_CONTRACT_COVERAGE.json'] = json.dumps(coverage, indent=2) + '\n'
    return outputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    arguments = parser.parse_args()
    stale = []
    for relative, content in generate().items():
        path = ROOT / relative
        if arguments.check:
            if not path.is_file() or path.read_bytes() != content.encode():
                stale.append(relative)
        else:
            path.write_text(content, encoding='utf-8', newline='\n')
    if stale:
        raise SystemExit('Stale SH-37 contracts: ' + ', '.join(stale))
    print(json.dumps({'status': 'PASS', 'mode': 'check' if arguments.check else 'generate', 'outputs': len(generate())}))


if __name__ == '__main__':
    main()
