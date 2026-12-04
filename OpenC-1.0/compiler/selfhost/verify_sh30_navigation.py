"""Check both SH-30 reading paths in a copied-alone candidate, reference first."""
from __future__ import annotations

import argparse
from contextlib import nullcontext
import json
from pathlib import Path
import sys

from sh28_offline import offline_copied_executable
from verify_sh29_reference import ROOT, Session, OwnedProcess, canonical_resources, reference_index, sha
from verify_sh29_gui import Windows
from verify_sh28_workbench_metrics import configure_utf8_output


def main():
    configure_utf8_output()
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--executable',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--root',type=Path,default=ROOT)
    p.add_argument('--offline',action='store_true')
    a=p.parse_args();session=None
    try:
        session=Session(a.executable,a.output,'navigation.json')
        report=session.report;report['schema']='openc.sh30.navigation.v1'
        report['foreground_activation_calls']=False;report['cursor_calls']=False
        report['local_startup']='minimized without activation'
        manifest_path=a.root/'docs/reference/sh29_manifest.json'
        _,resources=canonical_resources(a.root,manifest_path)
        index=reference_index(resources);primary=[r for r in index if r[3]!='alias']
        assert [r[0] for r in primary[:2]]==['reference','practical-guide']
        topics={r[0]:r for r in primary}
        def body(identifier):return resources[topics[identifier][2]].decode('utf-8').replace('\r\n','\n')
        isolation={'status':'NOT_REQUESTED','network_isolation_asserted':False,'cleanup_verified':False}
        with (offline_copied_executable(session.exe,session.output/'offline') if a.offline else nullcontext(isolation)) as isolation:
            report['offline']=isolation
            listing=session.command('reference-first-list',['docs','--list'])['stdout']
            ids=[line.split('\t',1)[0] for line in listing.splitlines() if '\t' in line]
            assert ids[:2]==['reference','practical-guide']
            for identifier in ('reference','practical-guide','foundations','engineering-practices'):
                result=session.command('reading-path-'+identifier,['docs',identifier])
                assert result['stdout']==body(identifier)
            assert 'File output;' in body('practical-guide')
            with OwnedProcess([session.exe,'docs','--gui'],session.cwd,session.env,session.output/'reader-process') as owner:
                native=Windows(owner)
                reader=native.wait(lambda:next(iter(native.find(True)),None),'owned default reference reader')['hwnd']
                page=native.control(reader,200);browser=native.control(reader,203)
                search=native.control(reader,202);related=native.control(reader,201)
                native.wait(lambda:native.text(page)==body('reference'),'Full Reference default page')
                assert native.user.GetWindowLongPtrW(page,-16)&0x800,'reader must be read-only'
                assert [v.split('  ',1)[0] for v in native.list_items(browser)[:2]]==['reference','practical-guide']
                links=native.list_items(related)
                destination=next(i for i,label in enumerate(links) if label.endswith('[practical-guide]'))
                native.message(related,390,destination)
                native.wait(lambda:native.text(page)==body('practical-guide'),'Full Reference link to Practical Guide')
                native.action(reader,101)
                native.wait(lambda:native.text(page)==body('reference'),'Back to Full Reference')
                native.action(reader,102)
                native.wait(lambda:native.text(page)==body('practical-guide'),'Forward to Practical Guide')
                for identifier in ('foundations','engineering-practices'):
                    native.set_text(search,identifier);native.action(reader,105)
                    native.wait(lambda:native.text(page)==body(identifier),identifier+' direct lookup')
                native.post(reader,16);assert owner.wait(5)==0
            report['reading_paths']={'default':'reference','second':'practical-guide',
                'canonical_pages_exact':True,'related_navigation':True,'history':True,'read_only':True,
                'shared_source_visible':True,'input':'owned messages; no activation/cursor API'}
        if a.offline:assert isolation['status']=='PASS' and isolation['cleanup_verified']
        assert sha(session.exe)==session.identity
        canonical_resources(a.root,manifest_path)
        report['status']='PASS';return 0
    except BaseException as error:
        if session is not None:session.report['error']=repr(error)
        print(str(error));return 1
    finally:
        if session is not None:
            if a.offline and (session.output/'offline/report.json').is_file():
                session.report['offline']=json.loads((session.output/'offline/report.json').read_text(encoding='utf-8'))
            session.report['copied_sha256_after']=sha(session.exe);session.save()


if __name__=='__main__':sys.exit(main())
