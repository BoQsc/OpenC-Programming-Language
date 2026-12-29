import system.text;

// The shared output routine has a deliberately closed relocation vocabulary.
unsafe bool sh28_console_runtime_valid(ref NativeFunction runtime) {
    if !runtime.code.ok || !runtime.code.bytes.ok || !runtime.constants.ok ||
        runtime.frame_size != 1032 || runtime.code.bytes.length < 8 ||
        runtime.code.bytes.length > sh28_console_code_limit() || runtime.constants.length > 2048 ||
        runtime.code.relocations.length > 256 { return false; }
    usize index = 0;
    while index < runtime.code.relocations.length {
        usize offset = read_record_field(runtime.code.relocation_data, index, 0);
        usize target = read_record_field(runtime.code.relocation_data, index, 2);
        if offset > runtime.code.bytes.length || runtime.code.bytes.length - offset < 4 ||
            read_record_field(runtime.code.relocation_data, index, 1) != x64_relocation_relative32() ||
            read_record_field(runtime.code.relocation_data, index, 3) != 0 ||
            read_record_field(runtime.code.relocation_data, index, 4) != 4 { return false; }
        if target == cast(usize, 4294967295) || target == cast(usize, 4294967293) {
        } else if target >= cast(usize, 3221225472) {
            if target - cast(usize, 3221225472) >= 512 { return false; }
        } else if target >= cast(usize, 2147483648) {
            if target - cast(usize, 2147483648) >= runtime.constants.length { return false; }
        } else if target >= cast(usize, 1073741824) {
            if target - cast(usize, 1073741824) >= pe32_import_count() { return false; }
        } else { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh28_console_patch_pe(ref NativeFunction runtime, ref X64Code code,
    ref Pe32RuntimeLayout layout, usize start, usize checked_start) {
    if !sh28_console_runtime_valid(runtime) { return false; }
    usize index = 0;
    while index < runtime.code.relocations.length {
        usize offset = read_record_field(runtime.code.relocation_data, index, 0);
        usize target = read_record_field(runtime.code.relocation_data, index, 2);
        usize destination = checked_start;
        if target != cast(usize, 4294967295) {
            if target == cast(usize, 4294967293) {
                destination = start;
            } else if target >= cast(usize, 3221225472) {
                destination = layout.data_rva - layout.text_rva + target - cast(usize, 3221225472);
            } else if target >= cast(usize, 2147483648) {
                destination = layout.rdata_rva - layout.text_rva + 1536 + target - cast(usize, 2147483648);
            } else {
                destination = pe32_import_iat_rva(layout, target - cast(usize, 1073741824)) - layout.text_rva;
            }
        }
        i64 delta = cast(i64, destination) - cast(i64, start + offset + 4);
        if delta < cast(i64, -2147483647) - 1 || delta > 2147483647 { return false; }
        u32 encoded = 0;
        if delta < 0 { encoded = cast(u32, cast(u64, 4294967296) - cast(u64, 0 - delta)); }
        else { encoded = cast(u32, delta); }
        x64_patch_u32(code, start + offset, encoded);
        index = index + 1;
    }
    return code.ok;
}
