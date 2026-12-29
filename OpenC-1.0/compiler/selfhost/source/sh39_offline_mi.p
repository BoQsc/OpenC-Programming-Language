import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize mi_probe_method(ptr byte object, usize offset, usize slot, ptr byte arguments, usize count) {
    if object == null || count > 16 { return 4294967295; }
    ptr byte table = sh28_platform_pointer(memory.load_usize(object + offset));
    if table == null { return 4294967295; }
    usize address = memory.load_usize(table + slot * 8);
    if address == 0 { return 4294967295; }
    return sh28_platform_call(address, arguments, count) & 4294967295;
}

unsafe void mi_probe_close(ptr byte state) {
    usize[3] arguments = {sh28_address(state + 72), 0, 0};
    if memory.load_usize(state + 88) != 0 { mi_probe_method(state + 72, 16, 0, reinterpret(ptr byte, &arguments), 1); }
    arguments[0] = sh28_address(state + 48);
    if memory.load_usize(state + 64) != 0 { mi_probe_method(state + 48, 16, 0, reinterpret(ptr byte, &arguments), 1); }
    arguments[0] = sh28_address(state + 24);
    if memory.load_usize(state + 40) != 0 { mi_probe_method(state + 24, 16, 0, reinterpret(ptr byte, &arguments), 3); }
    arguments[0] = sh28_address(state);
    if memory.load_usize(state + 16) != 0 { mi_probe_method(state, 16, 0, reinterpret(ptr byte, &arguments), 1); }
    usize library = memory.load_usize(state + 96);
    if library != 0 { sh28_platform_library_close(library); }
    memory.free(state);
}

unsafe bool mi_probe_string(ptr byte wide, ref DBuffer output) {
    if wide == null { return false; }
    usize units = 0;
    while units < 32768 && sh39_host_number(wide, units * 2, 2) != 0 { units = units + 1; }
    if units == 32768 { return false; }
    if units == 0 { return true; }
    ptr byte encoded = memory.alloc(units * 4); if encoded == null { return false; } scope memory.free(encoded);
    usize[8] arguments = {65001, 128, sh28_address(wide), units, sh28_address(encoded), units * 4, 0, 0};
    usize bytes = 0; status converted = sh39_host_call("WideCharToMultiByte", reinterpret(ptr byte, &arguments), 8, bytes);
    if !converted.ok || bytes == 0 || bytes > units * 4 { return false; }
    d_put_raw(output, encoded, bytes); return output.ok;
}

unsafe bool mi_probe_get(ptr byte instance, text property, ptr byte value) {
    ptr byte name = sh28_platform_utf16(property); if name == null { return false; } scope memory.free(name);
    sh39_network_clear(value, 160);
    usize[6] arguments = {sh28_address(instance), sh28_address(name), sh28_address(value), sh28_address(value + 128), sh28_address(value + 136), sh28_address(value + 144)};
    return mi_probe_method(instance, 0, 11, reinterpret(ptr byte, &arguments), 6) == 0;
}

unsafe bool mi_probe_profile(ptr byte instance, usize mask, ref usize seen) {
    ptr byte value = memory.alloc(160); if value == null { return false; } scope memory.free(value);
    if !mi_probe_get(instance, "Name", value) || sh39_host_number(value, 128, 4) != 13 || (sh39_host_number(value, 136, 4) & 536870912) != 0 { return false; }
    ptr byte name = sh28_platform_pointer(memory.load_usize(value)); usize bit = 0;
    if mi_probe_wide_ascii(name, "Domain") { bit = 1; }
    if mi_probe_wide_ascii(name, "Private") { bit = 2; }
    if mi_probe_wide_ascii(name, "Public") { bit = 4; }
    if bit == 0 || (seen & bit) != 0 { return false; }
    seen = seen | bit;
    if !mi_probe_get(instance, "Enabled", value) || !mi_probe_enum(value, "True", 1) { return false; }
    if (mask & bit) != 0 && (!mi_probe_get(instance, "AllowLocalFirewallRules", value) || mi_probe_enum(value, "False", 0)) { return false; }
    return true;
}


unsafe void mi_probe_operation_close(ptr byte operation) {
    if memory.load_usize(operation + 16) != 0 {
        usize[1] arguments = {sh28_address(operation)};
        mi_probe_method(operation, 16, 0, reinterpret(ptr byte, &arguments), 1);
    }
}
