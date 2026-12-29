import system.io;
import system.memory;
import system.text;

unsafe bool mi_probe_wide_ascii(ptr byte value, text expected) {
    if value == null || text.byte_length(expected) > 1024 { return false; }
    usize index = 0;
    while index < text.byte_length(expected) {
        if sh39_host_number(value, index * 2, 2) != cast(usize, byte_at_or_zero(expected, index)) { return false; }
        index = index + 1;
    }
    return sh39_host_number(value, index * 2, 2) == 0;
}

usize mi_probe_integer_width(usize type) {
    if type == 1 || type == 2 { return 1; }
    if type == 3 || type == 4 { return 2; }
    if type == 5 || type == 6 { return 4; }
    if type == 7 || type == 8 { return 8; }
    return 0;
}

unsafe bool mi_probe_scalar(usize type, ptr byte value, text label, usize number) {
    if value == null { return false; }
    usize width = mi_probe_integer_width(type);
    if width != 0 { return sh39_host_number(value, 0, width) == number; }
    if type != 13 || number > 9 { return false; }
    ptr byte string = sh28_platform_pointer(memory.load_usize(value));
    if mi_probe_wide_ascii(string, label) { return true; }
    return string != null && sh39_host_number(string, 0, 2) == 48 + number && sh39_host_number(string, 2, 2) == 0;
}

unsafe bool mi_probe_enum(ptr byte property, text label, usize number) {
    if property == null || (sh39_host_number(property, 136, 4) & 536870912) != 0 { return false; }
    return mi_probe_scalar(sh39_host_number(property, 128, 4), property, label, number);
}

unsafe usize mi_probe_enforcement_item(usize type, ptr byte value, usize mask) {
    if mi_probe_scalar(type, value, "Full", 1) { return 2; }
    if mask != 7 && mi_probe_scalar(type, value, "InactiveProfile", 5) { return 3; }
    if type == 13 {
        ptr byte string = sh28_platform_pointer(memory.load_usize(value));
        if string == null || sh39_host_number(string, 0, 2) == 0 { return 0; }
    }
    return 1;
}

unsafe usize mi_probe_enforcement(ptr byte property, usize mask) {
    if mask < 1 || mask > 7 { return 1; }
    if property == null || (sh39_host_number(property, 136, 4) & 536870912) != 0 { return 0; }
    usize type = sh39_host_number(property, 128, 4);
    if type < 16 { usize result = mi_probe_enforcement_item(type, property, mask); if result == 3 { return 1; } return result; }
    usize scalar = type - 16; usize width = mi_probe_integer_width(scalar);
    if scalar == 13 { width = 8; }
    if width == 0 { return 1; }
    usize count = sh39_host_number(property, 8, 4); if count == 0 { return 0; }
    if count > 4096 { return 1; }
    ptr byte values = sh28_platform_pointer(memory.load_usize(property)); if values == null { return 0; }
    bool full = false; bool unknown = false; usize index = 0;
    while index < count {
        usize result = mi_probe_enforcement_item(scalar, values + index * width, mask);
        if result == 1 { return 1; }
        if result == 0 { unknown = true; }
        if result == 2 { full = true; }
        index = index + 1;
    }
    if unknown { return 0; }
    if !full { return 1; }
    return 2;
}
