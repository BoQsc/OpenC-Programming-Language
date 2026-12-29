import system.file;
import system.memory;
import system.text;

unsafe bool sh39_stream_hash_contract(text filename, bool empty) {
    usize length = 2170000; if empty { length = 0; }
    DBuffer payload = d_buffer_create(length + 1); ptr byte payload_owner = reinterpret(ptr byte, &payload); scope d_buffer_destroy_owner(payload_owner);
    text pattern = "OpenC\0"; usize index = 0;
    while index < length { usize position = index % 7; u8 value = 255; if position < 6 { value = byte_at_or_zero(pattern, position); } d_put_byte(payload, value); index = index + 1; }
    if !sh39_library_write(filename, payload) { return false; }
    DBuffer expected = d_buffer_create(64); ptr byte expected_owner = reinterpret(ptr byte, &expected); scope d_buffer_destroy_owner(expected_owner);
    if empty { d_put(expected, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"); }
    else {
        u64[4] digest = {0, 0, 0, 0}; ptr byte bytes = reinterpret(ptr byte, &digest);
        if !cli_cache_sha256_runtime(payload.data, payload.length, bytes) { return false; } index = 0;
        while index < 32 { u8 value = cast(u8, *(bytes + index)); d_put(expected, project_hex_digit(value / 16)); d_put(expected, project_hex_digit(value % 16)); index = index + 1; }
    }
    d_buffer_destroy(payload);
    Sh39FileStream stream = sh39_stream_open(filename, false); ptr byte stream_owner = reinterpret(ptr byte, &stream); scope sh39_stream_close(stream_owner);
    DBuffer actual = d_buffer_create(64); ptr byte actual_owner = reinterpret(ptr byte, &actual); scope d_buffer_destroy_owner(actual_owner);
    bool valid = sh39_stream_hash(stream, actual) && stream.read_bytes == length && stream.largest_read == 1048576 && d_buffer_text(actual) == d_buffer_text(expected);
    if empty { return valid && stream.reads == 1; } return valid && stream.reads > 2;
}

unsafe bool sh39_stream_padding_contract(text output, usize mode) {
    text prefix = sh39_reference_path(output, "padding-prefix.bin"); text filename = sh39_reference_path(output, "padding-large.bin");
    if mode == 1 { prefix = sh39_reference_path(output, "padding-exact-prefix.bin"); filename = sh39_reference_path(output, "padding-exact.bin"); }
    if mode == 2 { prefix = sh39_reference_path(output, "padding-oversized-prefix.bin"); filename = sh39_reference_path(output, "padding-rejected.bin"); }
    DBuffer header = d_buffer_create(256); ptr byte header_owner = reinterpret(ptr byte, &header); scope d_buffer_destroy_owner(header_owner);
    usize index = 0; while index < 256 { d_put_byte(header, cast(u8, index)); index = index + 1; }
    if !sh39_library_write(prefix, header) { return false; }
    usize length = 2097171; if mode == 1 { length = 256; } if mode == 2 { length = 255; } usize largest = 0;
    bool created = sh39_stream_padding(filename, length, prefix, largest);
    if mode == 2 { return !created && sh39_library_attributes(filename) == 4294967295; }
    if !created || largest > 1048576 { return false; }
    Sh39FileStream stream = sh39_stream_open(filename, false); ptr byte stream_owner = reinterpret(ptr byte, &stream); scope sh39_stream_close(stream_owner);
    DBuffer chunk = d_buffer_create(1048576); ptr byte chunk_owner = reinterpret(ptr byte, &chunk); scope d_buffer_destroy_owner(chunk_owner);
    usize offset = 0;
    while offset < length {
        usize received = 0; if !sh39_stream_read(stream, chunk.data, chunk.capacity, received) || received == 0 { return false; }
        index = 0;
        while index < received { byte expected = cast(byte, 0); if offset + index < 256 { expected = cast(byte, offset + index); } if *(chunk.data + index) != expected { return false; } index = index + 1; }
        offset = offset + received;
    }
    if offset != length || stream.length != length { return false; }
    if mode == 1 {
        text empty = sh39_reference_path(output, "padding-empty.bin");
        if !sh39_stream_padding(empty, 0, "", largest) { return false; }
        usize size; status measured = sh39_file_size(empty, out size); return measured.ok && size == 0;
    }
    return true;
}

unsafe bool sh39_stream_pe_contract(text output, bool invalid) {
    text filename = sh39_reference_path(output, "sections.bin"); if invalid { filename = sh39_reference_path(output, "truncated-sections.bin"); }
    DBuffer fixture = d_buffer_create(256); ptr byte fixture_owner = reinterpret(ptr byte, &fixture); scope d_buffer_destroy_owner(fixture_owner);
    while fixture.length < 256 { d_put_byte(fixture, 0); } sh28_u32(fixture.data, 60, 128); *(fixture.data + 134) = cast(byte, 1);
    if invalid { fixture.length = 63; }
    if !sh39_library_write(filename, fixture) { return false; }
    Sh39FileStream stream = sh39_stream_open(filename, false); ptr byte stream_owner = reinterpret(ptr byte, &stream); scope sh39_stream_close(stream_owner);
    usize sections = 0; bool parsed = sh39_stream_pe_sections(stream, sections);
    if !invalid { return parsed && sections == 1 && stream.reads == 2 && stream.read_bytes == 6 && stream.position == 136 && stream.largest_read == 4; }
    if parsed { return false; }
    sh39_stream_close(stream_owner); sh28_u32(fixture.data, 60, 4294967295); fixture.length = 64;
    text hostile = sh39_reference_path(output, "hostile-sections.bin"); if !sh39_library_write(hostile, fixture) { return false; }
    stream = sh39_stream_open(hostile, false); return !sh39_stream_pe_sections(stream, sections) && stream.reads == 1 && stream.read_bytes == 4;
}

unsafe void sh39_stream_contracts(ref Sh39ReferenceGate gate) {
    sh39_gate_case(gate, "hash-one-mib-streaming-cng-comparison", sh39_stream_hash_contract(sh39_reference_path(gate.output, "hash.bin"), false));
    sh39_gate_case(gate, "hash-empty-known-vector", sh39_stream_hash_contract(sh39_reference_path(gate.output, "empty-hash.bin"), true));
    sh39_gate_case(gate, "padded-prefix-and-zero-tail", sh39_stream_padding_contract(gate.output, 0));
    sh39_gate_case(gate, "zero-and-exact-prefix", sh39_stream_padding_contract(gate.output, 1));
    sh39_gate_case(gate, "oversized-prefix-rejected-before-publication", sh39_stream_padding_contract(gate.output, 2));
    sh39_gate_case(gate, "pe-only-offset-and-section-count", sh39_stream_pe_contract(gate.output, false));
    sh39_gate_case(gate, "truncated-and-hostile-pe-rejected", sh39_stream_pe_contract(gate.output, true));
}
