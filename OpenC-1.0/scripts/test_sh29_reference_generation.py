"""Read-only source checks and real generator drift probes in an isolated tree."""
from __future__ import annotations

import argparse
from contextlib import redirect_stdout,redirect_stderr
import hashlib
import io
import json
from pathlib import Path
import shutil
import sys
import tempfile
import re
from unittest.mock import patch
from urllib.parse import unquote

import generate_sh29_reference as generation

ROOT=Path(__file__).resolve().parents[1]


def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write_outputs(root,outputs):
    for relative,raw in outputs.items():
        target=root/relative;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)


def check(root):
    """Exercise the actual --check implementation with fixture-root injection."""
    actual=generation.generate;stdout=io.StringIO();stderr=io.StringIO()
    with patch.object(generation,'ROOT',root),patch.object(generation,'generate',lambda:actual(root)),\
         patch.object(sys,'argv',[str(Path(generation.__file__)),'--check']),redirect_stdout(stdout),redirect_stderr(stderr):
        code=generation.main()
    return {'exit_code':code,'stdout':stdout.getvalue(),'stderr':stderr.getvalue()}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,default=ROOT);parser.add_argument('--output',type=Path)
    args=parser.parse_args();root=args.root.resolve(strict=True)
    report={'schema':'openc.sh29.generation_regressions.v1','status':'FAIL','cases':[],
            'canonical_writes':False,'test_script_sha256':digest(__file__),'generator_sha256':digest(generation.__file__)}
    inputs=[]
    try:
        first=generation.generate(root);second=generation.generate(root)
        assert first==second,'Generation is nondeterministic'
        manifest=json.loads(first[generation.MANIFEST]);inputs=manifest['inputs']
        report['input_fingerprint']=hashlib.sha256(json.dumps(inputs,sort_keys=True,separators=(',',':')).encode()).hexdigest()
        for row in manifest['outputs']:
            assert (root/row['path']).read_bytes()==first[row['path']],('stale canonical output',row['path'])
        assert (root/generation.MANIFEST).read_bytes()==first[generation.MANIFEST]
        report['cases'].append({'name':'deterministic-current-generation','status':'PASS'})
        with tempfile.TemporaryDirectory(prefix='sh29-generation-negative-') as name:
            fixture=Path(name)/root.name;fixture.mkdir()
            for row in inputs:
                target=fixture/row['path'];target.parent.mkdir(parents=True,exist_ok=True)
                shutil.copyfile(root/row['path'],target)
            write_outputs(fixture,first)
            # Links without fragments are existence dependencies, so their
            # payloads need not appear in the content-input hash manifest.
            # Mirror their real targets too, including workspace-parent links.
            links=json.loads(first['docs/reference/sh29_links.json'])['local_links']
            for link in links:
                href=unquote(link['target'].strip().strip('<>')).split('#',1)[0]
                original=((root/link['source']).parent/href).resolve() if href else root/link['source']
                assert original.is_relative_to(root.parent)
                target=fixture.parent/original.relative_to(root.parent)
                if original.is_dir():target.mkdir(parents=True,exist_ok=True)
                else:
                    target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(original,target)
            report['isolated_baseline']=check(fixture)
            assert report['isolated_baseline']['exit_code']==0,'Isolated baseline does not pass'
            probes=[('api-declaration','standard_library/system.io/source/io.p',
                lambda raw:raw+b'\nexport i32 sh29_drift_probe(i32 value) { return value; }\n'),
                ('command-dispatch','compiler/selfhost/source/main_driver.p',
                lambda raw:raw+b'\nbool sh29_drift_probe(text option) { return option == "--sh29-drift-probe"; }\n'),
                ('example-source','docs/sh29_examples/hello/main.p',lambda raw:raw+b'\n// SH29 drift probe\n'),
                ('bundled-prose','docs/CAPABILITIES.md',lambda raw:raw+b'\nSH29 drift probe: this authored paragraph must change the offline page.\n')]
            def remove_contract_prose(raw):
                changed,count=re.subn(rb'(### Parameters\r?\n)(.*?)(?=### )',rb'\1\n',raw,count=1,flags=re.S)
                assert count==1 and changed!=raw
                assert b'<a id="system.io.print-text"></a>' in changed
                assert b'export void print(text value);' in changed
                return changed
            probes.append(('contract-prose-preserve-anchor-signature','standard_library/system.io/README.md',remove_contract_prose))
            def option_arity(raw):
                changed,count=re.subn(rb'(primary_argument\s*==\s*"--open"\s*\{\s*if\s+arguments\s*!=\s*)2',rb'\g<1>3',raw,count=1)
                assert count==1 and changed!=raw
                assert b'"--open"' in changed
                return changed
            probes.append(('existing-option-parser-drift','compiler/selfhost/source/main_driver.p',option_arity))
            def diagnostic(raw):
                document=json.loads(raw);row=document['rules'][0]
                row['default_severity']=next(value for value in document['severities'] if value!=row['default_severity'])
                return (json.dumps(document,ensure_ascii=False,indent=2)+'\n').encode('utf-8')
            probes.append(('diagnostic-metadata',generation.DIAGNOSTICS,diagnostic))
            def publication_drift(raw):
                document=json.loads(raw);old=document['asset']['sha256']
                document['asset']['sha256']=('0' if old[0]!='0' else '1')+old[1:]
                return (json.dumps(document,ensure_ascii=False,indent=2)+'\n').encode('utf-8')
            probes.append(('publication-record-drift','release/SH29_REFERENCE_PUBLICATION.json',publication_drift))
            for label,relative,mutation in probes:
                target=fixture/relative;before=target.read_bytes()
                row={'name':label,'status':'FAIL','input':relative};report['cases'].append(row)
                backups={}
                try:
                    target.write_bytes(mutation(before))
                    if label=='contract-prose-preserve-anchor-signature':
                        coverage=fixture/'docs/reference/HOSTED_CONTRACT_COVERAGE.json'
                        backups[coverage]=coverage.read_bytes();document=json.loads(backups[coverage])
                        text=target.read_text(encoding='utf-8')
                        anchors=list(re.finditer(r'<a\s+id=["\']([^"\']+)["\'][^>]*>\s*</a>',text))
                        at=next(i for i,anchor in enumerate(anchors) if anchor[1]=='system.io.print-text')
                        section=text[anchors[at].end():anchors[at+1].start()]
                        contract=next(item for item in document['entries'] if item['api_id']=='system.io.print-text')
                        contract['contract_sha256']=hashlib.sha256(section.encode()).hexdigest()
                        coverage.write_text(json.dumps(document,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
                        row['prose_digest_updated']=True
                    failure=check(fixture)
                    row['drift_check']=failure
                    assert failure['exit_code']==1,(label,'drift was silently accepted')
                    if label=='contract-prose-preserve-anchor-signature':
                        assert 'contract section' in failure['stderr'] or 'incomplete explanatory contract' in failure['stderr'],failure
                    if label=='publication-record-drift':
                        assert 'publication current block disagrees' in failure['stderr'],failure
                        try:generation.generate(fixture)
                        except ValueError as error:
                            assert 'publication current block disagrees' in str(error),str(error)
                            row['ordinary_regeneration_rejected']=True
                        else:raise AssertionError('ordinary regeneration accepted stale publication prose')
                    if label in ('api-declaration','command-dispatch','contract-prose-preserve-anchor-signature','existing-option-parser-drift','publication-record-drift'):
                        assert failure['stderr'].strip(),label
                    else:
                        changed=generation.generate(fixture);assert changed!=first
                        write_outputs(fixture,changed)
                        row['after_explicit_regeneration']=check(fixture)
                        assert row['after_explicit_regeneration']['exit_code']==0
                    row['status']='PASS'
                finally:
                    for path,raw in backups.items():path.write_bytes(raw)
                    target.write_bytes(before);write_outputs(fixture,first)
                assert check(fixture)['exit_code']==0,(label,'fixture did not recover')
            resource=fixture/'docs/reference/sh29/resources/index.tsv'
            original=resource.read_bytes()
            for label in ('missing-output','stale-output'):
                if label=='missing-output':resource.unlink()
                else:resource.write_bytes(original+b'changed\n')
                observation=check(fixture)
                assert observation['exit_code']==1,(label,observation)
                report['cases'].append({'name':label,'status':'PASS','drift_check':observation})
                resource.write_bytes(original)
            orphan=fixture/'docs/reference/sh29/resources/topics/sh29-orphan-probe.txt'
            orphan.parent.mkdir(parents=True,exist_ok=True);orphan.write_bytes(b'Not allowlisted\n')
            observation=check(fixture);assert observation['exit_code']==1,observation
            report['cases'].append({'name':'orphan-output','status':'PASS','drift_check':observation})
            orphan.unlink();assert check(fixture)['exit_code']==0
        report['status']='PASS'
    except BaseException as error:
        report['error']=repr(error)
    finally:
        # A concurrent edit invalidates this run; never claim it tested a
        # different input set merely because the fixture checks succeeded.
        changed=[row['path'] for row in inputs if not (root/row['path']).is_file() or digest(root/row['path'])!=row['sha256']]
        report['canonical_inputs_unchanged']=not changed
        if changed:report.update(status='FAIL',concurrent_input_changes=changed)
        if args.output:
            args.output.mkdir(parents=True,exist_ok=False)
            (args.output/'generation-tests.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
        print(json.dumps(report,ensure_ascii=True))
    return 0 if report['status']=='PASS' else 1


if __name__=='__main__':raise SystemExit(main())
