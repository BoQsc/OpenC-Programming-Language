import system.memory;
import system.text;

usize sh39_contract38_copy_size(usize index) {
    if index < 8 { return sh39_library_copy_size(index); }
    if index == 8 { return 130; }
    if index == 9 { return 132; }
    if index == 10 { return 134; }
    return 0;
}

unsafe void sh39_contract38_copy_pattern(usize index, bool based, ref DBuffer sequence) {
    DBuffer hexadecimal = d_buffer_create(4096);
    if index == 0 {
        text legacy = sh39_library_copy_hex(0, true);
        d_put_slice(hexadecimal, legacy, 0, text.byte_length(legacy) - 126);
        d_put(hexadecimal, "418b437841894278410fb7437c664189427c410fb6437e4188427e");
    } else if index == 3 {
        d_put(hexadecimal, sh39_library_copy_hex(1, true));
        d_put(hexadecimal, "410fb783800000006641898280000000410fb6838200000041888282000000");
    } else if index == 7 {
        d_put(hexadecimal, sh39_library_copy_hex(6, true));
        d_put(hexadecimal, "418b839800000041898298000000410fb7839c000000664189829c000000410fb6839e0000004188829e000000");
    } else if index >= 8 && index <= 10 {
        d_put(hexadecimal, sh39_library_copy_hex(1, true));
        if index == 8 { d_put(hexadecimal, "410fb783800000006641898280000000"); }
        if index == 9 { d_put(hexadecimal, "418b838000000041898280000000"); }
        if index == 10 { d_put(hexadecimal, "418b838000000041898280000000410fb783840000006641898284000000"); }
    } else if index < 8 { d_put(hexadecimal, sh39_library_copy_hex(index, true)); }
    else { hexadecimal.ok = false; }
    if hexadecimal.ok { sh39_library_copy_layout(d_buffer_text(hexadecimal), based, sequence); }
    else { sequence.ok = false; }
    d_buffer_destroy(hexadecimal);
}

unsafe bool sh39_contract38_wide_vectors() {
    usize index = 0;
    while index < 22 {
        usize size = sh39_contract38_copy_size(index % 11); NativeFunction emitted = sh28_console_runtime();
        emitted.code.bytes.length = 0; emitted.code.relocations.length = 0; emitted.frame_size = 1400;
        if index >= 11 { emitted.frame_size = 1664; emitted.code.frame_slot_limit = 1536; }
        native_copy_value(emitted, size); DBuffer expected = d_buffer_create(4096);
        sh39_contract38_copy_pattern(index % 11, index >= 11, expected);
        bool exact = expected.ok && emitted.code.ok && emitted.code.bytes.ok && sh39_library_same(emitted.code.bytes, expected);
        bool executed = exact && sh39_library_abi_case_layout(emitted.code.bytes, size, true, false, true);
        d_buffer_destroy(expected); sh28_console_runtime_destroy(emitted); if !executed { return false; } index = index + 1;
    }
    DBuffer wrong = d_buffer_create(4096); d_put_byte(wrong, 144);
    bool rejected = !sh39_library_abi_case_layout(wrong, 128, true, false, true); wrong.length = 0;
    sh39_library_copy_pattern(0, true, false, wrong);
    rejected = wrong.ok && !sh39_library_abi_case_layout(wrong, 127, true, false, true) && rejected;
    d_buffer_destroy(wrong); return rejected;
}
