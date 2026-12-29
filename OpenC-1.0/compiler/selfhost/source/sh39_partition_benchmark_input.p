import system.file;
import system.memory;
import system.path;
import system.text;

unsafe void sh39_partition_integer(ref DBuffer encoded, usize value, usize width) {
    usize index = 0;
    while index < width {
        d_put_byte(encoded, cast_unchecked(u8, value & 255));
        value = value >> 8; index = index + 1;
    }
}

unsafe bool sh39_partition_input_member(text filename, text relative, ref DBuffer encoded) {
    DBuffer source = d_buffer_create(16777216);
    bool passed = sh39_content_gate_read(filename, 16777216, source);
    if passed {
        sh39_partition_integer(encoded, text.byte_length(relative), 4);
        d_put(encoded, relative); sh39_partition_integer(encoded, source.length, 8);
        d_put_raw(encoded, source.data, source.length);
    }
    d_buffer_destroy(source); return passed && encoded.ok;
}

unsafe bool sh39_partition_inputs(text project, ref DBuffer digest, ref usize count) {
    text directory = path.directory(project);
    DBuffer files = d_buffer_create(2097152); DBuffer directories = d_buffer_create(2097152);
    bool passed = sh39_content_gate_listing(sh39_resources_join(directory, "source"), files, directories);
    Sh39ContentSet names = sh39_content_gate_set(); ptr byte names_owner = reinterpret(ptr byte, &names);
    scope sh39_content_gate_set_destroy(names_owner);
    usize cursor = 0;
    while passed && cursor < files.length {
        usize first = cursor;
        while cursor < files.length && *(files.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(files), first, cursor - first); cursor = cursor + 1;
        if cli_release_has_suffix(name, ".p") { passed = sh39_content_gate_add(names, name); }
    }
    d_buffer_destroy(files); d_buffer_destroy(directories); sh39_content_gate_set_sort(names);
    DBuffer encoded = d_buffer_create(67108864);
    passed = passed && sh39_partition_input_member(project, sh39_audit_basename(project), encoded);
    usize index = 0;
    while passed && index < names.count {
        text relative = sh39_resources_join("source", sh39_content_gate_set_at(names, index));
        passed = sh39_partition_input_member(sh39_resources_join(directory, relative), relative, encoded);
        sh28_platform_release_text(relative); index = index + 1;
    }
    if passed { winmd_sha256_hex(encoded.data, encoded.length, digest); }
    count = names.count; d_buffer_destroy(encoded);
    return passed && digest.ok && digest.length == 64;
}

unsafe usize sh39_partition_median_twice(ptr byte values, usize count) {
    if count == 0 || count > 31 { return 0; }
    usize index = 1;
    while index < count {
        usize sample = read_usize(values, index * 8); usize place = index;
        while place > 0 && read_usize(values, (place - 1) * 8) > sample {
            write_usize(values, place * 8, read_usize(values, (place - 1) * 8)); place = place - 1;
        }
        write_usize(values, place * 8, sample); index = index + 1;
    }
    usize middle = count / 2;
    usize high = read_usize(values, middle * 8);
    if count % 2 == 0 { return high + read_usize(values, (middle - 1) * 8); }
    return high * 2;
}

bool sh39_partition_improved(usize baseline_twice, usize candidate_twice, usize wins, usize pairs) {
    if pairs == 0 || wins != pairs || baseline_twice == 0 || candidate_twice >= baseline_twice { return false; }
    usize required = baseline_twice / 5;
    if baseline_twice % 5 != 0 { required = required + 1; }
    return baseline_twice - candidate_twice >= required;
}
