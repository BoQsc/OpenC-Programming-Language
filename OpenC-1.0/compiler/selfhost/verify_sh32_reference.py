"""Verify the styled F1 reader and shared Night mode on an owned private desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import struct
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_night import settings
from verify_sh31_night_chrome import bounds, geometry, point, scroll_info, capture_window
from verify_sh31_night_lifecycle import synchronized
from verify_sh31_tooltips import Tools
from verify_sh28_workbench_gui import native_range_color

ROOT=Path(__file__).resolve().parents[2]


def palette(desktop,native,window,path,night):
    from PIL import Image
    time.sleep(.15)
    desktop.capture(native,window,path)
    outer=bounds(native,window)
    with Image.open(path) as source:
        image=source.convert('RGB')
    paper=(21,25,34) if night else (255,255,255)
    chrome=(32,36,44) if night else (246,247,251)
    result={}
    for identifier,color in ((200,paper),(201,paper),(203,paper),(202,paper),(214,chrome),(222,chrome),(227,chrome),(223,chrome)):
        left,top,right,bottom=bounds(native,native.control(window,identifier))
        pixels=list(image.crop((left-outer[0],top-outer[1],right-outer[0],bottom-outer[1])).get_flattened_data())
        assert pixels.count(color)>len(pixels)//3,(identifier,color)
        if night:
            assert pixels.count((255,255,255))<len(pixels)//100+2,('white fallback',identifier)
        result[str(identifier)]=pixels.count(color)
    return result


def choose_topic(native,window,topic,expected):
    native.set_text(native.control(window,202),topic)
    native.action(window,105)
    native.wait(lambda:native.text(native.control(window,200))==expected,'canonical '+topic)


def caption(native,window,night):
    native.user.GetTitleBarInfo.argtypes=[wintypes.HWND,ctypes.c_void_p]
    data=ctypes.create_string_buffer(44);struct.pack_into('<I',data,0,44)
    assert native.user.GetTitleBarInfo(window,data)
    rectangle=struct.unpack_from('<iiii',data,4)
    assert rectangle[2]>rectangle[0] and rectangle[3]>rectangle[1]
    assert not struct.unpack_from('<I',data,20)[0]&0x18000
    library=ctypes.WinDLL('dwmapi')
    library.DwmGetWindowAttribute.argtypes=[wintypes.HWND,wintypes.DWORD,ctypes.c_void_p,wintypes.DWORD]
    library.DwmGetWindowAttribute.restype=ctypes.c_long
    value=wintypes.DWORD()
    result=library.DwmGetWindowAttribute(window,20,ctypes.byref(value),4)
    if result>=0:
        assert value.value==int(night)
    return {'native_caption':rectangle,'dwm_hresult':result,'dark':value.value if result>=0 else None}


def reference_menu(native,window):
    native.action(window,222)
    popup=native.wait(lambda:next((row['hwnd'] for row in native.windows() if row['class']=='#32768'),None),'reference options')
    menu=native.message(popup,481)
    native.user.GetMenuItemCount.argtypes=[wintypes.HMENU]
    native.user.GetMenuItemID.argtypes=[wintypes.HMENU,ctypes.c_int]
    native.user.GetMenuItemID.restype=wintypes.UINT
    identifiers=[native.user.GetMenuItemID(menu,index) for index in range(native.user.GetMenuItemCount(menu))]
    assert 7302 in identifiers
    steps=sum(command not in (0,0xffffffff) for command in identifiers[:identifiers.index(7302)+1])
    for key in [40]*steps+[13]:
        native.post(window,256,key)
    native.wait(lambda:not any(row['class']=='#32768' for row in native.windows()),'reference Night selection')


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    report={'status':'FAIL','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'bytes':executable.stat().st_size,
            'private_desktop':True,'desktop_switched':False,'cursor_moved':False,'checks':[]}
    assert report['bytes']<12*1048576
    environment=isolated_environment(output/'state')
    source=output/'reader-owner.p'
    body='import system.io;\ni32 main() {io.println("REFERENCE-OWNER");return 0;}\n'
    source.write_text(body,encoding='utf-8')
    canonical=(ROOT/'docs/reference/sh29/resources/topics/reference.txt').read_text(encoding='utf-8')
    foundations=(ROOT/'docs/reference/sh29/resources/topics/foundations.txt').read_text(encoding='utf-8')
    ini=Path(environment['LOCALAPPDATA'])/'OpenC/workbench-v1.ini'
    try:
        with GuiDesktop() as desktop,desktop.process([executable,'edit','--new-window',source],output,environment,output/'owner') as owner:
            native=desktop.windows(owner)
            editor_window=native.wait(lambda:next(iter(native.find(False)),None),'editor')['hwnd']
            native.wait(lambda:native.text(native.control(editor_window,204))=='Opened','editor ready')
            native.post(native.control(editor_window,200),256,112)
            window=native.wait(lambda:next(iter(native.find(True)),None),'actual F1 launches reader')['hwnd']
            page=native.control(window,200)
            native.wait(lambda:native.text(page)==canonical,'full reference first')
            assert native.text(native.control(window,207))=='Full reference'
            assert 'REFERENCE.md' in native.text(native.control(window,223))
            assert not native.user.IsWindowEnabled(native.control(window,101))
            assert not native.user.IsWindowEnabled(native.control(window,102))
            assert not native.user.IsWindowEnabled(native.control(window,107))
            native.message(page,258,ord('X'))
            assert native.text(page)==canonical
            report['checks'].append('actual editor F1, full reference first, canonical read-only page and source footer')
            tools=Tools(native,window)
            try:
                assert len(tools.inspect())>=11
                title=bytearray(116);struct.pack_into('<I',title,0,116);tools.write(bytes(title))
                native.message(page,177,0,1);native.message(page,1082,1,tools.remote)
                format=tools.read(tools.remote,116)
                assert struct.unpack_from('<i',format,12)[0]==360
                assert struct.unpack_from('<I',format,8)[0]&1
                native.message(page,177,0,0)
                report['light']=palette(desktop,native,window,output/'light.png',False)
                begin=canonical.index('[[foundations]]')
                unit=len(canonical[:begin+3].encode('utf-16-le'))//2
                tools.write(bytes(8));native.message(page,1062,tools.remote,unit)
                x,y=struct.unpack('<ii',tools.read(tools.remote,8))
                assert x>=0 and y>=0
                report['inline_click']={'point':[x,y],'unit':unit,'event_mask':native.message(page,1083)}
                tools.write(bytes(title));native.message(page,177,unit,unit+1);native.message(page,1082,1,tools.remote)
                report['inline_click']['format']=list(struct.unpack_from('<III',tools.read(tools.remote,116),0))
                native.message(page,513,1,((y+5)<<16)|(x+2));native.message(page,514,0,((y+5)<<16)|(x+2))
                report['inline_click']['status']=native.text(native.control(window,204))
                native.wait(lambda:native.text(page)==foundations,'click actual inline topic link')
                assert native.user.IsWindowEnabled(native.control(window,101))
                native.action(window,101);native.wait(lambda:native.text(page)==canonical,'Back to index')
                native.action(window,102);native.wait(lambda:native.text(page)==foundations,'Forward to foundations')
                native.action(window,208);native.wait(lambda:native.text(page)==canonical,'page close returns to index')
                report['checks'].append('native 24px bold heading, regenerated icons/tooltips, clickable inline links and history')
            finally:
                tools.close()
            choose_topic(native,window,'example.input',(ROOT/'docs/reference/sh29/resources/topics/example.input.txt').read_text(encoding='utf-8'))
            native.wait(lambda:native.user.IsWindowEnabled(native.control(window,107)),'example action enabled')
            tabs=native.control(editor_window,207)
            before=native.message(tabs,4868)
            native.action(window,107)
            native.wait(lambda:native.message(tabs,4868)==before+1,'example opens editable tab in original process')
            assert native.text(native.control(editor_window,107))=='Run (F5)'
            assert 'Read' in native.text(page) or 'input' in native.text(page).lower()
            native.action(window,100);native.wait(lambda:native.text(page)==canonical,'index restored')
            report['checks'].append('Open example creates a separate editable tab without executing it')
            vertical=native.control(window,224)
            original=bounds(native,page)
            native.post(vertical,256,39)
            native.wait(lambda:bounds(native,page)[0]>original[0],'keyboard topics resize')
            horizontal=native.control(window,225)
            original=bounds(native,page)
            native.post(horizontal,256,38)
            native.wait(lambda:bounds(native,page)[3]<original[3],'keyboard links resize')
            native.message(vertical,513,1,2)
            native.wait(lambda:capture_window(native,window)==window,'splitter captures only owned window')
            native.message(window,512,1,(200<<16)|320)
            native.message(window,514,0,(200<<16)|320)
            assert capture_window(native,window)!=window
            assert 'reference_sidebar=' in ini.read_text()
            native.action(window,7303)
            report['checks'].append('mouse-message and keyboard splitters persist separate reader sizes')
            settings(native,editor_window,True)
            native.wait(lambda:native_range_color(page,0,1)['COLORREF']==0xf0e8e3,'editor Night reaches reader')
            report['night']=palette(desktop,native,window,output/'night.png',True)
            report['night_caption']=caption(native,window,True)
            synchronized(native,window)
            native.wait(lambda:native.user.IsWindowVisible(native.control(window,235)),'dark topics scrollbar')
            scroll=native.control(window,235)
            length,breadth,start,thumb,state=geometry(native,scroll,1)
            native.message(scroll,513,1,point(1,start+thumb//2,breadth//2))
            native.message(scroll,512,1,point(1,length-2*breadth,breadth//2))
            native.wait(lambda:scroll_info(native,native.control(window,203),1).position>state.position,'dark topics thumb drag')
            native.message(scroll,514,0,point(1,length-2*breadth,breadth//2))
            native.post(scroll,256,36)
            synchronized(native,window)
            report['checks'].append('editor-to-reader Night sync, same palette and dark native-scrollbar drag')
            reference_menu(native,window)
            native.wait(lambda:native_range_color(page,0,1)['COLORREF']==0x292017,'reader returns light')
            native.wait(lambda:not settings(native,editor_window,False),'reader Night reaches editor settings')
            report['checks'].append('reference options menu updates persisted Night mode and live editor')
            for size in ((760,580),(1200,820)):
                native.user.SetWindowPos.argtypes=[wintypes.HWND,wintypes.HWND,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,wintypes.UINT]
                assert native.user.SetWindowPos(window,None,0,0,*size,0x14)
                native.message(window,0)
                native.layout(window)
            native.message(window,274,61488)
            native.message(window,274,61728)
            native.layout(window)
            assert native.text(page)==canonical
            assert source.read_text(encoding='utf-8')==body
            report['checks'].append('narrow/wide layout, maximize/restore, unchanged canonical content and owner source')
            reference_menu(native,window)
            native.wait(lambda:native_range_color(page,0,1)['COLORREF']==0xf0e8e3,'Night before restart')
            native.post(window,16)
            native.wait(lambda:not native.user.IsWindow(window),'reader closed')
            native.post(editor_window,16)
            assert owner.wait(15)==0
        for phase,night in (('restart-night',True),('restart-light',False)):
            with GuiDesktop() as desktop,desktop.process([executable,'docs','--gui'],output,environment,output/phase) as owner:
                native=desktop.windows(owner);window=native.wait(lambda:next(iter(native.find(True)),None),'restarted reader')['hwnd']
                native.wait(lambda:native.text(native.control(window,200))==canonical,'restart canonical page')
                report[phase]=palette(desktop,native,window,output/(phase+'.png'),night)
                report[phase+'-caption']=caption(native,window,night)
                if night:
                    synchronized(native,window)
                    reference_menu(native,window)
                    native.wait(lambda:native_range_color(native.control(window,200),0,1)['COLORREF']==0x292017,'light before restart')
                native.post(window,16);assert owner.wait(10)==0
        report['status']='PASS'
    finally:
        (output/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    arguments=parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve()),indent=2))


if __name__=='__main__':
    main()
