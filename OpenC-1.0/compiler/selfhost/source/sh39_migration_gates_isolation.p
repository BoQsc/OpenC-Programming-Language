import system.memory;
import system.text;

struct Sh39MigrationIsolation {
    usize kernel;
    usize security;
    usize profiles;
    ptr byte api;
    ptr byte sid;
    ptr byte name;
    ptr byte attributes;
    ptr byte values;
    bool profile_created;
    bool attributes_initialized;
    bool root_created;
    bool root_granted;
    bool ok;
}

text sh39_migration_isolation_export(usize index) {
    if index == 0 { return "CreateAppContainerProfile"; }
    if index == 1 { return "DeleteAppContainerProfile"; }
    if index == 2 { return "FreeSid"; }
    if index == 3 { return "ConvertSidToStringSidW"; }
    if index == 4 { return "InitializeProcThreadAttributeList"; }
    if index == 5 { return "UpdateProcThreadAttribute"; }
    if index == 6 { return "DeleteProcThreadAttributeList"; }
    return "";
}

unsafe usize sh39_migration_isolation_call(ref Sh39MigrationIsolation value, usize index, ptr byte arguments, usize count) {
    if value.api == null || index >= 7 || count > 8 { return 0; }
    usize address = memory.load_usize(value.api + index * 8);
    if address == 0 { return 0; }
    return sh28_platform_call(address, arguments, count);
}

unsafe bool sh39_migration_isolation_end(ref Sh39MigrationIsolation value) {
    bool cleaned = true;
    if value.attributes_initialized {
        usize[1] arguments = {sh28_address(value.attributes)};
        sh39_migration_isolation_call(value, 6, reinterpret(ptr byte, &arguments), 1);
        value.attributes_initialized = false;
    }
    memory.free(value.attributes); value.attributes = null;
    memory.free(value.values); value.values = null;
    if value.profile_created {
        usize[1] arguments = {sh28_address(value.name)};
        cleaned = (sh39_migration_isolation_call(value, 1, reinterpret(ptr byte, &arguments), 1) & 4294967295) == 0;
        if cleaned { value.profile_created = false; }
        else { return false; }
    }
    if value.sid != null {
        usize[1] arguments = {sh28_address(value.sid)};
        bool freed = sh39_migration_isolation_call(value, 2, reinterpret(ptr byte, &arguments), 1) == 0;
        if !freed { return false; } value.sid = null;
    }
    memory.free(value.name); value.name = null;
    memory.free(value.api); value.api = null;
    sh28_platform_library_close(value.profiles); value.profiles = 0;
    sh28_platform_library_close(value.security); value.security = 0;
    sh28_platform_library_close(value.kernel); value.kernel = 0;
    value.ok = false; return cleaned;
}

unsafe void sh39_migration_isolation_destroy_owner(ptr byte owner) {
    if owner == null { return; }
    ref Sh39MigrationIsolation value = *reinterpret(ptr Sh39MigrationIsolation, owner);
    sh39_migration_isolation_end(value);
}

unsafe bool sh39_migration_isolation_grant(ref Sh39MigrationIsolation value, ref Sh39FilesHost host, text directory) {
    if !value.profile_created || !value.root_created || !sh39_migration_only(host, directory, "") { return false; }
    usize sid_text = 0; usize[2] arguments = {sh28_address(value.sid), sh28_address(reinterpret(ptr byte, &sid_text))};
    if sh39_migration_isolation_call(value, 3, reinterpret(ptr byte, &arguments), 2) == 0 || sid_text == 0 { return false; }
    ptr byte sid = sh28_pointer(sid_text); usize length = 0;
    while length < 256 && (*(sid + length * 2) != cast(byte, 0) || *(sid + length * 2 + 1) != cast(byte, 0)) { length = length + 1; }
    DBuffer descriptor = d_buffer_create(1024);
    d_put(descriptor, "D:P(A;OICI;FA;;;OW)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;FA;;;");
    usize cursor = 0; bool valid = length > 8 && length < 256;
    while cursor < length {
        u8 character = cast(u8, *(sid + cursor * 2));
        if *(sid + cursor * 2 + 1) != cast(byte, 0) || !((character >= 48 && character <= 57) || character == 83 || character == 45) { valid = false; }
        d_put_byte(descriptor, character); cursor = cursor + 1;
    }
    sh39_files_os(host, 17, sid_text, 0, 0, 0, 0, 0, 0, 0);
    d_put(descriptor, ")S:(ML;OICI;NW;;;LW)");
    ptr byte encoded = null; ptr byte path = null;
    if valid && descriptor.ok { encoded = sh28_platform_utf16(d_buffer_text(descriptor)); path = sh28_platform_utf16(directory); }
    d_buffer_destroy(descriptor); usize native_descriptor = 0; bool applied = false;
    if encoded != null && path != null {
        bool converted = sh39_files_os(host, 22, sh28_address(encoded), 1, sh28_address(reinterpret(ptr byte, &native_descriptor)), 0, 0, 0, 0, 0) != 0;
        if converted && native_descriptor != 0 {
            applied = sh39_files_os(host, 21, sh28_address(path), 2147483668, native_descriptor, 0, 0, 0, 0, 0) != 0;
        }
    }
    if native_descriptor != 0 { sh39_files_os(host, 17, native_descriptor, 0, 0, 0, 0, 0, 0, 0); }
    memory.free(encoded); memory.free(path); value.root_granted = applied; return applied;
}

unsafe Sh39MigrationIsolation sh39_migration_isolation_create(text directory) {
    Sh39MigrationIsolation value = Sh39MigrationIsolation{kernel = 0, security = 0, profiles = 0, api = null, sid = null,
        name = null, attributes = null, values = null, profile_created = false, attributes_initialized = false, root_created = false, root_granted = false, ok = false};
    value.api = memory.alloc(56); if value.api == null { return value; }
    usize cursor = 0; while cursor < 56 { *(value.api + cursor) = cast(byte, 0); cursor = cursor + 1; }
    usize library; status kernel = sh28_platform_library_open("kernel32.dll", out library); if !kernel.ok { return value; } value.kernel = library;
    status security = sh28_platform_library_open("advapi32.dll", out library); if !security.ok { return value; } value.security = library;
    status profiles = sh28_platform_library_open("userenv.dll", out library); if !profiles.ok { return value; } value.profiles = library;
    cursor = 0;
    while cursor < 7 {
        usize module = value.kernel; if cursor < 2 { module = value.profiles; } else if cursor < 4 { module = value.security; }
        usize address; status found = sh28_platform_symbol(module, sh39_migration_isolation_export(cursor), out address); if !found.ok { return value; }
        memory.store_usize(value.api + cursor * 8, address); cursor = cursor + 1;
    }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    if !host.ok || text.byte_length(directory) < 4 || !sh39_capture_text_valid(directory) || !sh39_files_mkdir(host, directory) { return value; }
    value.root_created = true;
    DBuffer bytes = d_buffer_create(text.byte_length(directory) + 1); d_put(bytes, directory); DBuffer digest = d_buffer_create(65);
    winmd_sha256_hex(bytes.data, bytes.length, digest); d_buffer_destroy(bytes);
    DBuffer profile = d_buffer_create(65); d_put(profile, "openc.sh39.migration.");
    if digest.ok && digest.length == 64 { d_put(profile, sh39_library_slice(d_buffer_text(digest), 0, 32)); } else { profile.ok = false; }
    d_buffer_destroy(digest); if profile.ok { value.name = sh28_platform_utf16(d_buffer_text(profile)); } d_buffer_destroy(profile);
    if value.name == null { return value; }
    usize sid_address = 0;
    usize[6] create_arguments = {sh28_address(value.name), sh28_address(value.name), sh28_address(value.name), 0, 0, sh28_address(reinterpret(ptr byte, &sid_address))};
    usize created = sh39_migration_isolation_call(value, 0, reinterpret(ptr byte, &create_arguments), 6) & 4294967295;
    value.sid = sh28_pointer(sid_address); if created != 0 || value.sid == null { return value; } value.profile_created = true;
    if !sh39_migration_isolation_grant(value, host, directory) { return value; }
    usize required = 0; usize[4] initialize_arguments = {0, 3, 0, sh28_address(reinterpret(ptr byte, &required))};
    sh39_files_os(host, 24, 0, 0, 0, 0, 0, 0, 0, 0);
    usize sized = sh39_migration_isolation_call(value, 4, reinterpret(ptr byte, &initialize_arguments), 4);
    if sized != 0 || sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0) != 122 || required == 0 || required > 65536 { return value; }
    value.attributes = memory.alloc(required); value.values = memory.alloc(32); if value.attributes == null || value.values == null { return value; }
    cursor = 0; while cursor < 32 { *(value.values + cursor) = cast(byte, 0); cursor = cursor + 1; }
    initialize_arguments[0] = sh28_address(value.attributes);
    if sh39_migration_isolation_call(value, 4, reinterpret(ptr byte, &initialize_arguments), 4) == 0 { return value; } value.attributes_initialized = true;
    memory.store_usize(value.values, sh28_address(value.sid)); sh28_u32(value.values, 24, 1);
    usize[7] update_arguments = {sh28_address(value.attributes), 0, 131081, sh28_address(value.values), 24, 0, 0};
    if sh39_migration_isolation_call(value, 5, reinterpret(ptr byte, &update_arguments), 7) == 0 { return value; }
    update_arguments[2] = 131086; update_arguments[3] = sh28_address(value.values + 24); update_arguments[4] = 4;
    if sh39_migration_isolation_call(value, 5, reinterpret(ptr byte, &update_arguments), 7) == 0 { return value; }
    value.ok = true; return value;
}

unsafe bool sh39_migration_environment_entry(ref DBuffer block, text name, text value) {
    DBuffer entry = d_buffer_create(text.byte_length(name) + text.byte_length(value) + 2);
    d_put(entry, name); d_put_byte(entry, 61); d_put(entry, value);
    ptr byte wide = null; if entry.ok { wide = sh28_platform_utf16(d_buffer_text(entry)); } d_buffer_destroy(entry);
    if wide == null { return false; } usize units = 0;
    while units < 32768 && (*(wide + units * 2) != cast(byte, 0) || *(wide + units * 2 + 1) != cast(byte, 0)) { units = units + 1; }
    bool okay = units < 32768 && block.length + (units + 1) * 2 <= 65534;
    if okay { d_put_raw(block, wide, (units + 1) * 2); } memory.free(wide); return okay && block.ok;
}

unsafe bool sh39_migration_environment(text directory, ref DBuffer block) {
    if block.length != 0 || !sh39_capture_text_valid(directory) { return false; }
    Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
    if !host.ok { return false; }
    usize address; status found = sh28_platform_symbol(host.kernel, "GetWindowsDirectoryW", out address); if !found.ok { return false; }
    ptr byte system = memory.alloc(65536); if system == null { return false; } scope memory.free(system);
    usize[2] arguments = {sh28_address(system), 32768}; usize units = sh28_platform_call(address, reinterpret(ptr byte, &arguments), 2);
    if units == 0 || units >= 32768 { return false; }
    DBuffer windows = d_buffer_create(131073); ptr byte windows_owner = reinterpret(ptr byte, &windows); scope d_buffer_destroy_owner(windows_owner);
    usize length = sh39_files_os(host, 18, 65001, 128, sh28_address(system), units, sh28_address(windows.data), 131072, 0, 0);
    if length == 0 || length > 131072 { return false; } windows.length = length;
    text[15] names = {"APPDATA", "COMSPEC", "LOCALAPPDATA", "OPENC_HOME", "OPENC_ROOT", "PATH", "PATHEXT", "PSModulePath", "PYTHONHOME", "PYTHONPATH", "SystemRoot", "TEMP", "TMP", "USERPROFILE", "WINDIR"};
    usize index = 0; bool okay = true;
    while index < 15 && okay {
        text value = "";
        if index == 0 || index == 2 || index == 11 || index == 12 || index == 13 { value = directory; }
        if index == 6 { value = ".EXE"; }
        if index == 10 || index == 14 { value = d_buffer_text(windows); }
        okay = sh39_migration_environment_entry(block, names[index], value); index = index + 1;
    }
    d_put_byte(block, 0); d_put_byte(block, 0); return okay && block.ok && block.length <= 65536;
}
