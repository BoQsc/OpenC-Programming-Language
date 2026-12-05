"""Verify embedded Windows compatibility and normal-build manifest propagation."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import subprocess


def manifest_bytes(executable):
    kernel=ctypes.WinDLL('kernel32',use_last_error=True)
    kernel.LoadLibraryExW.argtypes=[wintypes.LPCWSTR,wintypes.HANDLE,wintypes.DWORD];kernel.LoadLibraryExW.restype=wintypes.HMODULE
    kernel.FindResourceW.argtypes=[wintypes.HMODULE,ctypes.c_void_p,ctypes.c_void_p];kernel.FindResourceW.restype=wintypes.HANDLE
    kernel.LoadResource.argtypes=[wintypes.HMODULE,wintypes.HANDLE];kernel.LoadResource.restype=wintypes.HANDLE
    kernel.LockResource.argtypes=[wintypes.HANDLE];kernel.LockResource.restype=ctypes.c_void_p
    kernel.SizeofResource.argtypes=[wintypes.HMODULE,wintypes.HANDLE];kernel.SizeofResource.restype=wintypes.DWORD
    kernel.FreeLibrary.argtypes=[wintypes.HMODULE]
    module=kernel.LoadLibraryExW(str(executable),None,2)
    assert module,ctypes.get_last_error()
    try:
        resource=kernel.FindResourceW(module,ctypes.c_void_p(1),ctypes.c_void_p(24));assert resource,'Missing RT_MANIFEST/1'
        loaded=kernel.LoadResource(module,resource);assert loaded
        address=kernel.LockResource(loaded);assert address
        return ctypes.string_at(address,kernel.SizeofResource(module,resource))
    finally:kernel.FreeLibrary(module)


def verify(executable,output):
    output.mkdir(parents=True,exist_ok=False)
    expected=(Path(__file__).parent/'openc.windows.manifest').read_bytes()
    assert manifest_bytes(executable)==expected,'Compiler compatibility manifest differs'
    project=output/'project-世界';project.mkdir()
    (project/'main.p').write_text('i32 main() {return 0;}\n')
    descriptor={'name':'manifest-probe','subsystem':'windows','windows_manifest':'app.manifest','modules':{'probe':['main.p']}}
    manifest=project/'app.manifest';manifest.write_bytes(expected)
    configuration=project/'openc.project.json'
    configuration.write_text(json.dumps(descriptor))
    rows=[]
    def build(name,extra=(),expected_code=0):
        target=output/(name+'.exe')
        command=[str(executable),'build','--project='+str(configuration),'--output='+str(target),*extra]
        result=subprocess.run(command,cwd=project,capture_output=True,timeout=60,creationflags=subprocess.CREATE_NO_WINDOW)
        (output/(name+'.stdout')).write_bytes(result.stdout);(output/(name+'.stderr')).write_bytes(result.stderr)
        assert result.returncode==expected_code,(name,result.returncode,result.stderr.decode(errors='replace'))
        rows.append({'name':name,'exit_code':result.returncode})
        return target
    normal=build('normal');assert manifest_bytes(normal)==expected
    uncached=build('uncached',['--no-cache']);assert normal.read_bytes()==uncached.read_bytes()
    changed=expected.replace(b'OpenC.Workbench',b'OpenC.ManifestProbe')
    manifest.write_bytes(changed);assert manifest_bytes(build('changed'))==changed
    for label,value in [('empty',''),('number',12)]:
        configuration.write_text(json.dumps({**descriptor,'windows_manifest':value}))
        build(label,expected_code=64)
    configuration.write_text(json.dumps(descriptor)[:-1]+',"windows_manifest":"app.manifest"}')
    build('duplicate',expected_code=64)
    configuration.write_text(json.dumps({**descriptor,'windows_manifest':'absent.manifest'}))
    missing=subprocess.run([str(executable),'build','--project='+str(configuration),'--output='+str(output/'absent.exe')],capture_output=True,timeout=60,creationflags=subprocess.CREATE_NO_WINDOW)
    assert missing.returncode!=0 and not (output/'absent.exe').exists()
    rows.append({'name':'missing-file','exit_code':missing.returncode})
    configuration.write_text('{')
    build('malformed-project',expected_code=1)
    absent=subprocess.run([str(executable),'build','--project='+str(project/'missing.json'),'--output='+str(output/'missing-project.exe')],capture_output=True,timeout=60,creationflags=subprocess.CREATE_NO_WINDOW)
    assert absent.returncode==1 and not (output/'missing-project.exe').exists()
    rows.append({'name':'missing-project','exit_code':absent.returncode})
    report={'status':'PASS','sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'checks':rows,'manifest_sha256':hashlib.sha256(expected).hexdigest()}
    (output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    return report


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--executable',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
    arguments=parser.parse_args();print(json.dumps(verify(arguments.executable.resolve(strict=True),arguments.output.resolve()),indent=2))
