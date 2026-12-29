import system.memory;
import system.text;

unsafe bool sh39_content_gate_pe(ref DBuffer image) {
    bool valid = image.length >= 64 && image.length <= 33554432 &&
        *image.data == cast(byte, 77) && *(image.data + 1) == cast(byte, 90);
    if !valid { return false; }
    usize pe = cli_zip_read_u32(image.data, image.length, 60, valid);
    if pe > image.length || image.length - pe < 24 || cli_zip_read_u32(image.data, image.length, pe, valid) != 17744 { return false; }
    usize machine = cli_zip_read_u16(image.data, image.length, pe + 4, valid);
    usize count = cli_zip_read_u16(image.data, image.length, pe + 6, valid);
    usize optional_size = cli_zip_read_u16(image.data, image.length, pe + 20, valid);
    usize table = pe + 24 + optional_size;
    if !valid || machine != 34404 || count == 0 || count > 96 || optional_size < 112 || table > image.length ||
        count * 40 > image.length - table || cli_zip_read_u16(image.data, image.length, pe + 24, valid) != 523 { return false; }
    usize headers = cli_zip_read_u32(image.data, image.length, pe + 84, valid);
    if !valid || headers > image.length || headers < table + count * 40 { return false; }
    usize index = 0;
    while index < count {
        usize at = table + index * 40;
        usize character = 0; while character < 8 && *(image.data + at + character) != cast(byte, 0) {
            if cast(usize, *(image.data + at + character)) > 127 { return false; } character = character + 1;
        }
        usize length = cli_zip_read_u32(image.data, image.length, at + 16, valid);
        usize offset = cli_zip_read_u32(image.data, image.length, at + 20, valid);
        if length != 0 && (offset < headers || offset > image.length || length > image.length - offset) { return false; }
        usize earlier = 0;
        while length != 0 && earlier < index {
            usize before = table + earlier * 40;
            usize other_length = cli_zip_read_u32(image.data, image.length, before + 16, valid);
            usize other_offset = cli_zip_read_u32(image.data, image.length, before + 20, valid);
            if other_length != 0 && offset < other_offset + other_length && other_offset < offset + length { return false; }
            earlier = earlier + 1;
        }
        index = index + 1;
    }
    return valid;
}

unsafe bool sh39_content_gate_plan(ref Sh39ContentGate gate, ref Sh39ContentSet plan) {
    DBuffer bytes = d_buffer_create(4194304); bool valid = sh39_content_gate_read(sh39_resources_join(gate.root, "release/SH21_NATIVE_RELEASE_PLAN.tsv"), 4194304, bytes);
    text source = d_buffer_text(bytes); text prefix = "openc.native_release_plan.v1\t1\t";
    valid = valid && starts_with_ascii(source, 0, prefix); usize cursor = text.byte_length(prefix); usize expected = 0; usize digits = 0;
    while valid && cursor < bytes.length && byte_at_or_zero(source, cursor) >= 48 && byte_at_or_zero(source, cursor) <= 57 {
        if expected > 16384 { valid = false; break; }
        expected = expected * 10 + cast(usize, byte_at_or_zero(source, cursor) - 48); cursor = cursor + 1; digits = digits + 1;
    }
    if byte_at_or_zero(source, cursor) == 13 { cursor = cursor + 1; }
    valid = valid && digits != 0 && byte_at_or_zero(source, cursor) == 10; cursor = cursor + 1;
    usize count = 0;
    while valid && cursor < bytes.length {
        usize start = cursor; while cursor < bytes.length && byte_at_or_zero(source, cursor) != 10 { cursor = cursor + 1; }
        usize length = cursor - start; if length != 0 && byte_at_or_zero(source, start + length - 1) == 13 { length = length - 1; }
        text name = project_slice(source, start, length); cursor = cursor + 1;
        valid = sh39_relative_safe(name) && !sh39_content_gate_has(plan, name) && sh39_content_gate_path_safe(gate.root, name) && sh39_content_gate_add(plan, name);
        count = count + 1;
    }
    valid = valid && expected == count; d_buffer_destroy(bytes);
    sh39_content_gate_assert(gate, valid, "full release-plan header, count, uniqueness, canonical paths and contained authored files");
    return valid;
}

unsafe bool sh39_content_gate_archive_verify(text filename, text prefix, ref Sh39ContentSet names, text root, text compiler, ref DBuffer manifest, bool shipping) {
    usize archive_bytes = 0; usize entries = 0; usize peak = 0;
    if !cli_zip_verify_extract(filename, prefix, "", false, names.count, archive_bytes, entries, peak) { return false; }
    DBuffer image = d_buffer_create(67108864); bool valid = image.data != null && sh39_content_gate_read(filename, 67108864, image);
    usize cursor = 0; usize ordinal = 0;
    while valid && ordinal < names.count {
        usize flags = cli_zip_read_u16(image.data, image.length, cursor + 6, valid);
        usize method = cli_zip_read_u16(image.data, image.length, cursor + 8, valid);
        usize time = cli_zip_read_u16(image.data, image.length, cursor + 10, valid);
        usize date = cli_zip_read_u16(image.data, image.length, cursor + 12, valid);
        usize size = cli_zip_read_u32(image.data, image.length, cursor + 18, valid);
        usize length = cli_zip_read_u16(image.data, image.length, cursor + 26, valid);
        usize extra = cli_zip_read_u16(image.data, image.length, cursor + 28, valid);
        usize payload = cursor + 30 + length + extra;
        text name = sh39_content_gate_set_at(names, ordinal);
        text full_name = name; if prefix != "" { full_name = sh39_resources_join(prefix, name); }
        if !valid || payload > image.length || size > image.length - payload || flags != 0 || method != 0 || time != 0 || date != 33 ||
            text.from_utf8(image.data + cursor + 30, length) != full_name { valid = false; break; }
        usize authored_limit = 16777216; if shipping { authored_limit = 33554432; }
        DBuffer authored = d_buffer_create(authored_limit);
        if shipping { valid = sh39_content_gate_read(compiler, authored_limit, authored); }
        else if name == "MANIFEST.sha256" { d_put(authored, d_buffer_text(manifest)); valid = authored.ok; }
        else { valid = sh39_content_gate_read(sh39_resources_join(root, name), 16777216, authored); }
        if valid { valid = authored.length == size && cli_zip_bytes_equal(authored.data, image.data + payload, size); }
        d_buffer_destroy(authored); cursor = payload + size; ordinal = ordinal + 1;
    }
    ordinal = 0;
    while valid && ordinal < names.count {
        usize made_by = cli_zip_read_u16(image.data, image.length, cursor + 4, valid);
        usize method = cli_zip_read_u16(image.data, image.length, cursor + 10, valid);
        usize time = cli_zip_read_u16(image.data, image.length, cursor + 12, valid);
        usize date = cli_zip_read_u16(image.data, image.length, cursor + 14, valid);
        usize length = cli_zip_read_u16(image.data, image.length, cursor + 28, valid);
        usize extra = cli_zip_read_u16(image.data, image.length, cursor + 30, valid);
        usize comment = cli_zip_read_u16(image.data, image.length, cursor + 32, valid);
        usize mode = cli_zip_read_u32(image.data, image.length, cursor + 38, valid);
        valid = valid && made_by / 256 == 3 && method == 0 && time == 0 && date == 33 && mode == 2175008768;
        cursor = cursor + 46 + length + extra + comment; ordinal = ordinal + 1;
    }
    d_buffer_destroy(image); return valid;
}

unsafe bool sh39_content_gate_package_pair(ref Sh39ContentGate gate, text kind, text prefix, ref Sh39ContentSet names, ref DBuffer manifest) {
    bool shipping = kind == "shipping"; text first = ""; text second = ""; usize side = 0;
    while side < 2 {
        text filename = "source-a.zip";
        if shipping { filename = "shipping-a.zip"; }
        if side == 1 { filename = "source-b.zip"; if shipping { filename = "shipping-b.zip"; } }
        text target = sh39_resources_join(gate.output, filename); if side == 0 { first = target; } else { second = target; }
        CliZipWriter writer = cli_zip_writer_create(target, prefix, false); bool valid = true; usize ordinal = 0;
        while valid && ordinal < names.count {
            text name = sh39_content_gate_set_at(names, ordinal);
            if shipping { valid = cli_zip_add_file(writer, name, gate.compiler, false); }
            else if name == "MANIFEST.sha256" { valid = cli_zip_add_data(writer, name, manifest.data, manifest.length, false); }
            else { valid = cli_zip_add_file(writer, name, sh39_resources_join(gate.root, name), false); }
            ordinal = ordinal + 1;
        }
        valid = valid && cli_zip_writer_finish(writer); cli_zip_writer_destroy(writer);
        sh39_content_gate_assert(gate, valid, sh39_resources_join("independent deterministic archive created", filename)); if !valid { return false; }
        valid = sh39_content_gate_archive_verify(target, prefix, names, gate.root, gate.compiler, manifest, shipping);
        sh39_content_gate_assert(gate, valid, sh39_resources_join("every archive member and metadata read back against authored bytes", filename)); if !valid { return false; }
        side = side + 1;
    }
    bool identical = cli_release_files_equal(first, second);
    sh39_content_gate_assert(gate, identical, sh39_resources_join("independent archive pair byte-identical", kind)); return identical;
}

unsafe bool sh39_content_gate_packages(ref Sh39ContentGate gate) {
    Sh39ContentSet plan = sh39_content_gate_set(); ptr byte plan_owner = reinterpret(ptr byte, &plan); scope sh39_content_gate_set_destroy(plan_owner);
    if !sh39_content_gate_plan(gate, plan) || !sh39_content_gate_source_inventory(gate, true) { return false; }
    DBuffer compiler = d_buffer_create(33554432); DBuffer before = d_buffer_create(65);
    bool valid = sh39_content_gate_read(gate.compiler, 33554432, compiler) && sh39_content_gate_pe(compiler);
    winmd_sha256_hex(compiler.data, compiler.length, before); d_buffer_destroy(compiler);
    sh39_content_gate_assert(gate, valid, "complete shipping PE structural inspection within independent 32 MiB verifier read cap");
    DBuffer version = d_buffer_create(1024); valid = valid && sh39_content_gate_read(sh39_resources_join(gate.root, "VERSION"), 1023, version);
    while version.length != 0 && (byte_at_or_zero(d_buffer_text(version), version.length - 1) == 10 || byte_at_or_zero(d_buffer_text(version), version.length - 1) == 13 || byte_at_or_zero(d_buffer_text(version), version.length - 1) == 32 || byte_at_or_zero(d_buffer_text(version), version.length - 1) == 9) { version.length = version.length - 1; }
    usize index = 0;
    while valid && index < version.length { u8 value = cast(u8, *(version.data + index)); valid = (value >= 48 && value <= 57) || (value >= 65 && value <= 90) || (value >= 97 && value <= 122) || value == 46 || value == 45; index = index + 1; }
    valid = valid && version.length != 0; sh39_content_gate_assert(gate, valid, "safe nonempty candidate version");
    if !valid { d_buffer_destroy(version); d_buffer_destroy(before); return false; }
    DBuffer prefix = d_buffer_create(2048); d_put(prefix, "OpenC-"); d_put(prefix, d_buffer_text(version)); d_buffer_destroy(version);
    DBuffer manifest = d_buffer_create(2097152); sh39_content_gate_set_sort(plan); index = 0;
    while index < plan.count {
        text name = sh39_content_gate_set_at(plan, index);
        if name != "MANIFEST.sha256" { DBuffer bytes = d_buffer_create(16777216); DBuffer digest = d_buffer_create(65); valid = sh39_content_gate_read(sh39_resources_join(gate.root, name), 16777216, bytes); winmd_sha256_hex(bytes.data, bytes.length, digest); d_put(manifest, d_buffer_text(digest)); d_put(manifest, "  "); d_put(manifest, name); d_put(manifest, "\n"); d_buffer_destroy(bytes); d_buffer_destroy(digest); if !valid { break; } }
        index = index + 1;
    }
    valid = valid && sh39_content_gate_add(plan, "MANIFEST.sha256"); sh39_content_gate_set_sort(plan);
    if valid { valid = sh39_content_gate_package_pair(gate, "source", d_buffer_text(prefix), plan, manifest); }
    Sh39ContentSet shipping = sh39_content_gate_set(); valid = valid && sh39_content_gate_add(shipping, "openc.exe");
    if valid { valid = sh39_content_gate_package_pair(gate, "shipping", "", shipping, manifest); }
    DBuffer after_bytes = d_buffer_create(33554432); DBuffer after = d_buffer_create(65); bool unchanged = sh39_content_gate_read(gate.compiler, 33554432, after_bytes);
    winmd_sha256_hex(after_bytes.data, after_bytes.length, after); unchanged = unchanged && d_buffer_text(after) == d_buffer_text(before);
    sh39_content_gate_assert(gate, unchanged, "compiler SHA-256 unchanged after both archive pairs");
    d_buffer_destroy(after_bytes); d_buffer_destroy(after); d_buffer_destroy(before); d_buffer_destroy(prefix); d_buffer_destroy(manifest);
    ptr byte shipping_owner = reinterpret(ptr byte, &shipping); sh39_content_gate_set_destroy(shipping_owner); return valid && unchanged;
}
