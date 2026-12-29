import system.memory;
import system.text;

// Every module is loaded from System32 through the shared Win64 bridge.
unsafe usize sh28_shell_call(usize fn, usize count, usize a, usize b, usize c,
    usize d, usize e, usize f, usize g, usize h, usize i, usize j, usize k) {
    if fn == 0 { return 0; }
    usize[11] args = {a,b,c,d,e,f,g,h,i,j,k};
    return sh28_platform_call(fn, reinterpret(ptr byte, &args), count);
}

unsafe usize sh28_shell_symbol(usize library, text name) {
    usize address;
    status found = sh28_platform_symbol(library, name, out address);
    if !found.ok { return 0; }
    return address;
}

unsafe void sh28_shell_free_com(usize fn, usize value) {
    sh28_shell_call(fn,1,value,0,0,0,0,0,0,0,0,0,0);
}

unsafe usize sh28_shell_com_begin(usize ole) {
    usize initialize = sh28_shell_symbol(ole,"CoInitializeEx");
    if initialize == 0 { return 0; }
    usize result = sh28_shell_call(initialize,2,0,2,0,0,0,0,0,0,0,0,0) & 4294967295;
    if result == 0 || result == 1 { return 1; }
    // RPC_E_CHANGED_MODE: the caller already owns an initialized apartment.
    if result == 2147549446 { return 2; }
    return 0;
}

unsafe void sh28_shell_com_end(usize ole, bool owned) {
    if owned {
        sh28_shell_call(sh28_shell_symbol(ole,"CoUninitialize"),0,0,0,0,0,0,0,0,0,0,0,0);
    }
}

unsafe bool sh28_shell_absolute(text path) {
    usize length = text.byte_length(path);
    if length < 3 || length > 32760 { return false; }
    bool absolute = byte_at_or_zero(path,0) == 92 && byte_at_or_zero(path,1) == 92;
    u8 drive = byte_at_or_zero(path,0);
    if ((drive >= 65 && drive <= 90) || (drive >= 97 && drive <= 122)) &&
        byte_at_or_zero(path,1) == 58 &&
        (byte_at_or_zero(path,2) == 92 || byte_at_or_zero(path,2) == 47) { absolute = true; }
    usize index = 0;
    while index < length {
        if byte_at_or_zero(path,index) == 34 || byte_at_or_zero(path,index) == 0 { return false; }
        index = index + 1;
    }
    return absolute;
}

unsafe bool sh28_shell_file(text path) {
    if !sh28_shell_absolute(path) { return false; }
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll",out kernel);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize attributes = sh28_shell_symbol(kernel,"GetFileAttributesW");
    if attributes == 0 { return false; }
    ptr byte wide = sh28_platform_utf16(path);
    if wide == null { return false; }
    scope memory.free(wide);
    usize bits = sh28_shell_call(attributes,1,sh28_platform_word(wide),0,0,0,0,0,0,0,0,0,0) & 4294967295;
    return bits != 4294967295 && (bits & 16) == 0;
}

unsafe bool sh28_shell_reveal(text full_path) {
    if !sh28_shell_file(full_path) { return false; }
    usize ole;
    status opened_ole = sh28_platform_library_open("ole32.dll",out ole);
    if !opened_ole.ok { return false; }
    scope sh28_platform_library_close(ole);
    usize initialized = sh28_shell_com_begin(ole);
    if initialized == 0 { return false; }
    bool owns_com = initialized == 1;
    scope sh28_shell_com_end(ole,owns_com);
    usize free_item = sh28_shell_symbol(ole,"CoTaskMemFree");
    if free_item == 0 { return false; }
    usize shell;
    status opened_shell = sh28_platform_library_open("shell32.dll",out shell);
    if !opened_shell.ok { return false; }
    scope sh28_platform_library_close(shell);
    usize parse = sh28_shell_symbol(shell,"SHParseDisplayName");
    usize select = sh28_shell_symbol(shell,"SHOpenFolderAndSelectItems");
    usize clone = sh28_shell_symbol(shell,"ILClone");
    usize remove = sh28_shell_symbol(shell,"ILRemoveLastID");
    usize last = sh28_shell_symbol(shell,"ILFindLastID");
    usize free_parent = sh28_shell_symbol(shell,"ILFree");
    usize notify = sh28_shell_symbol(shell,"SHChangeNotify");
    if parse == 0 || select == 0 || clone == 0 || remove == 0 || last == 0 || free_parent == 0 || notify == 0 { return false; }
    ptr byte wide = sh28_platform_utf16(full_path);
    if wide == null { return false; }
    scope memory.free(wide);
    usize item = 0;
    usize result = sh28_shell_call(parse,5,sh28_platform_word(wide),0,
        sh28_platform_word(reinterpret(ptr byte,&item)),0,0,0,0,0,0,0,0) & 4294967295;
    scope sh28_shell_free_com(free_item,item);
    if result >= 2147483648 || item == 0 { return false; }
    usize parent = sh28_shell_call(clone,1,item,0,0,0,0,0,0,0,0,0,0);
    scope sh28_shell_free_com(free_parent,parent);
    if parent == 0 || sh28_shell_call(remove,1,parent,0,0,0,0,0,0,0,0,0,0) == 0 { return false; }
    usize child = sh28_shell_call(last,1,item,0,0,0,0,0,0,0,0,0,0);
    if child == 0 { return false; }
    // Saving a new recovery file can precede Explorer's asynchronous directory
    // watcher. Deliver this parent-folder update before selecting its child.
    // SHCNE_UPDATEDIR, SHCNF_IDLIST | SHCNF_FLUSH; neither flag is recursive.
    sh28_shell_call(notify,4,4096,4096,parent,0,0,0,0,0,0,0,0);
    return (sh28_shell_call(select,4,parent,1,sh28_platform_word(reinterpret(ptr byte,&child)),0,0,0,0,0,0,0,0) & 4294967295) == 0;
}

unsafe bool sh28_shell_defaults() {
    usize ole;
    status opened_ole = sh28_platform_library_open("ole32.dll",out ole);
    if !opened_ole.ok { return false; }
    scope sh28_platform_library_close(ole);
    usize initialized = sh28_shell_com_begin(ole);
    if initialized == 0 { return false; }
    bool owns_com = initialized == 1;
    scope sh28_shell_com_end(ole,owns_com);
    usize shell;
    status opened_shell = sh28_platform_library_open("shell32.dll",out shell);
    if !opened_shell.ok { return false; }
    scope sh28_platform_library_close(shell);
    usize execute = sh28_shell_symbol(shell,"ShellExecuteW");
    if execute == 0 { return false; }
    ptr byte verb = sh28_platform_utf16("open");
    if verb == null { return false; }
    scope memory.free(verb);
    ptr byte uri = sh28_platform_utf16("ms-settings:defaultapps?registeredAppUser=OpenC");
    if uri == null { return false; }
    scope memory.free(uri);
    return sh28_shell_call(execute,6,0,sh28_platform_word(verb),sh28_platform_word(uri),0,0,1,0,0,0,0,0) > 32;
}

struct Sh28ShellRegistry {
    usize advapi; usize ktm; usize kernel; usize transaction;
    usize create_key; usize open_key; usize set_value; usize query_value;
    usize close_key; usize commit; usize rollback; usize close_handle;
    usize open_merged;
    bool committed;
}

unsafe void sh28_shell_registry_destroy(ptr byte owner) {
    ref Sh28ShellRegistry state = *reinterpret(ptr Sh28ShellRegistry,owner);
    if state.transaction != 0 && state.transaction != ~cast(usize,0) {
        if !state.committed {
            sh28_shell_call(state.rollback,1,state.transaction,0,0,0,0,0,0,0,0,0,0);
        }
        sh28_shell_call(state.close_handle,1,state.transaction,0,0,0,0,0,0,0,0,0,0);
    }
    sh28_platform_library_close(state.advapi);
    sh28_platform_library_close(state.ktm);
    sh28_platform_library_close(state.kernel);
}

unsafe bool sh28_shell_registry_begin(ref Sh28ShellRegistry state) {
    usize library;
    status opened = sh28_platform_library_open("advapi32.dll",out library);
    if !opened.ok { return false; }
    state.advapi = library;
    status opened_ktm = sh28_platform_library_open("ktmw32.dll",out library);
    if !opened_ktm.ok { return false; }
    state.ktm = library;
    status opened_kernel = sh28_platform_library_open("kernel32.dll",out library);
    if !opened_kernel.ok { return false; }
    state.kernel = library;
    state.create_key = sh28_shell_symbol(state.advapi,"RegCreateKeyTransactedW");
    state.open_key = sh28_shell_symbol(state.advapi,"RegOpenKeyTransactedW");
    state.open_merged = sh28_shell_symbol(state.advapi,"RegOpenKeyExW");
    state.set_value = sh28_shell_symbol(state.advapi,"RegSetValueExW");
    state.query_value = sh28_shell_symbol(state.advapi,"RegQueryValueExW");
    state.close_key = sh28_shell_symbol(state.advapi,"RegCloseKey");
    state.commit = sh28_shell_symbol(state.ktm,"CommitTransaction");
    state.rollback = sh28_shell_symbol(state.ktm,"RollbackTransaction");
    state.close_handle = sh28_shell_symbol(state.kernel,"CloseHandle");
    usize create = sh28_shell_symbol(state.ktm,"CreateTransaction");
    if state.create_key == 0 || state.open_key == 0 || state.open_merged == 0 || state.set_value == 0 ||
        state.query_value == 0 || state.close_key == 0 || state.commit == 0 ||
        state.rollback == 0 || state.close_handle == 0 || create == 0 { return false; }
    state.transaction = sh28_shell_call(create,7,0,0,0,0,0,10000,0,0,0,0,0);
    return state.transaction != 0 && state.transaction != ~cast(usize,0);
}

unsafe bool sh28_shell_registry_write(ref Sh28ShellRegistry state,
    text path, text name, text value, bool empty_value) {
    ptr byte wide_path = sh28_platform_utf16(path);
    if wide_path == null { return false; }
    scope memory.free(wide_path);
    ptr byte wide_name = sh28_platform_utf16(name);
    if wide_name == null { return false; }
    scope memory.free(wide_name);
    ptr byte wide_value = sh28_platform_utf16(value);
    if wide_value == null { return false; }
    scope memory.free(wide_value);
    usize bytes = 0;
    while *(wide_value + bytes) != cast(byte,0) || *(wide_value + bytes + 1) != cast(byte,0) {
        bytes = bytes + 2;
    }
    bytes = bytes + 2;
    usize key = 0;
    usize result = sh28_shell_call(state.create_key,11,~cast(usize,2147483646),
        sh28_platform_word(wide_path),0,0,0,3,0,
        sh28_platform_word(reinterpret(ptr byte,&key)),0,state.transaction,0) & 4294967295;
    if result != 0 { return false; }
    usize close_key = state.close_key;
    scope sh28_shell_free_com(close_key,key);
    usize kind = 1;
    usize data = sh28_platform_word(wide_value);
    if empty_value { kind = 0; data = 0; bytes = 0; }
    return (sh28_shell_call(state.set_value,6,key,sh28_platform_word(wide_name),0,
        kind,data,bytes,0,0,0,0,0) & 4294967295) == 0;
}

// A read failure is conservative: it preserves the user's current association.
unsafe bool sh28_shell_unassociated(ref Sh28ShellRegistry state) {
    ptr byte user_choice = sh28_platform_utf16("Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\FileExts\\.p\\UserChoice");
    if user_choice == null { return false; }
    scope memory.free(user_choice);
    usize key = 0;
    usize result = sh28_shell_call(state.open_key,7,~cast(usize,2147483646),
        sh28_platform_word(user_choice),0,1,sh28_platform_word(reinterpret(ptr byte,&key)),state.transaction,0,0,0,0,0) & 4294967295;
    if result == 0 { sh28_shell_free_com(state.close_key,key); return false; }
    if result != 2 && result != 3 { return false; }
    ptr byte extension = sh28_platform_utf16(".p");
    if extension == null { return false; }
    scope memory.free(extension);
    // The merged HKCR view has no active transactional resource manager.
    // This guard is read-only; only HKCU registration writes are transacted.
    result = sh28_shell_call(state.open_merged,5,~cast(usize,2147483647),
        sh28_platform_word(extension),0,1,sh28_platform_word(reinterpret(ptr byte,&key)),state.transaction,0,0,0,0,0) & 4294967295;
    if result == 2 || result == 3 { return true; }
    if result != 0 { return false; }
    usize close_key = state.close_key;
    scope sh28_shell_free_com(close_key,key);
    usize kind = 0; usize bytes = 2; usize data = 0;
    result = sh28_shell_call(state.query_value,6,key,0,0,
        sh28_platform_word(reinterpret(ptr byte,&kind)),
        sh28_platform_word(reinterpret(ptr byte,&data)),
        sh28_platform_word(reinterpret(ptr byte,&bytes)),0,0,0,0,0) & 4294967295;
    if result == 2 { return true; }
    return result == 0 && (kind == 1 || kind == 2) && (bytes == 0 || (data & 65535) == 0);
}

unsafe bool sh28_shell_openc_name(text executable) {
    usize begin = 0; usize index = 0; usize length = text.byte_length(executable);
    while index < length {
        u8 ch = byte_at_or_zero(executable,index);
        if ch == 47 || ch == 92 { begin = index + 1; }
        index = index + 1;
    }
    if length - begin != 9 { return false; }
    index = 0;
    while index < 9 {
        u8 ch = byte_at_or_zero(executable,begin + index);
        if ch >= 65 && ch <= 90 { ch = ch + 32; }
        if ch != byte_at_or_zero("openc.exe",index) { return false; }
        index = index + 1;
    }
    return true;
}


// Registry reads preserve raw bytes and type, including an absent default.
// result: 0 = error, 1 = absent, 2 = present. Values above 64 KiB fail safely.
struct Sh28ShellValue { ptr byte data; usize length; usize kind; usize result; }
unsafe Sh28ShellValue sh28_shell_registry_read(ref Sh28ShellRegistry state, text path, text name) {
    Sh28ShellValue value = Sh28ShellValue{data=null,length=0,kind=0,result=0};
    ptr byte wide_path = sh28_platform_utf16(path);
    if wide_path == null { return value; }
    scope memory.free(wide_path);
    ptr byte wide_name = sh28_platform_utf16(name);
    if wide_name == null { return value; }
    scope memory.free(wide_name);
    usize key = 0;
    usize result = sh28_shell_call(state.open_key,7,~cast(usize,2147483646),
        sh28_platform_word(wide_path),0,1,sh28_platform_word(reinterpret(ptr byte,&key)),state.transaction,0,0,0,0,0) & 4294967295;
    if result == 2 || result == 3 { value.result=1; return value; }
    if result != 0 { return value; }
    usize close_key = state.close_key;
    scope sh28_shell_free_com(close_key,key);
    usize bytes = 65536; usize kind = 0;
    ptr byte data = memory.alloc(65536);
    if data == null { return value; }
    result = sh28_shell_call(state.query_value,6,key,sh28_platform_word(wide_name),0,
        sh28_platform_word(reinterpret(ptr byte,&kind)),sh28_platform_word(data),
        sh28_platform_word(reinterpret(ptr byte,&bytes)),0,0,0,0,0) & 4294967295;
    if result != 0 || bytes > 65536 {
        memory.free(data);
        if result == 2 { value.result=1; }
        return value;
    }
    value.data=data; value.length=bytes; value.kind=kind; value.result=2;
    return value;
}
unsafe void sh28_shell_value_destroy(ptr byte owner) {
    ref Sh28ShellValue value = *reinterpret(ptr Sh28ShellValue,owner);
    memory.free(value.data);
}
unsafe bool sh28_shell_value_is_ours(ref Sh28ShellValue value) {
    if value.result != 2 || (value.kind != 1 && value.kind != 2) ||
        (value.length != 24 && value.length != 26) { return false; }
    if value.length == 26 && (*(value.data+24) != cast(byte,0) || *(value.data+25) != cast(byte,0)) { return false; }
    usize index = 0;
    while index < 12 {
        usize ch = cast(usize,*(value.data+index*2));
        usize expected = cast(usize,byte_at_or_zero("OpenC.Source",index));
        if *(value.data+index*2+1) != cast(byte,0) { return false; }
        if ch >= 65 && ch <= 90 { ch=ch+32; }
        if expected >= 65 && expected <= 90 { expected=expected+32; }
        if ch != expected { return false; }
        index=index+1;
    }
    return true;
}
unsafe bool sh28_shell_value_dword(ref Sh28ShellValue value, usize expected) {
    if value.result != 2 || value.kind != 4 || value.length != 4 { return false; }
    usize actual = cast(usize,*(value.data)) | (cast(usize,*(value.data+1)) << 8) |
        (cast(usize,*(value.data+2)) << 16) | (cast(usize,*(value.data+3)) << 24);
    return actual == expected;
}
unsafe bool sh28_shell_registry_raw(ref Sh28ShellRegistry state, text path, text name,
    usize kind, ptr byte data, usize bytes) {
    ptr byte wide_path=sh28_platform_utf16(path);
    if wide_path == null { return false; }
    scope memory.free(wide_path);
    ptr byte wide_name=sh28_platform_utf16(name);
    if wide_name == null { return false; }
    scope memory.free(wide_name);
    usize key=0;
    usize result=sh28_shell_call(state.create_key,11,~cast(usize,2147483646),sh28_platform_word(wide_path),
        0,0,0,3,0,sh28_platform_word(reinterpret(ptr byte,&key)),0,state.transaction,0) & 4294967295;
    if result != 0 { return false; }
    usize close_key=state.close_key;
    scope sh28_shell_free_com(close_key,key);
    return (sh28_shell_call(state.set_value,6,key,sh28_platform_word(wide_name),0,kind,
        sh28_platform_word(data),bytes,0,0,0,0,0) & 4294967295) == 0;
}
unsafe bool sh28_shell_registry_remove(ref Sh28ShellRegistry state, text path, text name) {
    usize remove=sh28_shell_symbol(state.advapi,"RegDeleteValueW");
    if remove == 0 { return false; }
    ptr byte wide_path=sh28_platform_utf16(path);
    if wide_path == null { return false; }
    scope memory.free(wide_path);
    ptr byte wide_name=sh28_platform_utf16(name);
    if wide_name == null { return false; }
    scope memory.free(wide_name);
    usize key=0;
    usize result=sh28_shell_call(state.open_key,7,~cast(usize,2147483646),sh28_platform_word(wide_path),
        0,3,sh28_platform_word(reinterpret(ptr byte,&key)),state.transaction,0,0,0,0,0) & 4294967295;
    if result == 2 || result == 3 { return true; }
    if result != 0 { return false; }
    usize close_key=state.close_key;
    scope sh28_shell_free_com(close_key,key);
    result=sh28_shell_call(remove,2,key,sh28_platform_word(wide_name),0,0,0,0,0,0,0,0,0) & 4294967295;
    return result == 0 || result == 2;
}
// Ordinary defaults must be supported, terminated UTF-16 strings. Preserve
// REG_EXPAND_SZ raw bytes; do not expand environment variables in the backup.
unsafe bool sh28_shell_valid_default(usize kind, ptr byte data, usize length) {
    if (kind != 1 && kind != 2) || data == null || length < 2 || length > 65536 || (length & 1) != 0 { return false; }
    usize index=0;
    while index < length {
        usize unit=cast(usize,*(data+index)) | (cast(usize,*(data+index+1)) << 8);
        index=index+2;
        if unit == 0 { return index == length; }
        if unit >= 56320 && unit <= 57343 { return false; }
        if unit >= 55296 && unit <= 56319 {
            if index >= length { return false; }
            usize low=cast(usize,*(data+index)) | (cast(usize,*(data+index+1)) << 8);
            if low < 56320 || low > 57343 { return false; }
            index=index+2;
        }
    }
    return false;
}
unsafe bool sh28_shell_save_previous(ref Sh28ShellRegistry state) {
    text backup="Software\\OpenC\\Association";
    Sh28ShellValue previous=sh28_shell_registry_read(state,"Software\\Classes\\.p","");
    ptr byte previous_owner=reinterpret(ptr byte,&previous);
    scope sh28_shell_value_destroy(previous_owner);
    if previous.result == 0 { return false; }
    // Idempotent enable keeps the original backup. An external new default
    // replaces that backup when the user explicitly enables OpenC again.
    if sh28_shell_value_is_ours(previous) { return true; }
    usize present=0;
    if previous.result == 2 {
        if !sh28_shell_valid_default(previous.kind,previous.data,previous.length) { return false; }
        present=1;
    }
    usize kind=previous.kind; usize one=1;
    if !sh28_shell_registry_raw(state,backup,"PreviousDefault",3,previous.data,previous.length) { return false; }
    if !sh28_shell_registry_raw(state,backup,"PreviousType",4,reinterpret(ptr byte,&kind),4) { return false; }
    if !sh28_shell_registry_raw(state,backup,"PreviousPresent",4,reinterpret(ptr byte,&present),4) { return false; }
    return sh28_shell_registry_raw(state,backup,"BackupSaved",4,reinterpret(ptr byte,&one),4);
}
unsafe void sh28_shell_notify() {
    usize shell;
    status opened=sh28_platform_library_open("shell32.dll",out shell);
    if !opened.ok { return; }
    scope sh28_platform_library_close(shell);
    usize notify=sh28_shell_symbol(shell,"SHChangeNotify");
    sh28_shell_call(notify,4,134217728,0,0,0,0,0,0,0,0,0,0);
}

unsafe bool sh28_shell_register_mode(text executable, bool enable) {
    if !sh28_shell_file(executable) { return false; }
    Sh28ShellRegistry state = Sh28ShellRegistry{advapi=0,ktm=0,kernel=0,transaction=0,create_key=0,open_key=0,set_value=0,query_value=0,close_key=0,commit=0,rollback=0,close_handle=0,open_merged=0,committed=false};
    ptr byte state_owner = reinterpret(ptr byte,&state);
    scope sh28_shell_registry_destroy(state_owner);
    if !sh28_shell_registry_begin(state) { return false; }
    bool unassociated = sh28_shell_unassociated(state);
    if enable { if !sh28_shell_save_previous(state) { return false; } }
    DBuffer command = d_buffer_create(text.byte_length(executable) + 32);
    ptr byte command_owner = reinterpret(ptr byte,&command);
    scope d_buffer_destroy_owner(command_owner);
    d_put(command,"\""); d_put(command,executable); d_put(command,"\" --open \"%1\"");
    DBuffer icon = d_buffer_create(text.byte_length(executable) + 8);
    ptr byte icon_owner = reinterpret(ptr byte,&icon);
    scope d_buffer_destroy_owner(icon_owner);
    d_put(icon,"\""); d_put(icon,executable); d_put(icon,"\",0");
    if !command.ok || !icon.ok { return false; }
    text open_command = d_buffer_text(command); text icon_path = d_buffer_text(icon);
    if !sh28_shell_registry_write(state,"Software\\Classes\\OpenC.Source","","OpenC source file",false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\Classes\\OpenC.Source\\DefaultIcon","",icon_path,false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\Classes\\OpenC.Source\\shell","","open",false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\Classes\\OpenC.Source\\shell\\open\\command","",open_command,false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\Classes\\.p\\OpenWithProgids","OpenC.Source","",true) { return false; }
    if !sh28_shell_registry_write(state,"Software\\OpenC\\Capabilities","ApplicationName","OpenC",false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\OpenC\\Capabilities","ApplicationDescription","OpenC programming language source",false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\OpenC\\Capabilities","ApplicationIcon",icon_path,false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\OpenC\\Capabilities\\FileAssociations",".p","OpenC.Source",false) { return false; }
    if !sh28_shell_registry_write(state,"Software\\RegisteredApplications","OpenC","Software\\OpenC\\Capabilities",false) { return false; }
    if sh28_shell_openc_name(executable) {
        if !sh28_shell_registry_write(state,"Software\\Classes\\Applications\\openc.exe","FriendlyAppName","OpenC",false) { return false; }
        if !sh28_shell_registry_write(state,"Software\\Classes\\Applications\\openc.exe\\DefaultIcon","",icon_path,false) { return false; }
        if !sh28_shell_registry_write(state,"Software\\Classes\\Applications\\openc.exe\\SupportedTypes",".p","",false) { return false; }
        if !sh28_shell_registry_write(state,"Software\\Classes\\Applications\\openc.exe\\shell\\open\\command","",open_command,false) { return false; }
    }
    if enable || unassociated {
        if !sh28_shell_registry_write(state,"Software\\Classes\\.p","","OpenC.Source",false) { return false; }
    }
    if sh28_shell_call(state.commit,1,state.transaction,0,0,0,0,0,0,0,0,0,0) == 0 { return false; }
    state.committed = true;
    usize shell;
    status opened = sh28_platform_library_open("shell32.dll",out shell);
    if opened.ok {
        usize notify = sh28_shell_symbol(shell,"SHChangeNotify");
        sh28_shell_call(notify,4,134217728,0,0,0,0,0,0,0,0,0,0);
        sh28_platform_library_close(shell);
    }
    return true;
}

// Ordinary registration preserves existing legacy defaults.
unsafe bool sh28_shell_register(text executable) {
    return sh28_shell_register_mode(executable,false);
}

// Explicit user consent may replace the ordinary .p default. Windows
// UserChoice remains untouched and can still take precedence over this value.
unsafe bool sh28_shell_enable(text executable) {
    return sh28_shell_register_mode(executable,true);
}

// Query the effective Windows open association; never changes registration.
unsafe bool sh28_shell_is_default(text executable) {
    if !sh28_shell_absolute(executable) { return false; }
    usize shlwapi;
    status opened = sh28_platform_library_open("shlwapi.dll",out shlwapi);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(shlwapi);
    usize query = sh28_shell_symbol(shlwapi,"AssocQueryStringW");
    if query == 0 { return false; }
    usize kernel;
    status opened_kernel = sh28_platform_library_open("kernel32.dll",out kernel);
    if !opened_kernel.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize compare = sh28_shell_symbol(kernel,"CompareStringOrdinal");
    if compare == 0 { return false; }
    ptr byte expected = sh28_platform_utf16(executable);
    if expected == null { return false; }
    scope memory.free(expected);
    ptr byte extension = sh28_platform_utf16(".p");
    if extension == null { return false; }
    scope memory.free(extension);
    ptr byte verb = sh28_platform_utf16("open");
    if verb == null { return false; }
    scope memory.free(verb);
    ptr byte associated = memory.alloc(65536);
    if associated == null { return false; }
    scope memory.free(associated);
    *(associated + 0) = cast(byte,0);
    *(associated + 1) = cast(byte,0);
    usize characters = 32768;
    usize result = sh28_shell_call(query,6,0,2,sh28_platform_word(extension),
        sh28_platform_word(verb),sh28_platform_word(associated),
        sh28_platform_word(reinterpret(ptr byte,&characters)),0,0,0,0,0) & 4294967295;
    if result != 0 || characters == 0 || characters > 32768 { return false; }
    usize length = 0;
    while length < characters {
        if *(associated + length * 2) == cast(byte,0) &&
            *(associated + length * 2 + 1) == cast(byte,0) { break; }
        length = length + 1;
    }
    if length == 0 || length == characters { return false; }
    // The returned string is bounded and terminated; UTF-16 conversion also
    // guarantees a terminator. CSTR_EQUAL is 2; API failure is zero.
    return sh28_shell_call(compare,5,sh28_platform_word(associated),length,
        sh28_platform_word(expected),4294967295,1,0,0,0,0,0,0) == 2;
}

// The ProgID, rather than a particular preview executable, owns this toggle.
unsafe bool sh28_shell_is_enabled() {
    usize shlwapi;
    status opened = sh28_platform_library_open("shlwapi.dll",out shlwapi);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(shlwapi);
    usize query = sh28_shell_symbol(shlwapi,"AssocQueryStringW");
    if query == 0 { return false; }
    usize kernel;
    status opened_kernel = sh28_platform_library_open("kernel32.dll",out kernel);
    if !opened_kernel.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize compare = sh28_shell_symbol(kernel,"CompareStringOrdinal");
    if compare == 0 { return false; }
    ptr byte expected = sh28_platform_utf16("OpenC.Source");
    if expected == null { return false; }
    scope memory.free(expected);
    ptr byte extension = sh28_platform_utf16(".p");
    if extension == null { return false; }
    scope memory.free(extension);
    ptr byte verb = sh28_platform_utf16("open");
    if verb == null { return false; }
    scope memory.free(verb);
    ptr byte associated = memory.alloc(65536);
    if associated == null { return false; }
    scope memory.free(associated);
    *(associated + 0) = cast(byte,0);
    *(associated + 1) = cast(byte,0);
    usize characters = 32768;
    usize result = sh28_shell_call(query,6,0,20,sh28_platform_word(extension),
        sh28_platform_word(verb),sh28_platform_word(associated),
        sh28_platform_word(reinterpret(ptr byte,&characters)),0,0,0,0,0) & 4294967295;
    if result != 0 || characters == 0 || characters > 32768 { return false; }
    usize length = 0;
    while length < characters {
        if *(associated + length * 2) == cast(byte,0) &&
            *(associated + length * 2 + 1) == cast(byte,0) { break; }
        length = length + 1;
    }
    if length == 0 || length == characters { return false; }
    // The returned string is bounded and terminated; UTF-16 conversion also
    // guarantees a terminator. CSTR_EQUAL is 2; API failure is zero.
    return sh28_shell_call(compare,5,sh28_platform_word(associated),length,
        sh28_platform_word(expected),4294967295,1,0,0,0,0,0,0) == 2;
}

unsafe bool sh28_shell_restore_previous(ref Sh28ShellRegistry state) {
    text backup="Software\\OpenC\\Association";
    Sh28ShellValue saved=sh28_shell_registry_read(state,backup,"BackupSaved");
    ptr byte saved_owner=reinterpret(ptr byte,&saved);
    scope sh28_shell_value_destroy(saved_owner);
    if saved.result == 0 { return false; }
    if saved.result == 1 { return sh28_shell_registry_remove(state,"Software\\Classes\\.p",""); }
    if !sh28_shell_value_dword(saved,1) { return false; }
    Sh28ShellValue present=sh28_shell_registry_read(state,backup,"PreviousPresent");
    ptr byte present_owner=reinterpret(ptr byte,&present);
    scope sh28_shell_value_destroy(present_owner);
    if sh28_shell_value_dword(present,0) {
        if !sh28_shell_registry_remove(state,"Software\\Classes\\.p","") { return false; }
    } else {
        if !sh28_shell_value_dword(present,1) { return false; }
        Sh28ShellValue kind=sh28_shell_registry_read(state,backup,"PreviousType");
        ptr byte kind_owner=reinterpret(ptr byte,&kind);
        scope sh28_shell_value_destroy(kind_owner);
        Sh28ShellValue previous=sh28_shell_registry_read(state,backup,"PreviousDefault");
        ptr byte previous_owner=reinterpret(ptr byte,&previous);
        scope sh28_shell_value_destroy(previous_owner);
        if kind.result != 2 || kind.kind != 4 || kind.length != 4 || previous.result != 2 || previous.kind != 3 { return false; }
        usize original_kind=cast(usize,*(kind.data)) | (cast(usize,*(kind.data+1)) << 8) |
            (cast(usize,*(kind.data+2)) << 16) | (cast(usize,*(kind.data+3)) << 24);
        if !sh28_shell_valid_default(original_kind,previous.data,previous.length) { return false; }
        if !sh28_shell_registry_raw(state,"Software\\Classes\\.p","",original_kind,previous.data,previous.length) { return false; }
    }
    if !sh28_shell_registry_remove(state,backup,"PreviousDefault") { return false; }
    if !sh28_shell_registry_remove(state,backup,"PreviousType") { return false; }
    if !sh28_shell_registry_remove(state,backup,"PreviousPresent") { return false; }
    return sh28_shell_registry_remove(state,backup,"BackupSaved");
}

// Mutation success is separate from the effective handler: UserChoice or a
// machine-wide OpenC default may still win. The GUI re-queries is_enabled().
unsafe bool sh28_shell_disable(text executable) {
    if !sh28_shell_file(executable) { return false; }
    Sh28ShellRegistry state = Sh28ShellRegistry{advapi=0,ktm=0,kernel=0,transaction=0,create_key=0,open_key=0,set_value=0,query_value=0,close_key=0,commit=0,rollback=0,close_handle=0,open_merged=0,committed=false};
    ptr byte state_owner=reinterpret(ptr byte,&state);
    scope sh28_shell_registry_destroy(state_owner);
    if !sh28_shell_registry_begin(state) { return false; }
    Sh28ShellValue current=sh28_shell_registry_read(state,"Software\\Classes\\.p","");
    ptr byte current_owner=reinterpret(ptr byte,&current);
    scope sh28_shell_value_destroy(current_owner);
    if current.result == 0 { return false; }
    // Restore only an owned default. Candidate cleanup must also run when an
    // earlier disable already removed it; never replace another app's default.
    if sh28_shell_value_is_ours(current) {
        if !sh28_shell_restore_previous(state) { return false; }
    }
    // Windows can auto-select the sole retained candidate from either list.
    // Remove only our named value, retaining every other application and key.
    if !sh28_shell_registry_remove(state,"Software\\Classes\\.p\\OpenWithProgids","OpenC.Source") { return false; }
    if !sh28_shell_registry_remove(state,"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\FileExts\\.p\\OpenWithProgids","OpenC.Source") { return false; }
    if sh28_shell_call(state.commit,1,state.transaction,0,0,0,0,0,0,0,0,0,0) == 0 { return false; }
    state.committed=true;
    sh28_shell_notify();
    return true;
}
