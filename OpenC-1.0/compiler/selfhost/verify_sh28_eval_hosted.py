"""Six public Hosted modules: real source graph, native/VM output and effects.

One supplied compiler performs every build and script execution. Public source
graphs and dedicated direct ABI probes run without flattened library sources,
module overrides or component EXEs. The output directory must be fresh. This is a gate, not a shipping
milestone declaration; the caller owns the complete qualification matrix.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path
import subprocess

from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
MIB = 1024 * 1024
IMPORTS = "".join(f"import system.{name};\n" for name in
                  ("file", "memory", "path", "process", "text", "io"))


def approved_system32_catalog(registry_path=None, expected_source_sha256=None):
    registry_path = registry_path or ROOT / 'compiler/selfhost/source/sh38_system.p'
    payload = registry_path.read_bytes()
    digest = hashlib.sha256(payload).hexdigest()
    if expected_source_sha256 is not None and (re.fullmatch(r'[0-9a-f]{64}', expected_source_sha256) is None or digest != expected_source_sha256):
        raise ValueError('Approved System32 catalog source SHA differs from the frozen observation')
    registry = payload.decode('utf-8')
    count_match = re.search(r'\bsh38_system_count\s*\(\s*\)\s*\{\s*return\s+(\d+)\s*;', registry)
    rows = re.findall(r'if\s+index\s*==\s*(\d+)\s*\{\s*return\s+Sh38SystemApi\s*\{\s*library\s*=\s*"([^"]+)"\s*,\s*name\s*=\s*"([^"]+)"\s*,\s*arity\s*=\s*(-?\d+)\s*\}', registry)
    if count_match is None:
        raise ValueError('Approved System32 catalog count is missing')
    count = int(count_match[1])
    if count < 1 or [int(row[0]) for row in rows] != list(range(count)):
        raise ValueError('Approved System32 catalog is incomplete or has invalid IDs')
    if 144 + count * 8 > 512:
        raise ValueError('Approved System32 catalog exceeds the runtime cache')
    if any(not 0 <= int(row[3]) <= 8 for row in rows):
        raise ValueError('Approved System32 catalog exceeds the eight-argument scalar thunk')
    entries = {name: {'id': int(index), 'library': library, 'arity': int(arity)}
               for index, library, name, arity in rows}
    if len(entries) != count:
        raise ValueError('Approved System32 catalog has duplicate names')
    metadata = {'source': str(registry_path.resolve()), 'sha256': digest, 'count': count,
                'cache_api_base': 144, 'cache_end': 144 + count * 8,
                'runtime_data_bytes': 512, 'maximum_scalar_arity': 8}
    return entries, metadata


def runtime_abi_inventory(modules, rows, bridge_paths, expected_catalog_sha256=None):
    """Require dedicated paired ABI probes and record wrapper reachability.

    This inventories the full ABI required by the selected public import graph.
    A source mention alone cannot certify an alias: a passing Native/VM case
    must explicitly call that external alias. Only explicit bridges and the
    shared approved System32 catalog qualify; arbitrary DLL fallback does not.
    """
    declarations = {}; functions = {}; owners = {}
    for module, source in modules.items():
        # Mask comments without changing offsets. Strings must remain intact for
        # external link names; the brace walk below skips quoted string bodies.
        source = re.sub(r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/',
                        lambda m: m[0] if m[0].startswith('"') else ' ' * len(m[0]), source)
        for match in re.finditer(r'\bexternal\s*\(\s*c\s*,\s*"([^"]+)"\s*\)\s+[^;{(]*?\b(\w+)\s*\(', source):
            declarations[(module, match[2])] = match[1]; owners[match[1]] = module
        pattern = r'\b(?:export\s+)?(?:unsafe\s+)?\w+\s+(\w+)\s*\([^;{}]*\)\s*\{'
        for match in re.finditer(pattern, source):
            at = match.end(); depth = 1; quoted = False; escaped = False
            while at < len(source) and depth:
                char = source[at]
                if quoted:
                    if escaped: escaped = False
                    elif char == '\\': escaped = True
                    elif char == '"': quoted = False
                elif char == '"': quoted = True
                elif char == '{': depth += 1
                elif char == '}': depth -= 1
                at += 1
            functions.setdefault((module, match[1]), []).append(source[match.end():at-1])
    bridge_source = '\n'.join(path.read_text(encoding='utf-8') for path in bridge_paths)
    supported = set(re.findall(r'\bname\s*==\s*"([^"]+)"', bridge_source))
    native_registry = (ROOT/'compiler/selfhost/source/backend_native_scalar_emit_call.p').read_text(encoding='utf-8')
    supported.update(re.findall(r'\bname\s*==\s*"([^"]+)"', native_registry))
    approved, approved_metadata = approved_system32_catalog(expected_source_sha256=expected_catalog_sha256)
    supported.update(approved)
    evidence = {alias: set() for alias in owners}
    direct_evidence = {alias: set() for alias in owners}
    for row in rows:
        if not row['passed'] or row.get('native_oracle') is False: continue
        for alias in row.get('direct_runtime_aliases', []):
            if alias in direct_evidence: direct_evidence[alias].add(row['name'])
        pending = [tuple(call) for call in row.get('public_calls', [])]; visited = set()
        while pending:
            key = pending.pop()
            if key in visited: continue
            visited.add(key)
            if key in declarations: evidence[declarations[key]].add(row['name'])
            for body in functions.get(key, []):
                body = re.sub(r'"(?:\\.|[^"\\])*"', lambda m: ' ' * len(m[0]), body)
                for call in re.finditer(r'\b(?:(\w+)\.)?(\w+)\s*\(', body):
                    pending.append((call[1] or key[0], call[2]))
    required = sorted(owners)
    return {'scope': 'all external(c) aliases declared by the selected public modules',
            'evidence_basis': 'dedicated direct external(c) calls with independent Native/VM output and effect assertions; wrapper reachability recorded separately',
            'required': required, 'count': len(required),
            'direct_paired_alias_count': sum(bool(value) for value in direct_evidence.values()),
            'approved_system32_catalog': approved_metadata,
            'approved_system32_aliases': {alias: approved[alias] for alias in required if alias in approved},
            'unsupported': sorted(set(required) - supported),
            'unexercised': [alias for alias in required if not direct_evidence[alias]],
            'aliases': {alias: {'module': owners[alias], 'explicit_bridge': alias in supported,
                               'passing_direct_native_vm_cases': sorted(direct_evidence[alias]),
                               'passing_native_vm_cases': sorted(evidence[alias])} for alias in required}}


def direct_abi_declaration(alias, modules):
    """Use the shipped ABI signature without importing private wrapper names."""
    for source in modules.values():
        match = re.search(r'external\s*\(\s*c\s*,\s*"'+re.escape(alias)+r'"\s*\)[^;]+;', source)
        if match:
            # The first parenthesis belongs to external, not the function name.
            declaration = re.sub(r'\b(\w+)\s*\(', 'abi_probe(', match[0][match[0].index(')')+1:], count=1)
            declaration = match[0][:match[0].index(')')+1]+declaration
            declaration = re.sub(r'(?<![\w.])Bytes\b', 'memory.Bytes', declaration)
            declaration = re.sub(r'(?<![\w.])File\b', 'file.File', declaration)
            return declaration+'\n'
    raise ValueError('ABI declaration not found: '+alias)


def direct_runtime_aliases(declarations, body):
    # These probes contain exactly one external declaration and an explicit call
    # in the checked body. Helpers and wrapper-call inference cannot count.
    if not re.search(r'\babi_probe\s*\(', body): return []
    return re.findall(r'external\s*\(\s*c\s*,\s*"([^"]+)"\s*\)', declarations)


def direct_hosted_abi_cases():
    """One direct ABI call per alias, paired with a native independent oracle."""
    probes = {}
    def add(alias, body, stdout, stderr='', effects=None):
        probes[alias] = (body, stdout, stderr, effects or {})
    for suffix, value, expected in [('text','"direct 🙂"','direct 🙂'),
            ('i64','cast(i64,-9223372036854775807)','-9223372036854775807'),
            ('u64','~cast(u64,0)','18446744073709551615'),
            ('bool','true','true')]:
        add('oc_io_print_'+suffix, f'abi_probe({value});', expected)
    add('oc_io_println_text','abi_probe("direct 🙂");','direct 🙂\n')
    add('oc_io_error_text','abi_probe("direct error 🙂");','','direct error 🙂')
    add('oc_memory_allocate','''unsafe {usize alignment=1; while alignment<=4096 {
ptr byte data=abi_probe(8,alignment); if data==null {return;}
usize address=memory.load_usize(reinterpret(ptr byte,&data));
io.print(address%alignment==0); *data=cast(byte,65); io.print(" "); io.println(text.from_utf8(data,1));
memory.Bytes owned=memory.Bytes{own data=data,length=8}; memory.bytes_destroy(owned);
ptr byte legacy=abi_probe(0,alignment); if legacy==null {return;} memory.free(legacy);
alignment=alignment*4;}}''','true A\n'*7)
    add('oc_memory_release','''unsafe {ptr byte data=memory.alloc(8); abi_probe(data); io.println("released");}''','released\n')
    for operation in ('copy','move','clear'):
        call = 'abi_probe(bytes.data,4);' if operation=='clear' else (
            'abi_probe(bytes.data+1,bytes.data,3);' if operation=='move' else 'abi_probe(bytes.data+2,bytes.data,2);')
        expected = '0 0' if operation=='clear' else ('65 67' if operation=='move' else '66 66')
        add('oc_memory_'+operation, '''memory.Bytes bytes; status a=memory.allocate(4,out bytes); if !a.ok {return;}
unsafe {text.copy_utf8_unchecked(bytes.data,"ABCD"); '''+call+'''
io.print(cast(u8,*(bytes.data+1))); io.print(" "); io.print(cast(u8,*(bytes.data+3))); io.println("");}
memory.bytes_destroy(bytes);''', expected+'\n')
    add('oc_path_is_absolute','io.print(abi_probe("C:/世界")); io.print(" "); io.print(abi_probe("C:relative")); io.println("");','true false\n')
    add('oc_path_join','''memory.Bytes bytes; status got=abi_probe("ignored","C:/世界",out bytes); if !got.ok {return;}
text value; status decoded=text.decode_utf8(bytes,out value); if !decoded.ok {return;}
memory.bytes_destroy(bytes); io.println(value);''','C:/世界\n')
    add('oc_process_argument_count','io.print(abi_probe()); io.println("");','2\n')
    add('oc_process_argument','io.println(abi_probe(1,0));','🙂\n')
    for suffix in ('current_directory','executable_directory','executable_path'):
        add('oc_process_'+suffix,'io.print(path.is_absolute(abi_probe())); io.println("");','true\n')
    add('oc_process_run','''i32 code; text output; status got=abi_probe("cmd /d /c echo direct-child",out code,out output);
if !got.ok {return;} io.print(code); io.print(" "); io.print(output);''','0 direct-child\n')
    add('oc_text_scalar_length','io.print(abi_probe("A🙂世",0)); io.println("");','3\n')
    add('oc_text_byte_length','io.print(abi_probe("A🙂世")); io.println("");','8\n')
    for suffix, kind, expected in [('scalar_at','u32','128578'),('byte_at','u8','240')]:
        add('oc_text_'+suffix,kind+''' value; status got=abi_probe("A🙂世",1,out value);
if !got.ok {return;} io.print(value); io.println("");''',expected+'\n')
    add('oc_text_equal','io.print(abi_probe("🙂","🙂")); io.print(" "); io.print(abi_probe("🙂","世")); io.println("");','true false\n')
    add('oc_text_compare','io.print(abi_probe("a","b")); io.print(" "); io.print(abi_probe("b","a")); io.println("");','-1 1\n')
    for suffix, call, size, expected in [('copy_utf8_unchecked','abi_probe(bytes.data,"A🙂");',5,'A🙂'),
            ('copy_utf8_slice_unchecked','abi_probe(bytes.data,"A🙂Z",1,4);',4,'🙂')]:
        add('oc_text_'+suffix, f'''memory.Bytes bytes; status got=memory.allocate({size},out bytes); if !got.ok {{return;}}
unsafe {{{call} io.println(text.from_utf8(bytes.data,{size}));}} memory.bytes_destroy(bytes);''',expected+'\n')
    add('oc_text_from_utf8_view','''memory.Bytes bytes; status got=text.encode_utf8("view 🙂",out bytes); if !got.ok {return;}
unsafe {io.println(abi_probe(bytes.data,bytes.length));} memory.bytes_destroy(bytes);''','view 🙂\n')
    add('oc_text_from_owned_bytes','''memory.Bytes bytes; status got=text.encode_utf8("owned 🙂",out bytes); if !got.ok {return;}
text value; status decoded=abi_probe(bytes,out value); if !decoded.ok {return;}
memory.bytes_destroy(bytes); io.println(value);''','owned 🙂\n')
    add('oc_text_to_utf8','''memory.Bytes bytes; status got=abi_probe("encoded 🙂",out bytes); if !got.ok {return;}
unsafe {io.println(text.from_utf8(bytes.data,bytes.length));} memory.bytes_destroy(bytes);''','encoded 🙂\n')
    effect={'direct.txt':'direct 🙂'.encode()}
    setup='status written=file.write_text("direct.txt","direct 🙂"); if !written.ok {return;}\n'
    opened='file.File handle; status opened=file.open_read("direct.txt",out handle); if !opened.ok {return;}\n'
    add('oc_file_open_read',setup+'''file.File handle; status got=abi_probe("direct.txt",out handle);
if !got.ok {return;} io.print(handle.open); io.println(""); file.close(handle);''','true\n',effects=effect)
    add('oc_file_open_write','''file.File handle; status got=abi_probe("direct.txt",true,out handle); if !got.ok {return;}
status written=file.write_all(handle,"direct 🙂"); io.print(written.ok); io.println(""); file.close(handle);''','true\n',effects=effect)
    add('oc_file_read_all',setup+opened+'''memory.Bytes bytes; status got=abi_probe(handle,out bytes); file.close(handle); if !got.ok {return;}
unsafe {io.println(text.from_utf8(bytes.data,bytes.length));} memory.bytes_destroy(bytes);''','direct 🙂\n',effects=effect)
    add('oc_file_read_bytes',setup+'''memory.Bytes bytes; status got=abi_probe("direct.txt",out bytes); if !got.ok {return;}
unsafe {io.println(text.from_utf8(bytes.data,bytes.length));} memory.bytes_destroy(bytes);''','direct 🙂\n',effects=effect)
    add('oc_file_read_bytes_raw',setup+'''ptr byte data; usize length;
unsafe {status got=abi_probe("direct.txt",out data,out length); if !got.ok {return;}
io.println(text.from_utf8(data,length)); memory.free(data);}''','direct 🙂\n',effects=effect)
    write_open='file.File handle; status opened=file.open_write("direct.txt",true,out handle); if !opened.ok {return;}\n'
    add('oc_file_write_all',write_open+'''status got=abi_probe(handle,"direct 🙂"); file.close(handle);
io.print(got.ok); io.println("");''','true\n',effects=effect)
    add('oc_file_flush',write_open+'''status written=file.write_all(handle,"direct 🙂"); if !written.ok {return;}
status got=abi_probe(handle); file.close(handle); io.print(got.ok); io.println("");''','true\n',effects=effect)
    add('oc_file_close',write_open+'''status written=file.write_all(handle,"direct 🙂"); if !written.ok {return;}
abi_probe(handle); text value; status got=file.read_text("direct.txt",out value); if !got.ok {return;} io.println(value);''','direct 🙂\n',effects=effect)
    add('oc_file_write_bytes','''memory.Bytes bytes; status encoded=text.encode_utf8("direct 🙂",out bytes); if !encoded.ok {return;}
unsafe {status got=abi_probe("direct.txt",bytes.data,bytes.length); io.print(got.ok); io.println("");}
memory.bytes_destroy(bytes);''','true\n',effects=effect)
    modules={m:(ROOT/f'standard_library/system.{m}/source/{m}.p').read_text(encoding='utf-8')
             for m in ('file','memory','path','process','text','io')}
    add('oc_text_concat','io.println(abi_probe("A","🙂"));','A🙂\n')
    add('oc_text_trim','io.println(abi_probe(" A🙂 "));','A🙂\n')
    add('oc_text_slice','text value; status selected=abi_probe("A🙂B",1,2,out value); if !selected.ok {return;} io.println(value);','🙂\n')
    from sh37_abi_cases import cases as windows_cases
    return [('abi-'+alias,direct_abi_declaration(alias,modules),*probes[alias]) for alias in sorted(probes)] + windows_cases(modules)


def cases():
    # Each row has an independent expected value, so matching failures cannot
    # produce a parity pass. Helpers are ordinary user source declarations.
    normalization = [("", "."), (".", "."), ("alpha/../beta", "beta"),
        ("../../alpha", "../../alpha"), ("alpha/../../beta", "../beta"),
        ("alpha\\./beta\\..\\世界", "alpha/世界"), ("🙂/../世界/.", "世界"),
        ("/", "/"), ("/../alpha/../../", "/"),
        ("C:/alpha/../beta", "C:/beta"), ("C:alpha/../beta", "C:beta"), ("C:", "C:."),
        ("//server/share/../alpha", "//server/share/alpha"),
        ("//server/share/alpha/../../", "//server/share"),
        ("\\\\server\\share\\alpha\\..\\🙂", "//server/share/🙂")]
    joins = [("ignored", "/", "/"), ("ignored", "\\", "\\"),
        ("ignored", "//server/share/世界", "//server/share/世界"),
        ("ignored", "\\\\server\\share\\🙂", "\\\\server\\share\\🙂"),
        ("ignored", "C:/世界", "C:/世界"), ("ignored", "z:\\🙂", "z:\\🙂"),
        ("base", "C:relative", "base/C:relative"), ("base", "1:/relative", "base/1:/relative"),
        ("base", "", "base/"), ("base/", "relative", "base/relative"),
        ("base\\", "relative", "base\\relative"), ("", "relative", "relative")]
    return [
        ("io-overloads", "", '''io.print(cast(i8,-8)); io.print(" "); io.print(cast(i16,-16)); io.print(" ");
io.print(cast(i32,-32)); io.print(" "); io.print(cast(i64,-64)); io.print(" ");
io.print(cast(u8,8)); io.print(" "); io.print(cast(u16,16)); io.print(" ");
io.print(cast(u32,32)); io.print(" "); io.print(cast(u64,64)); io.print(" ");
io.print(cast(isize,-1)); io.print(" "); io.print(cast(usize,1)); io.print(" ");
io.print(true); io.println(" 🙂"); io.error("hosted-stderr🙂\\n");''',
         "-8 -16 -32 -64 8 16 32 64 -1 1 true 🙂\n", "hosted-stderr🙂\n", {}),
        ("text-scalars", "", '''io.print(text.length("A🙂世")); io.print(" "); io.print(text.byte_length("A🙂世"));
u32 scalar; status got=text.scalar_at("A🙂世",1,out scalar); if !got.ok {return;} io.print(" "); io.print(got.ok); io.print(" "); io.print(scalar);
u8 octet; status byte_result=text.byte_at("A🙂世",1,out octet); if !byte_result.ok {return;} io.print(" "); io.print(byte_result.ok); io.print(" "); io.print(octet); io.println("");''',
         "3 8 true 128578 true 240\n", "", {}),
        ("text-range-errors", "", '''u32 scalar; u8 octet;
status a=text.scalar_at("🙂",1,out scalar); status b=text.byte_at("a",1,out octet);
io.print(a.code); io.print(" "); io.print(b.code); io.println("");''',
         "-4 -4\n", "", {}),
        ("text-compare", "", '''io.print(text.equal("🙂","🙂")); io.print(" "); io.print(text.equal("a","b"));
io.print(" "); io.print(text.compare("a","b")); io.print(" "); io.print(text.compare("b","a"));
io.print(" "); io.print(text.compare("a","a")); io.println("");''', "true false -1 1 0\n", "", {}),
        ("text-utf8-ownership", "", '''memory.Bytes bytes; status encoded=text.encode_utf8("Україна 世界 🙂",out bytes); if !encoded.ok {return;}
text decoded; status result=text.decode_utf8(bytes,out decoded); if !result.ok {memory.bytes_destroy(bytes); return;} memory.bytes_destroy(bytes);
io.print(encoded.ok); io.print(" "); io.print(result.ok); io.print(" "); io.println(decoded);''',
         "true true Україна 世界 🙂\n", "", {}),
        ("text-empty", "", '''memory.Bytes bytes; status encoded=text.encode_utf8("",out bytes); if !encoded.ok {return;}
text decoded; status result=text.decode_utf8(bytes,out decoded); if !result.ok {memory.bytes_destroy(bytes); return;} io.print(encoded.ok); io.print(" "); io.print(result.ok);
io.print(" "); io.print(bytes.length); io.print(" "); io.print(text.length(decoded)); io.println(""); memory.bytes_destroy(bytes);''',
         "true true 0 0\n", "", {}),
        ("text-invalid-utf8", "", '''memory.Bytes bytes; status allocated=memory.allocate(2,out bytes); if !allocated.ok {return;}
unsafe { *bytes.data=cast(byte,192); *(bytes.data+1)=cast(byte,175); }
text decoded; status result=text.decode_utf8(bytes,out decoded);
io.print(result.code); io.println(""); memory.bytes_destroy(bytes);''', "-3\n", "", {}),
        ("text-scalar-invalid-suffix", "", '''memory.Bytes bytes; status allocated=memory.allocate(2,out bytes); if !allocated.ok {return;}
unsafe { *bytes.data=cast(byte,65); *(bytes.data+1)=cast(byte,192);
text malformed=text.from_utf8(bytes.data,bytes.length); u32 scalar; status got=text.scalar_at(malformed,0,out scalar);
io.print(got.code); io.println(""); } memory.bytes_destroy(bytes);''', "-3\n", "", {}),
        ("text-raw-slice-copy", "", '''memory.Bytes bytes; status allocated=memory.allocate(4,out bytes); if !allocated.ok {return;}
unsafe {text.copy_utf8_slice_unchecked(bytes.data,"A🙂Z",1,4); io.println(text.from_utf8(bytes.data,4));}
memory.bytes_destroy(bytes);''', "🙂\n", "", {}),
        ("text-legacy-slice-concat", "", '''text part; status sliced=text.slice("abc",1,2,out part); if !sliced.ok {return;}
io.println(text.concat(part,"!"));''', "b!\n", "", {}),
        ("memory-copy-move-clear", "", '''memory.Bytes source; memory.Bytes destination;
status a=memory.allocate(4,out source); if !a.ok {return;} status b=memory.allocate(4,out destination); if !b.ok {memory.bytes_destroy(source);return;}
unsafe { text.copy_utf8_unchecked(source.data,"ABCD"); }
memory.copy(destination,source,4); unsafe {io.println(text.from_utf8(destination.data,4));}
memory.clear(destination); unsafe {io.print(*destination.data==cast(byte,0));} io.print(" ");
memory.move(destination,source,4); unsafe {io.println(text.from_utf8(destination.data,4));}
memory.bytes_destroy(source); memory.bytes_destroy(destination);''', "ABCD\ntrue ABCD\n", "", {}),
        ("memory-count-guard", "", '''memory.Bytes source; memory.Bytes destination;
status a=memory.allocate(1,out source); if !a.ok {return;} status b=memory.allocate(1,out destination); if !b.ok {memory.bytes_destroy(source);return;}
unsafe { *source.data=cast(byte,65); *destination.data=cast(byte,66); }
memory.copy(destination,source,2); memory.move(destination,source,2);
unsafe {io.println(text.from_utf8(destination.data,1));} memory.bytes_destroy(source); memory.bytes_destroy(destination);''', "B\n", "", {}),
        ("memory-legacy-raw-words", "", '''unsafe {ptr byte data=memory.alloc(8); scope memory.free(data);
memory.store_usize(data,1234567); io.print(memory.load_usize(data)); io.println("");}''', "1234567\n", "", {}),
        ("path-owned-join", "", '''memory.Bytes bytes; status joined=path.join("alpha","beta",out bytes); if !joined.ok {return;}
text decoded; status got=text.decode_utf8(bytes,out decoded); if !got.ok {memory.bytes_destroy(bytes);return;} memory.bytes_destroy(bytes);
io.print(joined.ok); io.print(" "); io.print(got.ok); io.print(" "); io.println(decoded);''', "true true alpha/beta\n", "", {}),
        ("path-absolute", "", '''io.print(path.is_absolute("C:/alpha")); io.print(" "); io.print(path.is_absolute("/alpha"));
io.print(" "); io.print(path.is_absolute("alpha/beta")); io.println("");''', "true true false\n", "", {}),
        ("path-drive-relative", "", '''io.print(path.is_absolute("C:alpha")); io.print(" "); io.print(path.is_absolute("1:/alpha"));
io.print(" "); io.print(path.is_absolute("z:/alpha")); io.print(" "); io.print(path.is_absolute("")); io.println("");''',
         "false false true false\n", "", {}),
        ("path-normalize", "", "\n".join("io.println(path.normalize("+json.dumps(value,ensure_ascii=False)+"));" for value,expected in normalization),
         "".join(expected+"\n" for value,expected in normalization), "", {}),
        ("path-normalize-idempotent", "", "\n".join("io.print(text.equal(path.normalize(path.normalize("+json.dumps(value,ensure_ascii=False)+")),"+json.dumps(expected,ensure_ascii=False)+")); io.println(\"\");" for value,expected in normalization),
         "true\n"*len(normalization), "", {}),
        ("path-normalize-long-owned", "", 'text first=path.normalize('+json.dumps('segment/'*80+'../世界/./🙂',ensure_ascii=False)+');\n'
         'text second=path.normalize("C:/other/../value"); io.println(first); io.println(second);',
         'segment/'*79+'世界/🙂\nC:/value\n', "", {}),
        ("path-join-empty-rooted", "", '''memory.Bytes a; status sa=path.join("","",out a); if !sa.ok {return;}
text va; status da=text.decode_utf8(a,out va); if !da.ok {memory.bytes_destroy(a);return;} memory.bytes_destroy(a);
memory.Bytes b; status sb=path.join("ignored","/世界/🙂",out b); if !sb.ok {return;}
text vb; status db=text.decode_utf8(b,out vb); if !db.ok {memory.bytes_destroy(b);return;} memory.bytes_destroy(b);
io.print(text.byte_length(va)); io.print(" "); io.println(vb);''', "0 /世界/🙂\n", "", {}),
        ("path-join-roots-relative", '''void show_join(text left,text right){memory.Bytes bytes;
status joined=path.join(left,right,out bytes); if !joined.ok {return;}
text value; status decoded=text.decode_utf8(bytes,out value); if !decoded.ok {memory.bytes_destroy(bytes);return;}
memory.bytes_destroy(bytes); io.println(value);}\n''',
         "\n".join("show_join("+json.dumps(left,ensure_ascii=False)+","+json.dumps(right,ensure_ascii=False)+");" for left,right,_ in joins),
         "".join(expected+"\n" for _,_,expected in joins), "", {}),
        ("process-arguments", "", '''io.print(process.argument_count()); io.print(" "); io.print(process.argument(0));
io.print(" "); io.println(process.argument(1));''', "2 alpha 🙂\n", "", {}),
        ("process-paths", "", '''io.print(path.is_absolute(process.current_directory())); io.print(" ");
io.print(path.is_absolute(process.executable_directory())); io.print(" "); io.print(text.byte_length(process.executable_path())>0); io.println("");''', "true true true\n", "", {}),
        ("process-run", "", '''i32 code; text output;
status ran=process.run("cmd /d /c echo hosted-child",out code,out output); if !ran.ok {return;}
io.print(ran.ok); io.print(" "); io.print(code); io.print(" "); io.print(output);''', "true 0 hosted-child\n", "", {}),
        ("process-child-exit", "", '''i32 code; text output;
status ran=process.run("cmd /d /c exit 7",out code,out output); if !ran.ok {return;}
io.print(ran.ok); io.print(" "); io.print(code); io.print(" "); io.print(text.byte_length(output)); io.println("");''', "true 7 0\n", "", {}),
        ("file-text-unicode", "", '''status written=file.write_text("roundtrip🙂.txt","file Україна 🙂");
text value; status loaded=file.read_text("roundtrip🙂.txt",out value); if !loaded.ok {return;}
io.print(written.ok); io.print(" "); io.print(loaded.ok); io.print(" "); io.println(value);''', "true true file Україна 🙂\n", "", {"roundtrip🙂.txt":"file Україна 🙂".encode()}),
        ("file-empty", "", '''status written=file.write_text("empty.txt",""); memory.Bytes bytes;
status loaded=file.read_bytes("empty.txt",out bytes); if !loaded.ok {return;}
text value; status decoded=text.decode_utf8(bytes,out value); if !decoded.ok {memory.bytes_destroy(bytes);return;}
io.print(written.ok); io.print(" "); io.print(bytes.length); io.print(" "); io.print(text.byte_length(value)); io.println(""); memory.bytes_destroy(bytes);''',
         "true 0 0\n", "", {"empty.txt":b""}),
        ("file-handle-append", "", '''file.File handle; status opened=file.open_write("append.txt",true,out handle); if !opened.ok {return;}
status written=file.write_all(handle,"first"); status flushed=file.flush(handle); file.close(handle);
file.File append; status again=file.open_write("append.txt",false,out append); if !again.ok {return;}
status appended=file.write_all(append,"🙂"); file.close(append);
file.File input; status read_open=file.open_read("append.txt",out input); if !read_open.ok {return;} memory.Bytes bytes;
status read=file.read_all(input,out bytes); file.close(input); if !read.ok {return;} text value; status decoded=text.decode_utf8(bytes,out value); if !decoded.ok {memory.bytes_destroy(bytes); return;}
memory.bytes_destroy(bytes); io.print(opened.ok && written.ok && flushed.ok && again.ok && appended.ok && read_open.ok && read.ok && decoded.ok);
io.print(" "); io.println(value);''', "true first🙂\n", "", {"append.txt":"first🙂".encode()}),
        ("file-raw-owned-bytes", "", '''memory.Bytes source; status encoded=text.encode_utf8("raw🙂",out source); if !encoded.ok {return;}
unsafe {status written=file.write_bytes("raw.bin",source.data,source.length); io.print(written.ok);}
memory.bytes_destroy(source); memory.Bytes loaded; status read=file.read_bytes("raw.bin",out loaded); if !read.ok {return;}
text decoded; status decoded_status=text.decode_utf8(loaded,out decoded); if !decoded_status.ok {memory.bytes_destroy(loaded);return;} memory.bytes_destroy(loaded);
io.print(" "); io.print(read.ok); io.print(" "); io.println(decoded);
ptr byte data; usize length; unsafe {status raw=file.read_bytes_raw("raw.bin",out data,out length); if !raw.ok {return;}
memory.Bytes owned=memory.Bytes{own data=data,length=length}; io.print(raw.ok); io.print(" "); io.print(length); io.println(""); memory.bytes_destroy(owned);}''',
         "true true raw🙂\ntrue 7\n", "", {"raw.bin":"raw🙂".encode()}),
        ("file-missing-errors", "", '''text value; status got=file.read_text("absent.txt",out value);
io.print(got.code); io.println("");
file.File handle; status opened=file.open_read("absent.txt",out handle); io.print(opened.code); io.println("");''', "-9\n-9\n", "", {}),
        ("file-invalid-utf8", "", '''memory.Bytes bytes; status allocated=memory.allocate(2,out bytes); if !allocated.ok {return;}
unsafe {*bytes.data=cast(byte,192); *(bytes.data+1)=cast(byte,175); status written=file.write_bytes("invalid.bin",bytes.data,2);}
memory.bytes_destroy(bytes); text value; status got=file.read_text("invalid.bin",out value);
io.print(got.code); io.println("");''', "-3\n", "", {"invalid.bin":b"\xc0\xaf"}),
        ("file-binary-nul-roundtrip", "", '''memory.Bytes bytes; status allocated=memory.allocate(4,out bytes); if !allocated.ok {return;}
unsafe {*bytes.data=cast(byte,65); *(bytes.data+1)=cast(byte,0); *(bytes.data+2)=cast(byte,255); *(bytes.data+3)=cast(byte,90);
status written=file.write_bytes("binary.bin",bytes.data,bytes.length); io.print(written.ok);} memory.bytes_destroy(bytes);
file.File handle; status opened=file.open_read("binary.bin",out handle); if !opened.ok {return;}
memory.Bytes loaded; status got=file.read_all(handle,out loaded); file.close(handle); if !got.ok {return;}
io.print(" "); io.print(loaded.length); unsafe {io.print(" "); io.print(cast(u8,*(loaded.data+1))); io.print(" "); io.print(cast(u8,*(loaded.data+2)));}
memory.bytes_destroy(loaded); io.println("");''', "true 4 0 255\n", "", {"binary.bin":b"A\x00\xffZ"}),
        ("scope-public-resource-cleanup", '''void scoped(){ memory.Bytes bytes; status got=text.encode_utf8("scope🙂",out bytes); if !got.ok {return;}
scope memory.bytes_destroy(bytes); file.File handle; status opened=file.open_write("scope.txt",true,out handle); if !opened.ok {return;}
scope file.close(handle); status written=file.write_all(handle,"scoped🙂"); }\n''',
         '''scoped(); scoped(); text value; status got=file.read_text("scope.txt",out value); if !got.ok {return;} io.print(got.ok); io.print(" "); io.println(value);''',
         "true scoped🙂\n", "", {"scope.txt":"scoped🙂".encode()}),
    ]


def normalized(data):
    return data.decode("utf-8", "replace").replace("\r\n", "\n")


def execute(argv, cwd, folder, prefix):
    try:
        result = subprocess.run([str(x) for x in argv], cwd=cwd, capture_output=True, timeout=30)
        (folder/f"{prefix}.stdout").write_bytes(result.stdout)
        (folder/f"{prefix}.stderr").write_bytes(result.stderr)
        return {"exit": result.returncode, "stdout": normalized(result.stdout), "stderr": normalized(result.stderr)}
    except (OSError, subprocess.TimeoutExpired) as error:
        return {"exit": None, "stdout": "", "stderr": str(error)}


def effects(directory):
    return {p.relative_to(directory).as_posix():p.read_bytes() for p in directory.rglob("*") if p.is_file()}


def cross_cell_check(compiler,output):
    folder=output/"cross-cell-ownership-rollback-reset";folder.mkdir()
    cells='''memory.Bytes retained; status allocated=text.encode_utf8("persistent 🙂",out retained);
if allocated.ok {text loaded; status got=text.decode_utf8(retained,out loaded); if got.ok {io.println(loaded);}}
i32 rejected=true;
if allocated.ok {text loaded; status got=text.decode_utf8(retained,out loaded); if got.ok {io.println(loaded);}}
if allocated.ok {memory.bytes_destroy(retained);}
:reset
file.File held; status opened=file.open_write("retained.txt",true,out held);
if opened.ok {status written=file.write_all(held,"persisted 🙂"); status flushed=file.flush(held); io.print(written.ok && flushed.ok); io.println("");}
:reset
text loaded; status got=file.read_text("retained.txt",out loaded); if got.ok {io.println(loaded);}
:quit
'''
    (folder/"cells.txt").write_text(cells,encoding="utf-8")
    result=subprocess.run([str(compiler),"repl"],cwd=folder,input=cells.encode("utf-8"),capture_output=True,timeout=60)
    (folder/"vm.stdout").write_bytes(result.stdout);(folder/"vm.stderr").write_bytes(result.stderr)
    stdout=normalized(result.stdout);stderr=normalized(result.stderr)
    diagnostic=stderr.count("error[SH28-CHECK]")==1 and "SH28-RUNTIME" not in stderr and "SH28-CLEANUP" not in stderr
    passed=result.returncode==0 and stdout=="persistent 🙂\npersistent 🙂\ntrue\npersisted 🙂\n" and diagnostic
    data=folder/"retained.txt";passed=passed and data.exists() and data.read_bytes()=="persisted 🙂".encode("utf-8")
    row={"name":"cross-cell-ownership-rollback-reset","passed":passed,"public_calls":[],
         "vm":{"exit":result.returncode,"stdout":stdout,"stderr":stderr},"native_oracle":False,
         "scope":"VM owned Bytes retained over separate generations and rejected compile; explicit destroy; live public File at reset; reading after reset"}
    print(row["name"],"PASS" if passed else "FAIL",flush=True)
    return row


def public_hosted_checks(compiler: Path, output: Path):
    compiler = compiler.resolve(strict=True)
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    artifact = compiler.read_bytes()
    _approved, initial_catalog = approved_system32_catalog()
    report = {"schema":"openc.sh28.hosted.public-parity.v1", "status":"FAIL",
              "compiler":{"path":str(compiler), "bytes":len(artifact), "sha256":hashlib.sha256(artifact).hexdigest()},
              "scope":"the compiler's embedded public modules for both native and VM; paired outputs and effects",
              "completeness_scope":"all exported function entry points of system.file/memory/path/process/text/io",
              "module_overrides":False, "same_binary":True, "complete_hosted_api_coverage":False, "coverage_gaps":[], "cases":[]}
    public_sources = {}
    for module in ("file","memory","path","process","text","io"):
        source = ROOT/f"standard_library/system.{module}/source/{module}.p"
        content = source.read_bytes()
        public_sources[module] = {"reference_source_sha256":hashlib.sha256(content).hexdigest(),
            "source":f"@openc/standard_library/system.{module}/source/{module}.p",
            "exports":sorted(set(re.findall(r"\bexport\s+(?:unsafe\s+)?\w+\s+(\w+)\s*\(",content.decode("utf-8")))),
            "function_signatures":len(re.findall(r"\bexport\s+(?:unsafe\s+)?\w+\s+\w+\s*\(",content.decode("utf-8"))),
            "runtime_c_aliases":sorted(re.findall(r'external\(c,\s*"([^"]+)"',content.decode("utf-8")))}
    report["public_modules"] = public_sources
    report['approved_system32_catalog_source_sha256'] = initial_catalog['sha256']
    report["public_function_signature_count"]=sum(value["function_signatures"] for value in public_sources.values())
    report["abi_surface_inventory"]={
        "required_hosted_c_aliases":sorted(alias for value in public_sources.values() for alias in value["runtime_c_aliases"]),
        "bridge":"first-party explicit Hosted bridge; actual embedded wrapper bodies run as ordinary Core IR",
        "additional_required_legacy_builtins":["text.copy_utf8_slice_unchecked","text.from_utf8","text.slice","text.concat","memory.alloc","memory.free","memory.store_usize","memory.load_usize"],
        "outside_claimed_import_surface":["arbitrary third-party DLL exports", "floating/aggregate direct DLL ABI", "callbacks from native code into VM functions"],
        "scope":"Only public six-module exports and the listed legacy builtins are asserted here; the public friendly Windows import inventory is verified separately"}
    for name, declarations, body, stdout, stderr, expected_effects in cases()+direct_hosted_abi_cases():
        folder = output/name
        folder.mkdir()
        vm_cwd = folder/"vm-effects"; vm_cwd.mkdir()
        native_cwd = folder/"native-effects"; native_cwd.mkdir()
        script = folder/"entry.p"
        direct_windows = name.startswith('abi-') and not name.startswith('abi-oc_')
        function_prefix = 'unsafe ' if direct_windows else ''
        script_call = 'unsafe { hosted_case(); }' if direct_windows else 'hosted_case();'
        script.write_text(IMPORTS+declarations+"\n"+function_prefix+"void hosted_case(){\n"+body+"\n}\n"+script_call+"\n", encoding="utf-8")
        native = folder/"native.p"
        native.write_text(IMPORTS+declarations+"\n"+function_prefix+"void hosted_case(){\n"+body+"\n}\nunsafe i32 main(){hosted_case(); return 0;}\n", encoding="utf-8")
        manifest = folder/"openc.project.json"
        # Both modes read the supplied compiler's embedded library. Explicit
        # virtual modules make native Core execute the actual resource wrappers.
        native_modules={f"system.{module}":[f"@openc/standard_library/system.{module}/source/{module}.p"] for module in ("file","memory","path","process","text","io")}
        manifest.write_text(json.dumps({"name":name,"modules":{"app":["native.p"],**native_modules}}), encoding="utf-8")
        exe = folder/"native.exe"
        build = run_measured([str(compiler),"build",f"--project={manifest}",f"--output={exe}","--no-cache"],
            cwd=ROOT, sample_interval=.01, max_private_bytes=256*MIB, max_working_set_bytes=64*MIB,
            max_captured_output_bytes=4*MIB, timeout_seconds=180)
        (folder/"build.json").write_text(json.dumps(build,indent=2)+"\n", encoding="utf-8")
        # Script discovery must not see the native app manifest, since its entry
        # differs. Keep a separate script directory with its own app entry.
        script_dir=folder/"script"; script_dir.mkdir()
        script_copy=script_dir/"entry.p"; script_copy.write_bytes(script.read_bytes())
        (script_dir/"openc.project.json").write_text(json.dumps({"name":name,"modules":{"app":["entry.p"]}}), encoding="utf-8")
        vm = execute([compiler,"script",script_copy,"--","alpha","🙂"],vm_cwd,folder,"vm")
        native_result = execute([exe,"alpha","🙂"],native_cwd,folder,"native") if exe.exists() and build["exit_code"]==0 else None
        guarded = not any(build.get(k) for k in ("memory_limit_exceeded","timed_out","stdout_truncated","stderr_truncated"))
        vm_ok = vm == {"exit":0,"stdout":stdout,"stderr":stderr} and effects(vm_cwd)==expected_effects
        native_ok = native_result == {"exit":0,"stdout":stdout,"stderr":stderr} and effects(native_cwd)==expected_effects
        row = {"name":name,"passed":vm_ok and native_ok and guarded and build["exit_code"]==0,
               "vm_passed":vm_ok,"native_passed":native_ok,"build_exit":build["exit_code"],"build_guard_passed":guarded,
               "vm":vm,"native":native_result,"expected_stdout":stdout,"expected_stderr":stderr,
               "public_calls":sorted(set(re.findall(r"\b(file|memory|path|process|text|io)\.(\w+)\s*\(",declarations+body))),
               "direct_runtime_aliases":direct_runtime_aliases(declarations,body),
               "effects":{mode:{key:{"bytes":len(value),"sha256":hashlib.sha256(value).hexdigest()} for key,value in effects(directory).items()}
                          for mode,directory in (("vm",vm_cwd),("native",native_cwd))}}
        report["cases"].append(row)
        report["passed"] = sum(r["passed"] for r in report["cases"])
        report["total"] = len(report["cases"])
        print(f"{name}: VM {'PASS' if vm_ok else 'FAIL'}, native {'PASS' if native_ok else 'FAIL'}",flush=True)
        (output/"result.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    from verify_sh37_libraries import verify as verify_extensions
    extensions = verify_extensions(compiler, output/'sh37-public')
    for name in sorted({row['name'] for row in extensions['cases']}):
        observations = [row for row in extensions['cases'] if row['name'] == name]
        report['cases'].append({'name': 'sh37-'+name,
            'passed': len(observations) == 2 and all(row['status'] == 'PASS' for row in observations),
            'native_oracle': True, 'public_calls': observations[0]['public_calls'],
            'direct_runtime_aliases': [], 'evidence': observations})
    cross_cell=cross_cell_check(compiler,output);report["cases"].append(cross_cell)
    report["cross_cell_ownership_verified"]=cross_cell["passed"]
    report["passed"]=sum(row["passed"] for row in report["cases"]);report["total"]=len(report["cases"])
    report["coverage_gaps"] = [r["name"] for r in report["cases"] if not r["passed"]]
    exercised = {tuple(call) for row in report["cases"] if row["passed"] for call in row["public_calls"]}
    report["uncovered_public_exports"] = [f"system.{module}.{name}" for module, data in public_sources.items() for name in data["exports"] if (module,name) not in exercised]
    report["coverage_gaps"].extend(report["uncovered_public_exports"])
    abi = runtime_abi_inventory(
        {module: (ROOT/f"standard_library/system.{module}/source/{module}.p").read_text(encoding="utf-8") for module in public_sources},
        report["cases"], list((ROOT/"compiler/selfhost/source").glob("sh28_eval_hosted*.p")),
        expected_catalog_sha256=initial_catalog['sha256'])
    report["abi_surface_inventory"]["runtime_alias_coverage"] = abi
    report["coverage_gaps"].extend("unsupported-abi:"+name for name in abi["unsupported"])
    report["coverage_gaps"].extend("unexercised-abi:"+name for name in abi["unexercised"])
    report["same_binary"] = hashlib.sha256(compiler.read_bytes()).hexdigest() == report["compiler"]["sha256"]
    report["complete_hosted_api_coverage"] = not report["coverage_gaps"] and report["same_binary"]
    report["status"] = "PASS" if report["complete_hosted_api_coverage"] and len(artifact)<=12*MIB else "FAIL"
    (output/"result.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print(f"Hosted public parity: {report['status']} {report['passed']}/{report['total']}",flush=True)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = public_hosted_checks(args.compiler, args.output)
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
