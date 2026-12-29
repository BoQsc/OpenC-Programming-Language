import system.io;
import system.text;

unsafe void sh39_platform_fixture_u16(ptr byte data, usize offset, usize value) {
    *(data + offset) = cast(byte, value & 255); *(data + offset + 1) = cast(byte, (value >> 8) & 255);
}

unsafe bool sh39_platform_parser_selftest() {
    DBuffer bytes = d_buffer_create(512); ptr byte owner = reinterpret(ptr byte, &bytes); scope d_buffer_destroy_owner(owner);
    Sh39PlatformPe empty = sh39_platform_pe(bytes); if empty.valid { return false; }
    while bytes.length < 512 { d_put_byte(bytes, 0); }
    Sh39PlatformPe zero = sh39_platform_pe(bytes); if zero.valid { return false; }
    sh39_platform_fixture_u16(bytes.data, 0, 23117); sh28_u32(bytes.data, 60, 128); sh28_u32(bytes.data, 128, 17744); sh39_platform_fixture_u16(bytes.data, 132, 34404); sh39_platform_fixture_u16(bytes.data, 134, 1);
    sh39_platform_fixture_u16(bytes.data, 148, 240); sh39_platform_fixture_u16(bytes.data, 152, 523); sh28_u32(bytes.data, 212, 512); sh28_u32(bytes.data, 260, 16);
    sh28_u32(bytes.data, 400, 32); sh28_u32(bytes.data, 404, 4096); sh28_u32(bytes.data, 408, 16); sh28_u32(bytes.data, 412, 496);
    Sh39PlatformPe inert = sh39_platform_pe(bytes);
    if !inert.valid || sh39_platform_rva(bytes, inert, 4096, 16) != 496 || sh39_platform_rva(bytes, inert, 4112, 1) != bytes.length || sh39_platform_rva(bytes, inert, 4096, 17) != bytes.length { return false; }
    sh28_u32(bytes.data, 412, 512); Sh39PlatformPe truncated = sh39_platform_pe(bytes); if truncated.valid { return false; }
    sh28_u32(bytes.data, 60, 4294967295); Sh39PlatformPe outside = sh39_platform_pe(bytes); if outside.valid { return false; }
    sh28_u32(bytes.data, 60, 128); sh28_u32(bytes.data, 412, 496); sh39_platform_fixture_u16(bytes.data, 134, 97); Sh39PlatformPe sections = sh39_platform_pe(bytes); if sections.valid { return false; }
    if !sh39_platform_json_equal("{\"a\":1,\"b\":[true,\"x\"]}", "{\"b\":[true,\"x\"],\"a\":1}", 0) || sh39_platform_json_equal("{\"a\":1}", "{\"a\":1,\"b\":2}", 0) { return false; }
    Sh39Capture defaults = sh39_capture_create(1024); bool budgets = defaults.private_limit == 268435456 && defaults.working_set_limit == 67108864; sh39_capture_destroy_owner(reinterpret(ptr byte, &defaults));
    return budgets;
}
