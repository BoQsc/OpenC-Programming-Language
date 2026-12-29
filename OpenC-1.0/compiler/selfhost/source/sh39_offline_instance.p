import system.io;
import system.memory;
import system.text;

unsafe void mi_probe_instance_close(ptr byte owner) {
    usize instance = memory.load_usize(owner);
    if instance == 0 { return; }
    usize[1] arguments = {instance}; mi_probe_method(sh28_platform_pointer(instance), 0, 2, reinterpret(ptr byte, &arguments), 1);
}

unsafe void mi_probe_options_close(ptr byte options) {
    if memory.load_usize(options + 16) == 0 { return; }
    usize[1] arguments = {sh28_address(options)}; mi_probe_method(options, 16, 0, reinterpret(ptr byte, &arguments), 1);
}

unsafe bool mi_probe_add_string(ptr byte instance, text property, text value, usize flags) {
    ptr byte name = sh28_platform_utf16(property); ptr byte wide = sh28_platform_utf16(value);
    if name == null || wide == null { memory.free(name); memory.free(wide); return false; }
    scope memory.free(name); scope memory.free(wide);
    usize pointer = sh28_address(wide);
    usize[5] arguments = {sh28_address(instance), sh28_address(name), sh28_address(reinterpret(ptr byte, &pointer)), 13, flags};
    return mi_probe_method(instance, 0, 8, reinterpret(ptr byte, &arguments), 5) == 0;
}

unsafe bool mi_probe_add_integer(ptr byte instance, text property, usize value, usize type) {
    ptr byte name = sh28_platform_utf16(property); if name == null { return false; } scope memory.free(name);
    if mi_probe_integer_width(type) == 0 { return false; }
    usize[5] arguments = {sh28_address(instance), sh28_address(name), sh28_address(reinterpret(ptr byte, &value)), type, 0};
    return mi_probe_method(instance, 0, 8, reinterpret(ptr byte, &arguments), 5) == 0;
}

unsafe bool mi_probe_option(ptr byte options, text name, text value) {
    ptr byte key = sh28_platform_utf16(name); ptr byte wide = sh28_platform_utf16(value);
    if key == null || wide == null { memory.free(key); memory.free(wide); return false; }
    scope memory.free(key); scope memory.free(wide);
    usize pointer = sh28_address(wide);
    usize[6] arguments = {sh28_address(options), sh28_address(key), 13, sh28_address(reinterpret(ptr byte, &pointer)), 1, 0};
    if mi_probe_method(options, 16, 3, reinterpret(ptr byte, &arguments), 6) != 0 { return false; }
    ptr byte result = memory.alloc(160); if result == null { return false; } scope memory.free(result); sh39_network_clear(result, 160);
    arguments[2] = sh28_address(result); arguments[3] = sh28_address(result + 128); arguments[4] = sh28_address(result + 136); arguments[5] = sh28_address(result + 144);
    if mi_probe_method(options, 16, 8, reinterpret(ptr byte, &arguments), 6) != 0 || sh39_host_number(result, 128, 4) != 13 { return false; }
    DBuffer decoded = d_buffer_create(131073); bool matched = mi_probe_string(sh28_platform_pointer(memory.load_usize(result)), decoded) && d_buffer_text(decoded) == value;
    d_buffer_destroy(decoded); return matched;
}
