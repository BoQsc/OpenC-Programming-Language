import system.file;
import system.memory;
import system.text;

unsafe bool sh39_cc_relocation_link(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture, text name, ref DBuffer object, bool expected) {
    text path = sh39_resources_join(fixture.directory, name); status written = file.write_bytes(path, object.data, object.length);
    DBuffer filename = d_buffer_create(1024); d_put(filename, name); d_put(filename, ".exe");
    i32 exit_code = -2147483647; text diagnostic = "OPENC-COFF-LINK"; if expected { exit_code = 0; diagnostic = ""; }
    bool linked = written.ok && sh39_cc_saved(gate, fixture, gate.compiler, d_buffer_text(filename), fixture.alpha_path, path, "", exit_code, diagnostic);
    if expected {
        text output = sh39_resources_join(fixture.directory, d_buffer_text(filename));
        bool exact = cli_release_files_equal(output, sh39_resources_join(fixture.directory, "native-linked.exe"));
        sh39_content_gate_assert(gate, exact, "repeated relocation saved-link PE exactly equals independently native-linked bytes");
        linked = linked && exact && sh39_cc_program(gate, output, 21, false);
    }
    d_buffer_destroy(filename); return linked;
}

unsafe bool sh39_cc_relocations(ref Sh39ContentGate gate) {
    Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(gate.output, "project")); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
    text beta = "import alpha;\ni32 main() { i32 x = alpha.add(3, 4); x = x + alpha.add(3, 4); x = x + alpha.add(3, 4); return x; }\n";
    if !sh39_cc_coff_build(gate, fixture, sh39_cc_alpha(), beta, false, true) || !sh39_cc_oracle(gate, fixture, 21) ||
        !sh39_cc_program(gate, sh39_resources_join(fixture.directory, "native-linked.exe"), 21, false) { return false; }
    DBuffer object = fixture.beta; bool valid = true;
    usize code_size = cli_zip_read_u32(object.data, object.length, 36, valid); usize code_raw = cli_zip_read_u32(object.data, object.length, 40, valid);
    usize reloc_raw = cli_zip_read_u32(object.data, object.length, 44, valid); usize count = cli_zip_read_u16(object.data, object.length, 52, valid);
    usize symbols = cli_zip_read_u32(object.data, object.length, 8, valid); usize symbol_count = cli_zip_read_u32(object.data, object.length, 12, valid);
    if !valid || symbol_count == 0 || symbols > object.length || symbol_count > (object.length - symbols) / 18 || reloc_raw > object.length || count > (object.length - reloc_raw) / 10 { return false; }
    usize external_index = symbol_count - 1; valid = cli_zip_read_u16(object.data, object.length, symbols + external_index * 18 + 12, valid) == 0 && valid;
    usize index = 0; usize external_count = 0; usize row = 0; usize code_offset = 0;
    while valid && index < count {
        usize at = reloc_raw + index * 10; usize symbol = cli_zip_read_u32(object.data, object.length, at + 4, valid);
        valid = valid && cli_zip_read_u16(object.data, object.length, at + 8, valid) == 4;
        if symbol == external_index { if external_count == 1 { row = at; code_offset = cli_zip_read_u32(object.data, object.length, at, valid); } external_count = external_count + 1; }
        index = index + 1;
    }
    valid = valid && external_count == 3 && code_size >= 4 && code_raw <= object.length && code_offset <= object.length - code_raw && object.length - code_raw - code_offset >= 4;
    sh39_content_gate_assert(gate, valid, "all original relocation rows are REL32 and last undefined cross-module target occurs exactly three times"); if !valid { return false; }
    DBuffer changed = d_buffer_create(object.length); d_put_raw(changed, object.data, object.length);
    bool baseline = sh39_cc_relocation_link(gate, fixture, "valid-repeated-target", changed, true);
    *(changed.data + row + 8) = cast(byte, 3); *(changed.data + row + 9) = cast(byte, 0);
    bool kind = sh39_cc_relocation_link(gate, fixture, "later-wrong-kind", changed, false);
    changed.length = 0; d_put_raw(changed, object.data, object.length); sh28_u32(changed.data, row, code_size - 3);
    bool offset = sh39_cc_relocation_link(gate, fixture, "later-outside-code", changed, false);
    changed.length = 0; d_put_raw(changed, object.data, object.length); sh28_u32(changed.data, row + 4, symbol_count);
    bool bad_symbol = sh39_cc_relocation_link(gate, fixture, "later-outside-symbol-table", changed, false);
    changed.length = 0; d_put_raw(changed, object.data, object.length); sh28_u32(changed.data, code_raw + code_offset, 2147483648);
    bool addend = sh39_cc_relocation_link(gate, fixture, "later-invalid-addend", changed, false);
    changed.length = 0; d_put_raw(changed, object.data, object.length);
    usize strings = symbols + symbol_count * 18; usize name_offset = cli_zip_read_u32(object.data, object.length, symbols + external_index * 18 + 4, valid);
    bool unresolved = false;
    if valid && strings <= object.length && name_offset < object.length - strings && object.length - strings - name_offset > 7 {
        usize at = strings + name_offset + 7; byte replacement = cast(byte, 97); if *(changed.data + at) == replacement { replacement = cast(byte, 98); }
        *(changed.data + at) = replacement; unresolved = sh39_cc_relocation_link(gate, fixture, "unresolved-external", changed, false);
    }
    d_buffer_destroy(changed); return baseline && kind && offset && bad_symbol && addend && unresolved;
}
