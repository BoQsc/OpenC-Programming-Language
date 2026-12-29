import system.file;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_content_gate_pe_test() {
    DBuffer image = d_buffer_create(33554433); if image.data == null { return false; }
    usize index = 0; while index < 256 { *(image.data + index) = cast(byte, 0); index = index + 1; }
    *(image.data) = cast(byte, 77); *(image.data + 1) = cast(byte, 90);
    sh28_u32(image.data, 60, 64); sh28_u32(image.data, 64, 17744);
    *(image.data + 68) = cast(byte, 100); *(image.data + 69) = cast(byte, 134); *(image.data + 70) = cast(byte, 1);
    *(image.data + 84) = cast(byte, 112); *(image.data + 88) = cast(byte, 11); *(image.data + 89) = cast(byte, 2);
    sh28_u32(image.data, 148, 240); sh28_u32(image.data, 216, 512); sh28_u32(image.data, 220, 240);
    image.length = 12582913; bool above_goal = sh39_content_gate_pe(image);
    image.length = 33554432; bool boundary = sh39_content_gate_pe(image);
    image.length = 33554433; bool oversized = sh39_content_gate_pe(image);
    image.length = 12582913; sh28_u32(image.data, 220, 200); bool outside_headers = sh39_content_gate_pe(image);
    d_buffer_destroy(image); return above_goal && boundary && !oversized && !outside_headers;
}

unsafe bool sh39_content_gate_rng_test() {
    ptr byte state = memory.alloc(5000); scope memory.free(state);
    DBuffer words = d_buffer_create(40000); DBuffer digest = d_buffer_create(65);
    if state == null || words.data == null || digest.data == null { d_buffer_destroy(words); d_buffer_destroy(digest); return false; }
    sh39_content_gate_mt_seed(state); usize index = 0;
    while index < 10000 {
        usize value = sh39_content_gate_mt_word(state); usize octet = 0;
        while octet < 4 { d_put_byte(words, cast(u8, (value >> (octet * 8)) & 255)); octet = octet + 1; }
        index = index + 1;
    }
    winmd_sha256_hex(words.data, words.length, digest);
    bool valid = words.ok && d_buffer_text(digest) == "f85e192bee43b1240a05d532f446b1a18c3d176c95cb1a952051276574b46408";
    d_buffer_destroy(words); d_buffer_destroy(digest); return valid;
}

unsafe bool sh39_content_gate_package_test(text directory) {
    status created = sh28_template_create_directory(directory); if !created.ok { return false; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = process.executable_path(), root = directory, output = directory, observations = d_buffer_create(1048576), assertions = 0, failures = 0, commands = 0};
    Sh39ContentSet names = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &names); scope sh39_content_gate_set_destroy(owner);
    bool valid = sh39_content_gate_add(names, "a.txt") && sh39_content_gate_add(names, "MANIFEST.sha256") && sh39_content_gate_write(sh39_resources_join(directory, "a.txt"), "abc");
    sh39_content_gate_set_sort(names);
    DBuffer manifest = d_buffer_create(256); d_put(manifest, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  a.txt\n");
    valid = valid && sh39_content_gate_package_pair(gate, "source", "OpenC-test", names, manifest);
    text first = sh39_resources_join(directory, "source-a.zip");
    DBuffer archive = d_buffer_create(1048576); valid = valid && sh39_content_gate_read(first, 1048576, archive);
    if valid {
        *(archive.data + 12) = cast(byte, 34); text corrupt = sh39_resources_join(directory, "bad-date.zip");
        status written = file.write_bytes(corrupt, archive.data, archive.length);
        valid = written.ok && !sh39_content_gate_archive_verify(corrupt, "OpenC-test", names, directory, gate.compiler, manifest, false);
        *(archive.data + 12) = cast(byte, 33);
        bool readable = true; usize cursor = 0; usize index = 0;
        while readable && index < names.count {
            usize size = cli_zip_read_u32(archive.data, archive.length, cursor + 18, readable);
            usize length = cli_zip_read_u16(archive.data, archive.length, cursor + 26, readable);
            usize extra = cli_zip_read_u16(archive.data, archive.length, cursor + 28, readable);
            cursor = cursor + 30 + length + extra + size; index = index + 1;
        }
        if readable && cursor + 5 < archive.length {
            *(archive.data + cursor + 5) = cast(byte, 0); corrupt = sh39_resources_join(directory, "bad-system.zip");
            status metadata = file.write_bytes(corrupt, archive.data, archive.length);
            valid = valid && metadata.ok && !sh39_content_gate_archive_verify(corrupt, "OpenC-test", names, directory, gate.compiler, manifest, false);
        } else { valid = false; }
        valid = valid && sh39_content_gate_write(sh39_resources_join(directory, "a.txt"), "abd") &&
            !sh39_content_gate_archive_verify(first, "OpenC-test", names, directory, gate.compiler, manifest, false);
    }
    Sh39ContentSet shipping = sh39_content_gate_set(); ptr byte shipping_owner = reinterpret(ptr byte, &shipping); scope sh39_content_gate_set_destroy(shipping_owner);
    valid = valid && sh39_content_gate_add(shipping, "openc.exe") && sh39_content_gate_package_pair(gate, "shipping", "", shipping, manifest);
    d_buffer_destroy(archive); d_buffer_destroy(manifest); d_buffer_destroy(gate.observations); return valid;
}

unsafe bool sh39_content_gate_set_test() {
    Sh39ContentSet values = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &values); scope sh39_content_gate_set_destroy(owner);
    bool parsed = sh39_content_gate_groups("{\"a\":[\"z.p\",\"a.p\"],\"b\":[\"z.p\"]}", values, "compiler/selfhost/");
    sh39_content_gate_set_sort(values);
    return parsed && values.count == 2 && sh39_content_gate_set_at(values, 0) == "compiler/selfhost/a.p" && sh39_content_gate_set_at(values, 1) == "compiler/selfhost/z.p";
}
