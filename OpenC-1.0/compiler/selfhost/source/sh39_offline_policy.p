import system.io;
import system.memory;
import system.text;

unsafe usize mi_probe_api(usize library, text symbol, ptr byte arguments, usize count) {
    usize address; status resolved = sh28_platform_symbol(library, symbol, out address);
    if !resolved.ok { return 4294967295; }
    return sh28_platform_call(address, arguments, count);
}

unsafe bool mi_probe_empty_bstr(usize automation, ptr byte string) {
    if string == null { return true; }
    usize[1] arguments = {sh28_address(string)};
    return mi_probe_api(automation, "SysStringLen", reinterpret(ptr byte, &arguments), 1) == 0;
}

unsafe bool mi_probe_empty_variant(usize automation, ptr byte value, bool allow_array) {
    usize type = sh39_host_number(value, 0, 2);
    if type == 0 || type == 1 { return true; }
    if type == 8 { return mi_probe_empty_bstr(automation, sh28_platform_pointer(memory.load_usize(value + 8))); }
    if !allow_array || (type != 8200 && type != 8204) { return false; }
    usize array = memory.load_usize(value + 8); if array == 0 { return false; }
    usize[3] arguments = {array, 0, 0};
    if mi_probe_api(automation, "SafeArrayGetDim", reinterpret(ptr byte, &arguments), 1) != 1 { return false; }
    i32 lower = 0; i32 upper = 0;
    arguments[1] = 1; arguments[2] = sh28_address(reinterpret(ptr byte, &lower));
    if mi_probe_api(automation, "SafeArrayGetLBound", reinterpret(ptr byte, &arguments), 3) != 0 { return false; }
    arguments[2] = sh28_address(reinterpret(ptr byte, &upper));
    if mi_probe_api(automation, "SafeArrayGetUBound", reinterpret(ptr byte, &arguments), 3) != 0 { return false; }
    if upper < lower { return cast(i64, upper) + 1 == cast(i64, lower); }
    if cast(i64, upper) - cast(i64, lower) > 4095 { return false; }
    ptr byte element = memory.alloc(24); if element == null { return false; } scope memory.free(element);
    i64 position = lower; bool okay = true;
    while okay && position <= upper {
        sh39_network_clear(element, 24); i32 index = cast(i32, position);
        arguments[1] = sh28_address(reinterpret(ptr byte, &index)); arguments[2] = sh28_address(element);
        usize result = mi_probe_api(automation, "SafeArrayGetElement", reinterpret(ptr byte, &arguments), 3);
        if result != 0 { okay = false; }
        else if type == 8200 {
            ptr byte string = sh28_platform_pointer(memory.load_usize(element)); okay = mi_probe_empty_bstr(automation, string);
            usize[1] release = {sh28_address(string)}; mi_probe_api(automation, "SysFreeString", reinterpret(ptr byte, &release), 1);
        } else {
            okay = mi_probe_empty_variant(automation, element, false);
            usize[1] release = {sh28_address(element)};
            if mi_probe_api(automation, "VariantClear", reinterpret(ptr byte, &release), 1) != 0 { okay = false; }
        }
        position = position + 1;
    }
    return okay;
}

unsafe void mi_probe_policy_close(ptr byte state) {
    usize policy = memory.load_usize(state + 16);
    if policy != 0 {
        usize[1] arguments = {policy}; mi_probe_method(sh28_platform_pointer(policy), 0, 2, reinterpret(ptr byte, &arguments), 1);
    }
    usize ole = memory.load_usize(state);
    if memory.load_usize(state + 24) != 0 { mi_probe_api(ole, "CoUninitialize", null, 0); }
    usize automation = memory.load_usize(state + 8);
    if automation != 0 { sh28_platform_library_close(automation); }
    if ole != 0 { sh28_platform_library_close(ole); }
    memory.free(state);
}

unsafe bool mi_probe_policy(ref usize actual_mask, ref bool changed, ref DBuffer raw) {
    ptr byte state = memory.alloc(96); if state == null { return false; } sh39_network_clear(state, 96); scope mi_probe_policy_close(state);
    usize ole; status loaded = sh28_platform_library_open("ole32.dll", out ole); if !loaded.ok { return false; } memory.store_usize(state, ole);
    usize automation; status automation_loaded = sh28_platform_library_open("oleaut32.dll", out automation); if !automation_loaded.ok { return false; } memory.store_usize(state + 8, automation);
    usize[5] arguments = {0, 2, 0, 0, 0};
    usize result = mi_probe_api(ole, "CoInitializeEx", reinterpret(ptr byte, &arguments), 2) & 4294967295;
    if result == 0 || result == 1 { memory.store_usize(state + 24, 1); }
    else if result != 2147549446 { return false; }
    ptr byte class_id = sh28_platform_utf16("{E2B3C97F-6AE1-41AC-817A-F6F92166D7DD}");
    ptr byte interface_id = sh28_platform_utf16("{98325047-C671-4174-8D81-DEFCD3F03186}");
    if class_id == null || interface_id == null { memory.free(class_id); memory.free(interface_id); return false; }
    scope memory.free(class_id); scope memory.free(interface_id);
    arguments[0] = sh28_address(class_id); arguments[1] = sh28_address(state + 32);
    if mi_probe_api(ole, "CLSIDFromString", reinterpret(ptr byte, &arguments), 2) != 0 { return false; }
    arguments[0] = sh28_address(interface_id); arguments[1] = sh28_address(state + 48);
    if mi_probe_api(ole, "CLSIDFromString", reinterpret(ptr byte, &arguments), 2) != 0 { return false; }
    arguments[0] = sh28_address(state + 32); arguments[1] = 0; arguments[2] = 1; arguments[3] = sh28_address(state + 48); arguments[4] = sh28_address(state + 16);
    result = mi_probe_api(ole, "CoCreateInstance", reinterpret(ptr byte, &arguments), 5) & 4294967295;
    usize policy = memory.load_usize(state + 16); if result != 0 || policy == 0 { return false; }
    arguments[0] = policy; arguments[1] = sh28_address(state + 64);
    result = mi_probe_method(sh28_platform_pointer(policy), 0, 7, reinterpret(ptr byte, &arguments), 2);
    usize mask = sh39_host_number(state, 64, 4);
    mi_policy_observe(raw, "CurrentProfileTypes", "LONG", mask, result);
    if result != 0 || mask < 1 || mask > 7 { return false; }
    usize bit = 1; bool okay = true;
    while okay && bit <= 4 {
        if (mask & bit) != 0 {
            sh39_network_clear(state + 72, 24); arguments[0] = policy; arguments[1] = bit; arguments[2] = sh28_address(state + 72);
            result = mi_probe_method(sh28_platform_pointer(policy), 0, 8, reinterpret(ptr byte, &arguments), 3);
            usize enabled = sh39_host_number(state, 72, 2);
            mi_policy_observe(raw, "FirewallEnabled", "VARIANT_BOOL", enabled, result);
            okay = result == 0 && enabled == 65535;
            sh39_network_clear(state + 72, 24);
            result = mi_probe_method(sh28_platform_pointer(policy), 0, 10, reinterpret(ptr byte, &arguments), 3);
            usize type = sh39_host_number(state, 72, 2);
            bool empty = result == 0 && mi_probe_empty_variant(automation, state + 72, true);
            mi_policy_observe(raw, "ExcludedInterfaces.vt", "VARTYPE", type, result);
            mi_policy_observe(raw, "ExcludedInterfaces.proven_empty", "bool", cast(usize, empty), result);
            usize[1] release = {sh28_address(state + 72)};
            usize cleared = mi_probe_api(automation, "VariantClear", reinterpret(ptr byte, &release), 1);
            okay = okay && empty && cleared == 0;
        }
        bit = bit * 2;
    }
    arguments[0] = policy; arguments[1] = sh28_address(state + 68);
    result = mi_probe_method(sh28_platform_pointer(policy), 0, 7, reinterpret(ptr byte, &arguments), 2);
    usize confirmed = sh39_host_number(state, 68, 4);
    mi_policy_observe(raw, "CurrentProfileTypes.confirmation", "LONG", confirmed, result);
    bool valid = okay && result == 0 && confirmed >= 1 && confirmed <= 7;
    if valid { actual_mask = mask; changed = mask != confirmed; } return valid;
}

unsafe bool mi_probe_service() {
    usize library; status loaded = sh28_platform_library_open("advapi32.dll", out library); if !loaded.ok { return false; } scope sh28_platform_library_close(library);
    usize[5] arguments = {0, 0, 1, 0, 0};
    usize manager = mi_probe_api(library, "OpenSCManagerW", reinterpret(ptr byte, &arguments), 3); if manager == 0 || manager == 4294967295 { return false; }
    ptr byte service_name = sh28_platform_utf16("MpsSvc");
    usize service = 0;
    if service_name != null {
        arguments[0] = manager; arguments[1] = sh28_address(service_name); arguments[2] = 4;
        service = mi_probe_api(library, "OpenServiceW", reinterpret(ptr byte, &arguments), 3); memory.free(service_name);
    }
    bool okay = false;
    if service != 0 && service != 4294967295 {
        ptr byte data = memory.alloc(40);
        if data != null {
            sh39_network_clear(data, 40); arguments[0] = service; arguments[1] = 0; arguments[2] = sh28_address(data); arguments[3] = 36; arguments[4] = sh28_address(data + 36);
            usize queried = mi_probe_api(library, "QueryServiceStatusEx", reinterpret(ptr byte, &arguments), 5);
            usize state = sh39_host_number(data, 4, 4);
            okay = queried != 0 && queried != 4294967295 && state == 4; memory.free(data);
        }
        arguments[0] = service; if mi_probe_api(library, "CloseServiceHandle", reinterpret(ptr byte, &arguments), 1) == 0 { okay = false; }
    }
    arguments[0] = manager; if mi_probe_api(library, "CloseServiceHandle", reinterpret(ptr byte, &arguments), 1) == 0 { okay = false; }
    return okay;
}
