import system.file;
import system.memory;
import system.path;
import system.text;

struct Sh39FilesHost { usize kernel; usize security; ptr byte api; bool ok; }
struct Sh39FilesAcl { ptr byte original; text path; usize control; bool changed; }
struct Sh39FilesEnvironment { DBuffer helper; DBuffer value; DBuffer missing; bool had_helper; bool had_value; bool had_missing; bool active; }

text sh39_files_api_name(usize index) {
    if index == 0 { return "CreateDirectoryW"; }
    if index == 1 { return "GetFileAttributesW"; }
    if index == 2 { return "FindFirstFileW"; }
    if index == 3 { return "FindNextFileW"; }
    if index == 4 { return "FindClose"; }
    if index == 5 { return "CreateFileW"; }
    if index == 6 { return "CloseHandle"; }
    if index == 7 { return "GetFileSizeEx"; }
    if index == 8 { return "ReadFile"; }
    if index == 9 { return "WriteFile"; }
    if index == 10 { return "GetFileInformationByHandle"; }
    if index == 11 { return "CreateHardLinkW"; }
    if index == 12 { return "GetLastError"; }
    if index == 13 { return "DeleteFileW"; }
    if index == 14 { return "RemoveDirectoryW"; }
    if index == 15 { return "GetEnvironmentVariableW"; }
    if index == 16 { return "SetEnvironmentVariableW"; }
    if index == 17 { return "LocalFree"; }
    if index == 18 { return "WideCharToMultiByte"; }
    if index == 19 { return "GetFullPathNameW"; }
    if index == 20 { return "GetFileSecurityW"; }
    if index == 21 { return "SetFileSecurityW"; }
    if index == 22 { return "ConvertStringSecurityDescriptorToSecurityDescriptorW"; }
    if index == 23 { return "GetSecurityDescriptorControl"; }
    if index == 24 { return "SetLastError"; }
    if index == 25 { return "CompareStringOrdinal"; }
    return "";
}

usize sh39_files_api_arity(usize index) {
    if index == 0 || index == 2 || index == 3 || index == 7 || index == 10 || index == 16 { return 2; }
    if index == 1 || index == 4 || index == 6 || index == 13 || index == 14 || index == 17 || index == 24 { return 1; }
    if index == 5 { return 7; }
    if index == 8 || index == 9 || index == 20 || index == 25 { return 5; }
    if index == 11 || index == 15 || index == 21 || index == 23 { return 3; }
    if index == 18 { return 8; }
    if index == 19 || index == 22 { return 4; }
    return 0;
}

unsafe Sh39FilesHost sh39_files_host() {
    Sh39FilesHost host = Sh39FilesHost{kernel = 0, security = 0, api = memory.alloc(208), ok = false};
    if host.api == null { return host; }
    usize kernel; status first = sh28_platform_library_open("kernel32.dll", out kernel); if !first.ok { return host; }
    host.kernel = kernel;
    usize security; status second = sh28_platform_library_open("advapi32.dll", out security); if !second.ok { return host; }
    host.security = security; usize index = 0;
    while index < 26 {
        usize library = kernel; if index >= 20 && index <= 23 { library = security; }
        usize address; status resolved = sh28_platform_symbol(library, sh39_files_api_name(index), out address);
        if !resolved.ok { return host; }
        memory.store_usize(host.api + index * 8, address); index = index + 1;
    }
    host.ok = true; return host;
}

unsafe void sh39_files_host_destroy(ptr byte owner) {
    ref Sh39FilesHost host = *reinterpret(ptr Sh39FilesHost, owner);
    sh28_platform_library_close(host.security); sh28_platform_library_close(host.kernel); memory.free(host.api);
}

unsafe usize sh39_files_os(ref Sh39FilesHost host, usize index, usize first, usize second, usize third, usize fourth, usize fifth, usize sixth, usize seventh, usize eighth) {
    if !host.ok || index >= 26 { return 0; }
    usize[8] arguments = {first, second, third, fourth, fifth, sixth, seventh, eighth};
    return sh28_platform_call(memory.load_usize(host.api + index * 8), reinterpret(ptr byte, &arguments), sh39_files_api_arity(index));
}

unsafe usize sh39_files_word(ptr byte data) { return sh28_platform_word(data); }

unsafe void sh39_files_close(ref Sh39FilesHost host, usize handle) {
    if handle != 0 && handle != ~cast(usize, 0) { sh39_files_os(host, 6, handle, 0, 0, 0, 0, 0, 0, 0); }
}

unsafe usize sh39_files_open(ref Sh39FilesHost host, text filename, usize access, usize sharing, usize disposition) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return 0; }
    usize result = sh39_files_os(host, 5, sh39_files_word(wide), access, sharing, 0, disposition, 128, 0, 0);
    memory.free(wide); if result == ~cast(usize, 0) { return 0; } return result;
}

unsafe usize sh39_files_attributes(ref Sh39FilesHost host, text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return 4294967295; }
    usize result = sh39_files_os(host, 1, sh39_files_word(wide), 0, 0, 0, 0, 0, 0, 0) & 4294967295;
    memory.free(wide); return result;
}

unsafe bool sh39_files_mkdir(ref Sh39FilesHost host, text filename) {
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return false; }
    usize result = sh39_files_os(host, 0, sh39_files_word(wide), 0, 0, 0, 0, 0, 0, 0); memory.free(wide); return result != 0;
}

unsafe DBuffer sh39_files_read(ref Sh39FilesHost host, text filename, usize limit) {
    DBuffer result = d_buffer_create(1); result.ok = false;
    usize handle = sh39_files_open(host, filename, 2147483648, 7, 3); if handle == 0 { return result; }
    usize length = 0;
    bool okay = sh39_files_os(host, 7, handle, sh39_files_word(reinterpret(ptr byte, &length)), 0, 0, 0, 0, 0, 0) != 0 && length <= limit;
    if okay {
        d_buffer_destroy(result); result = d_buffer_create(length + 1); okay = result.data != null;
        while okay && result.length < length {
            usize count = length - result.length; if count > 32768 { count = 32768; } u32 received = 0;
            okay = sh39_files_os(host, 8, handle, sh39_files_word(result.data + result.length), count, sh39_files_word(reinterpret(ptr byte, &received)), 0, 0, 0, 0) != 0;
            if received == 0 || cast(usize, received) > count { okay = false; }
            if okay { result.length = result.length + cast(usize, received); }
        }
    }
    sh39_files_close(host, handle); result.ok = okay; return result;
}

unsafe bool sh39_files_write(ref Sh39FilesHost host, text filename, ref DBuffer contents) {
    if !contents.ok { return false; }
    usize handle = sh39_files_open(host, filename, 1073741824, 7, 1); if handle == 0 { return false; }
    usize cursor = 0; bool okay = true;
    while okay && cursor < contents.length {
        usize count = contents.length - cursor; if count > 32768 { count = 32768; } u32 written = 0;
        okay = sh39_files_os(host, 9, handle, sh39_files_word(contents.data + cursor), count, sh39_files_word(reinterpret(ptr byte, &written)), 0, 0, 0, 0) != 0;
        if written == 0 || cast(usize, written) > count { okay = false; }
        if okay { cursor = cursor + cast(usize, written); }
    }
    sh39_files_close(host, handle); return okay;
}

unsafe bool sh39_files_digest(ref Sh39FilesHost host, text filename, usize limit, ref DBuffer digest, ref usize bytes) {
    DBuffer source = sh39_files_read(host, filename, limit); bytes = source.length;
    if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    bool okay = source.ok && digest.ok && digest.length == 64; d_buffer_destroy(source); return okay;
}

unsafe bool sh39_files_same(ref DBuffer first, ref DBuffer second) {
    if !first.ok || !second.ok || first.length != second.length { return false; }
    usize index = 0; while index < first.length { if *(first.data + index) != *(second.data + index) { return false; } index = index + 1; } return true;
}

unsafe usize sh39_files_u32(ptr byte data) {
    usize result = 0; usize cursor = 4;
    while cursor != 0 { cursor = cursor - 1; result = result * 256 + cast(usize, *(data + cursor)); } return result;
}

unsafe bool sh39_files_same_path(ref Sh39FilesHost host, text first, text second) {
    ptr byte from = sh28_platform_path_utf16(first); ptr byte to = sh28_platform_path_utf16(second);
    ptr byte paths = memory.alloc(131072); bool okay = from != null && to != null && paths != null;
    if okay {
        usize left = sh39_files_os(host, 19, sh39_files_word(from), 32768, sh39_files_word(paths), 0, 0, 0, 0, 0);
        usize right = sh39_files_os(host, 19, sh39_files_word(to), 32768, sh39_files_word(paths + 65536), 0, 0, 0, 0, 0);
        okay = left > 0 && left < 32768 && right > 0 && right < 32768;
        if okay { okay = sh39_files_os(host, 25, sh39_files_word(paths), 4294967295, sh39_files_word(paths + 65536), 4294967295, 1, 0, 0, 0) == 2; }
    }
    memory.free(paths); memory.free(from); memory.free(to); return okay;
}

unsafe bool sh39_files_link(ref Sh39FilesHost host, text existing, text alias) {
    ptr byte from = sh28_platform_path_utf16(existing); ptr byte to = sh28_platform_path_utf16(alias);
    bool okay = from != null && to != null;
    if okay { okay = sh39_files_os(host, 11, sh39_files_word(to), sh39_files_word(from), 0, 0, 0, 0, 0, 0) != 0; }
    memory.free(from); memory.free(to); return okay;
}

unsafe bool sh39_files_same_identity(ref Sh39FilesHost host, text first, text second) {
    usize left = sh39_files_open(host, first, 128, 7, 3); usize right = sh39_files_open(host, second, 128, 7, 3);
    ptr byte information = memory.alloc(104); bool okay = left != 0 && right != 0 && information != null;
    if okay {
        okay = sh39_files_os(host, 10, left, sh39_files_word(information), 0, 0, 0, 0, 0, 0) != 0 &&
            sh39_files_os(host, 10, right, sh39_files_word(information + 52), 0, 0, 0, 0, 0, 0) != 0;
        if okay { okay = sh39_files_u32(information + 28) == sh39_files_u32(information + 80) &&
            sh39_files_u32(information + 44) == sh39_files_u32(information + 96) &&
            sh39_files_u32(information + 48) == sh39_files_u32(information + 100); }
    }
    memory.free(information); sh39_files_close(host, left); sh39_files_close(host, right); return okay;
}

unsafe bool sh39_files_acl_begin(ref Sh39FilesHost host, text filename, bool reading, ref Sh39FilesAcl saved) {
    saved.original = null; saved.path = filename; saved.control = 0; saved.changed = false;
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    u32 required = 0;
    sh39_files_os(host, 20, sh39_files_word(wide), 4, 0, 0, sh39_files_word(reinterpret(ptr byte, &required)), 0, 0, 0);
    if required == 0 || required > 1048576 { return false; }
    saved.original = memory.alloc(cast(usize, required)); if saved.original == null { return false; }
    if sh39_files_os(host, 20, sh39_files_word(wide), 4, sh39_files_word(saved.original), cast(usize, required), sh39_files_word(reinterpret(ptr byte, &required)), 0, 0, 0) == 0 { return false; }
    u16 control = 0; u32 revision = 0;
    if sh39_files_os(host, 23, sh39_files_word(saved.original), sh39_files_word(reinterpret(ptr byte, &control)), sh39_files_word(reinterpret(ptr byte, &revision)), 0, 0, 0, 0, 0) == 0 { return false; }
    saved.control = cast(usize, control);
    text sddl = "D:P(D;;0x2;;;WD)(A;;FA;;;WD)"; if reading { sddl = "D:P(D;;0x1;;;WD)(A;;FA;;;WD)"; }
    ptr byte encoded = sh28_platform_utf16(sddl); if encoded == null { return false; }
    usize descriptor = 0;
    bool converted = sh39_files_os(host, 22, sh39_files_word(encoded), 1, sh39_files_word(reinterpret(ptr byte, &descriptor)), 0, 0, 0, 0, 0) != 0;
    memory.free(encoded); if !converted || descriptor == 0 { return false; }
    saved.changed = sh39_files_os(host, 21, sh39_files_word(wide), 2147483652, descriptor, 0, 0, 0, 0, 0) != 0;
    sh39_files_os(host, 17, descriptor, 0, 0, 0, 0, 0, 0, 0); return saved.changed;
}

unsafe bool sh39_files_acl_end(ref Sh39FilesHost host, ref Sh39FilesAcl saved) {
    bool okay = true;
    if saved.changed {
        ptr byte wide = sh28_platform_path_utf16(saved.path); okay = wide != null;
        usize flags = 536870916; if (saved.control & 4096) != 0 { flags = 2147483652; }
        if okay { okay = sh39_files_os(host, 21, sh39_files_word(wide), flags, sh39_files_word(saved.original), 0, 0, 0, 0, 0) != 0; }
        memory.free(wide);
    }
    memory.free(saved.original); saved.original = null; saved.changed = false; return okay;
}

unsafe bool sh39_files_environment_get(ref Sh39FilesHost host, text name, ref DBuffer saved, ref bool existed) {
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return false; } scope memory.free(wide);
    ptr byte contents = memory.alloc(65536); if contents == null { return false; }
    sh39_files_os(host, 24, 0, 0, 0, 0, 0, 0, 0, 0);
    usize count = sh39_files_os(host, 15, sh39_files_word(wide), sh39_files_word(contents), 32768, 0, 0, 0, 0, 0);
    usize error = sh39_files_os(host, 12, 0, 0, 0, 0, 0, 0, 0, 0);
    bool okay = count < 32768 && (count != 0 || error == 203 || error == 0);
    existed = count != 0 || error == 0;
    if okay && existed { d_put_raw(saved, contents, (count + 1) * 2); }
    memory.free(contents); return okay && saved.ok;
}

unsafe bool sh39_files_environment_set(ref Sh39FilesHost host, text name, ptr byte value) {
    ptr byte wide = sh28_platform_utf16(name); if wide == null { return false; }
    bool okay = sh39_files_os(host, 16, sh39_files_word(wide), sh39_files_word(value), 0, 0, 0, 0, 0, 0) != 0; memory.free(wide); return okay;
}

unsafe bool sh39_files_environment_restore(ref Sh39FilesHost host, text name, ref DBuffer saved, bool existed) {
    bool valid = saved.ok && ((!existed && saved.length == 0) ||
        (existed && saved.length >= 2 && saved.length % 2 == 0 && *(saved.data + saved.length - 1) == cast(byte, 0) && *(saved.data + saved.length - 2) == cast(byte, 0)));
    ptr byte original = null; if existed { original = saved.data; }
    valid = valid && sh39_files_environment_set(host, name, original);
    DBuffer observed = d_buffer_create(65536); bool present = false;
    valid = valid && sh39_files_environment_get(host, name, observed, present) && present == existed && sh39_library_same(saved, observed);
    d_buffer_destroy(observed); return valid;
}

unsafe bool sh39_files_environment_begin(ref Sh39FilesHost host, text helper, ref Sh39FilesEnvironment saved) {
    bool okay = sh39_files_environment_get(host, "SH37_HELPER", saved.helper, saved.had_helper) &&
        sh39_files_environment_get(host, "SH37_VALUE", saved.value, saved.had_value) &&
        sh39_files_environment_get(host, "SH37_MISSING_9779345", saved.missing, saved.had_missing);
    if !okay { return false; } saved.active = true;
    ptr byte helper_value = sh28_platform_utf16(helper); ptr byte value = sh28_platform_utf16("value 世界🙂");
    okay = helper_value != null && value != null;
    if okay { okay = sh39_files_environment_set(host, "SH37_HELPER", helper_value) && sh39_files_environment_set(host, "SH37_VALUE", value) && sh39_files_environment_set(host, "SH37_MISSING_9779345", null); }
    memory.free(helper_value); memory.free(value); return okay;
}

unsafe bool sh39_files_environment_end(ref Sh39FilesHost host, ref Sh39FilesEnvironment saved) {
    bool okay = true;
    if saved.active {
        ptr byte helper = null; if saved.had_helper { helper = saved.helper.data; }
        ptr byte value = null; if saved.had_value { value = saved.value.data; }
        ptr byte missing = null; if saved.had_missing { missing = saved.missing.data; }
        bool first = sh39_files_environment_set(host, "SH37_HELPER", helper);
        bool second = sh39_files_environment_set(host, "SH37_VALUE", value);
        bool third = sh39_files_environment_set(host, "SH37_MISSING_9779345", missing); okay = first && second && third;
    }
    d_buffer_destroy(saved.helper); d_buffer_destroy(saved.value); d_buffer_destroy(saved.missing); saved.active = false; return okay;
}
