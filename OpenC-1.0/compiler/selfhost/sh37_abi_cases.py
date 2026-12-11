"""Direct Windows scalar ABI checks supplement positive public-library tests."""
import re


def cases(modules):
    from verify_sh28_eval_hosted import direct_abi_declaration
    probes = {}
    def add(alias, body, expected='true\n', effects=None):
        probes[alias] = (body, expected, effects or {})
    add('GetStdHandle', 'usize handle=abi_probe(4294967285); io.print(handle!=0 && handle!=~cast(usize,0)); io.println("");')
    declarations = 'external(c,"GetLastError") unsafe u32 observed_error();\n'
    add('SetLastError', declarations+'unsafe {abi_probe(1234); io.print(observed_error()==1234); io.println("");}')
    declarations = 'external(c,"SetLastError") unsafe void set_error(u32 code);\n'
    add('GetLastError', declarations+'unsafe {set_error(1234); io.print(abi_probe()==1234); io.println("");}')
    add('GetTickCount64', 'io.print(abi_probe()>0); io.println("");')
    for alias, arguments, condition in (
        ('GetConsoleMode','0,&value','==0'),
        ('ReadConsoleW','0,null,0,&value,null','==0'),
        ('ReadFile','0,null,0,&value,null','==0'),
        ('WriteFile','0,null,0,&value,null','==0'),
        ('PeekNamedPipe','0,null,0,null,&value,null','==0'),
        ('FindClose','0','==0'),
        ('CloseHandle','0','==0'),
        ('SetHandleInformation','0,1,0','==0'),
        ('SetInformationJobObject','0,9,null,0','==0'),
        ('AssignProcessToJobObject','0,0','==0'),
        ('TerminateJobObject','0,1','==0'),
        ('TerminateProcess','0,1','==0'),
        ('ResumeThread','0','==4294967295'),
        ('WaitForSingleObject','0,0','==4294967295'),
        ('GetExitCodeProcess','0,&value','==0'),
    ):
        add(alias, 'unsafe {u32 value=0; io.print(abi_probe('+arguments+')'+condition+'); io.println("");}')
    for alias, arguments, condition in (
        ('FindFirstFileW','encoded.data,null','==~cast(usize,0)'),
        ('GetFileAttributesW','encoded.data','==4294967295'),
        ('CreateDirectoryW','encoded.data,null','==0'),
        ('DeleteFileW','encoded.data','==0'),
        ('RemoveDirectoryW','encoded.data','==0'),
        ('MoveFileExW','encoded.data,encoded.data,0','==0'),
        ('GetEnvironmentVariableW','encoded.data,null,0','==0'),
    ):
        add(alias, '''memory.Bytes encoded; status converted=text.encode_utf16("sh37_absent_parent_905731/missing",true,out encoded);
if !converted.ok {return;} scope memory.bytes_destroy(encoded);
unsafe {io.print(abi_probe('''+arguments+')'+condition+'); io.println("");}')
    close = 'external(c,"CloseHandle") unsafe i32 close_probe(usize handle);\n'
    add('CreateFileW', close+'''memory.Bytes encoded; status converted=text.encode_utf16("abi-created.txt",true,out encoded);
if !converted.ok {return;} scope memory.bytes_destroy(encoded);
usize handle=abi_probe(encoded.data,1073741824,7,null,1,128,0); if handle==~cast(usize,0) || handle==0 {return;}
io.print(close_probe(handle)!=0); io.println("");''', effects={'abi-created.txt':b''})
    add('FlushFileBuffers', '''file.File owner; status opened=file.open_write("abi-flush.txt",true,out owner); if !opened.ok {return;}
scope file.close(owner); status written=file.write_all(owner,"flushed 世界🙂"); if !written.ok {return;}
usize handle=memory.load_usize(reinterpret(ptr byte,&owner.handle)); io.print(abi_probe(handle)!=0); io.println("");''',
        effects={'abi-flush.txt':'flushed 世界🙂'.encode()})
    add('GetCurrentProcessId', 'u32 first=abi_probe(); io.print(first!=0 && abi_probe()==first); io.println("");')
    add('GetFileInformationByHandle', '''external(c,"GetLastError") unsafe u32 information_error();
external(c,"oc_memory_allocate") own ptr byte information_allocate(usize count,usize alignment);
ptr byte allocation=information_allocate(104,8); if allocation==null {return;}
memory.Bytes information=memory.Bytes{own data=allocation,length=104}; scope memory.bytes_destroy(information);
usize address=memory.load_usize(reinterpret(ptr byte,&information.data)); if address%8!=0 {return;}
if abi_probe(0,information.data)!=0 || information_error()!=6 {return;}
status written=file.write_text("abi-identity.txt","identity"); if !written.ok {return;}
file.File owner; status opened=file.open_read("abi-identity.txt",out owner); if !opened.ok {return;} scope file.close(owner);
usize handle=memory.load_usize(reinterpret(ptr byte,&owner.handle));
if abi_probe(handle,information.data)==0 || abi_probe(handle,information.data+52)==0 {return;}
bool same=*reinterpret(ptr const u32,information.data+28)==*reinterpret(ptr const u32,information.data+80) &&
*reinterpret(ptr const u32,information.data+44)==*reinterpret(ptr const u32,information.data+96) &&
*reinterpret(ptr const u32,information.data+48)==*reinterpret(ptr const u32,information.data+100);
bool size=*reinterpret(ptr const u32,information.data+32)==0 && *reinterpret(ptr const u32,information.data+36)==8;
bool linked=*reinterpret(ptr const u32,information.data+40)>=1;
if abi_probe(0,information.data)!=0 || information_error()!=6 {return;}
io.print(same && size && linked); io.println("");''', effects={'abi-identity.txt':b'identity'})
    add('FindNextFileW', '''external(c,"FindFirstFileW") unsafe usize first_probe(ptr const byte path,ptr byte buffer);
external(c,"FindClose") unsafe i32 close_search(usize handle);
status written=file.write_text("abi-entry.txt","x"); if !written.ok {return;}
memory.Bytes encoded; status converted=text.encode_utf16("abi-*.txt",true,out encoded); if !converted.ok {return;} scope memory.bytes_destroy(encoded);
memory.Bytes buffer; status allocated=memory.allocate(592,out buffer);
if !allocated.ok {return;} scope memory.bytes_destroy(buffer);
unsafe {usize handle=first_probe(encoded.data,buffer.data); if handle==~cast(usize,0) {return;}
io.print(abi_probe(handle,buffer.data)==0); close_search(handle); io.println("");}''', effects={'abi-entry.txt': b'x'})
    add('CreateJobObjectW', close+'''unsafe {usize handle=abi_probe(null,null);
io.print(handle!=0); if handle!=0 {close_probe(handle);} io.println("");}''')
    add('CreatePipe', close+'''unsafe {usize reader=0; usize writer=0;
i32 created=abi_probe(&reader,&writer,null,0); io.print(created!=0 && reader!=0 && writer!=0);
if reader!=0 {close_probe(reader);} if writer!=0 {close_probe(writer);} io.println("");}''')
    add('CreateProcessW', '''memory.Bytes encoded; status converted=text.encode_utf16("sh37_absent_parent_905731/missing.exe",true,out encoded);
if !converted.ok {return;} scope memory.bytes_destroy(encoded);
memory.Bytes startup; status allocated=memory.allocate(104,out startup); if !allocated.ok {return;} scope memory.bytes_destroy(startup); memory.clear(startup);
memory.Bytes information; status acquired=memory.allocate(24,out information); if !acquired.ok {return;} scope memory.bytes_destroy(information); memory.clear(information);
unsafe {memory.store_usize(startup.data,104); io.print(abi_probe(encoded.data,null,null,null,0,134217728,null,null,startup.data,information.data)==0); io.println("");}''')
    add('MultiByteToWideChar', '''memory.Bytes encoded; status converted=text.encode_utf8("A",out encoded);
if !converted.ok {return;} scope memory.bytes_destroy(encoded);
unsafe {io.print(abi_probe(65001,8,encoded.data,1,null,0)==1); io.println("");}''')
    add('WideCharToMultiByte', '''memory.Bytes wide; status encoded=text.encode_utf16("A",true,out wide);
if !encoded.ok {return;} scope memory.bytes_destroy(wide);
unsafe {io.print(abi_probe(65001,128,wide.data,1,null,0,null,null)==1); io.println("");}''')
    add('CompareStringOrdinal', '''memory.Bytes left; status left_encoded=text.encode_utf16("A",true,out left);
if !left_encoded.ok {return;} scope memory.bytes_destroy(left);
memory.Bytes right; status right_encoded=text.encode_utf16("a",true,out right);
if !right_encoded.ok {return;} scope memory.bytes_destroy(right);
unsafe {io.print(abi_probe(left.data,1,right.data,1,1)==2); io.println("");}''')
    add('ExitProcess', 'io.println("exit"); unsafe {abi_probe(0);}', 'exit\n')
    result = []
    for alias, (body, expected, effects) in sorted(probes.items()):
        declaration = direct_abi_declaration(alias, modules)
        helpers = re.findall(r'external\([^;]+;', body)
        for helper in helpers:
            body = body.replace(helper, '')
        result.append(('abi-'+alias, declaration+'\n'+'\n'.join(helpers), 'unsafe {\n'+body+'\n}', expected, '', effects))
    return result
