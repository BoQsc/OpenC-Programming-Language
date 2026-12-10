"""Compile unchanged CC0 PNG masters into bounded embedded BGRA resources."""
import argparse
import hashlib
import json
import sys
from pathlib import Path
from PIL import Image,ImageOps

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'compiler/selfhost'))
from sh28_generate_content import compress,decompress

def generate():
    prompts=json.loads((ROOT/'icons/design-v1/prompts.json').read_text(encoding='utf-8'))
    reference=json.loads((ROOT/'icons/reference-v1/prompts.json').read_text(encoding='utf-8'))
    prompts['assets'].extend(reference['assets'])
    rows=[]
    declarations=[]
    bounds_data=bytearray()
    for index,asset in enumerate(prompts['assets']):
        path=ROOT/asset['path']
        with Image.open(path) as master:
            if master.mode!='RGBA' or master.getextrema()[3][0]!=0:raise ValueError('Icon must have genuine transparency: '+str(path))
            scaled=ImageOps.contain(master,(48,48),Image.Resampling.LANCZOS)
            canvas=Image.new('RGBA',(48,48));canvas.alpha_composite(scaled,((48-scaled.width)//2,(48-scaled.height)//2))
        box=canvas.getchannel('A').point(lambda alpha:255 if alpha>=16 else 0).getbbox()
        if not box:raise ValueError('Empty icon: '+str(path))
        pixels=[bytes((blue*alpha//255,green*alpha//255,red*alpha//255,alpha)) for red,green,blue,alpha in canvas.get_flattened_data()]
        packed=compress(b''.join(pixels))
        if decompress(packed,9216)!=b''.join(pixels):raise ValueError('Icon codec round-trip failed: '+str(path))
        declarations.append('    if icon=='+str(index)+' { return "'+packed.hex()+'"; }')
        bounds_data.extend((box[0],box[1],box[2]-box[0],box[3]-box[1]))
        rows.append({'index':index,'name':asset['name'],'source':asset['path'],'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
                     'source_bytes':path.stat().st_size,'bounds':box,'packed_bytes':len(packed),'pixel_sha256':hashlib.sha256(b''.join(pixels)).hexdigest()})
    units={}
    dispatch=['usize sh31_icon_count() { return '+str(len(prompts['assets']))+'; }','text sh31_icon_data(usize icon) {']
    for first in range(0,len(declarations),20):
        group=first//20
        name='sh31_icon_data_'+str(group)
        content='\n'.join(['text '+name+'(usize icon) {']+declarations[first:first+20]+['    return "";','}'])+'\n'
        if len(content.encode())>131072:raise ValueError('Embedded icon source exceeds the compiler cache unit bound')
        units[ROOT/('compiler/selfhost/source/'+name+'.p')]=content.encode()
        dispatch.append('    if icon<'+str(first+20)+' {return '+name+'(icon);}')
    dispatch.extend(['    return "";','}'])
    bounds=['unsafe usize sh31_icon_bound(usize icon,usize field) {',
            '    if icon>=sh31_icon_count() || field>=4 {return 0;}',
            '    return sh31_octet("'+bounds_data.hex()+'",icon*8+field*2);','}']
    names=['text sh31_icon_name(usize icon) {']+['    if icon=='+str(row['index'])+' {return "'+row['name']+'";}' for row in rows]+['    return "";','}']
    source='\n'.join(dispatch+bounds+names)+'\n'
    manifest={'schema':'openc.ui.embedded-icons.v1','license':'CC0-1.0','size':[48,48],'format':'lzss-128-v1 premultiplied-bgra8; hex','icons':rows,'packed_bytes':sum(row['packed_bytes'] for row in rows)}
    reference_manifest=dict(manifest,icons=[row for row in rows if row['name'].startswith('ref-')])
    reference_manifest['packed_bytes']=sum(row['packed_bytes'] for row in reference_manifest['icons'])
    project_path=ROOT/'compiler/selfhost/openc.project.json'
    project=json.loads(project_path.read_text(encoding='utf-8'))
    members=project['modules']['openc.selfhost.main']
    retained=[name for name in members if not name.startswith('source/sh31_icon_data_')]
    insertion=retained.index('source/sh31_icon_data.p')+1
    resources=['source/'+path.name for path in units]
    project['modules']['openc.selfhost.main']=retained[:insertion]+resources+retained[insertion:]
    units.update({ROOT/'compiler/selfhost/source/sh31_icon_data.p':source.encode(),ROOT/'icons/design-v1/manifest.json':(json.dumps(manifest,indent=2)+'\n').encode(),ROOT/'icons/reference-v1/manifest.json':(json.dumps(reference_manifest,indent=2)+'\n').encode(),project_path:(json.dumps(project,indent=2)+'\n').encode()})
    return units

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');arguments=parser.parse_args()
    artifacts=generate()
    for path,content in artifacts.items():
        if arguments.check:
            if not path.is_file() or path.read_bytes()!=content:raise ValueError('Stale generated icon resource: '+str(path))
        else:path.write_bytes(content)
    manifest=json.loads(artifacts[ROOT/'icons/design-v1/manifest.json'])
    print(json.dumps({'status':'PASS','mode':'check' if arguments.check else 'generate','icons':len(manifest['icons'])}))

if __name__=='__main__':main()
