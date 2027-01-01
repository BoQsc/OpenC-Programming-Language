import system.file;
import system.memory;
import system.text;

unsafe bool sh39_cc_object_corruptions(ref Sh39ContentGate gate, text project, text prefix, text expected_hash, usize sources) {
    DBuffer filename = d_buffer_create(32768); d_put(filename, prefix); d_put(filename, ".bundle"); text bundle_path = d_buffer_text(filename);
    DBuffer original = d_buffer_create(33554432); bool valid = sh39_content_gate_read(bundle_path, 33554432, original); bool readable = true;
    valid = valid && cli_zip_read_u32(original.data, original.length, 0, readable) == 1112425295 && cli_zip_read_u32(original.data, original.length, 4, readable) == 1 &&
        cli_zip_read_u32(original.data, original.length, 8, readable) == 32 && cli_zip_read_u32(original.data, original.length, 12, readable) == sources && readable;
    usize partition = 0; usize selected = 32; usize selected_offset = 0; usize selected_length = 0; usize code = 0; usize unwind = 0;
    while valid && partition < 32 {
        usize slot = 16 + partition * 136; usize offset = cli_zip_read_u32(original.data, original.length, slot + 128, valid); usize length = cli_zip_read_u32(original.data, original.length, slot + 132, valid);
        valid = valid && offset <= original.length && length <= original.length - offset;
        DBuffer digest = d_buffer_create(65); if valid { winmd_sha256_hex(original.data + offset, length, digest); valid = digest.ok && cli_zip_bytes_equal(digest.data, original.data + slot + 64, 64); }
        if valid && length > 40 {
            usize relocations = cli_zip_read_u32(original.data, original.length, offset + 32, valid);
            if relocations != 0 { selected = partition; selected_offset = offset; selected_length = length; code = cli_zip_read_u32(original.data, original.length, offset + 24, valid); unwind = cli_zip_read_u32(original.data, original.length, offset + 28, valid); d_buffer_destroy(digest); break; }
        }
        d_buffer_destroy(digest); partition = partition + 1;
    }
    valid = valid && selected < 32 && code >= 3 && selected_length >= 48 + code + unwind;
    sh39_content_gate_assert(gate, valid, "bundle magic/version/32 partitions/source count and authenticated selected code-plus-relocation payload");
    text[6] names = {"bad-magic", "wrong-source-group", "invalid-function-symbol", "invalid-relocation", "invalid-runtime-data-relocation", "truncated"}; usize index = 0;
    while valid && index < 6 {
        DBuffer damaged = d_buffer_create(selected_length + 1); d_put_raw(damaged, original.data + selected_offset, selected_length);
        if index == 0 { *(damaged.data) = cast(byte, cast(u8, *(damaged.data)) ^ cast(u8, 1)); }
        else if index == 1 { sh28_u32(damaged.data, 8, 4294967295); }
        else if index == 2 { sh28_u32(damaged.data, 16, 4294967295); }
        else if index == 3 { sh28_u32(damaged.data, 40 + code + unwind, code - 3); }
        else if index == 4 { sh28_u32(damaged.data, 44 + code + unwind, 3221225984); }
        else { damaged.length = damaged.length - 1; }
        DBuffer forged = d_buffer_create(33554432); bool written = sh39_cc_bundle_forge(original, selected, damaged, forged);
        if written { status saved = file.write_bytes(bundle_path, forged.data, forged.length); written = saved.ok; }
        Sh39CacheBuild result = sh39_cc_build_result(); bool recovered = written && sh39_cc_artifact(gate, gate.compiler, project, names[index], true, 32, prefix, result) && sh39_cc_cache_expected(gate, result, "31", "1", expected_hash);
        ptr byte owner = reinterpret(ptr byte, &result); sh39_cc_build_destroy(owner); d_buffer_destroy(damaged); d_buffer_destroy(forged); valid = valid && recovered; index = index + 1;
    }
    if valid {
        sh28_u32(original.data, 4, 4294967295); status written = file.write_bytes(bundle_path, original.data, original.length); Sh39CacheBuild result = sh39_cc_build_result();
        valid = written.ok && sh39_cc_artifact(gate, gate.compiler, project, "cache-version-change", true, 32, prefix, result) && sh39_cc_cache_expected(gate, result, "0", "32", expected_hash);
        ptr byte owner = reinterpret(ptr byte, &result); sh39_cc_build_destroy(owner);
    }
    d_buffer_destroy(original); d_buffer_destroy(filename); return valid && index == 6;
}

unsafe bool sh39_cc_frontend_corruptions(ref Sh39ContentGate gate, text project, text prefix, text expected_hash) {
    DBuffer filename = d_buffer_create(32768); d_put(filename, prefix); d_put(filename, ".frontend"); text path = d_buffer_text(filename);
    DBuffer original = d_buffer_create(8388608); bool valid = sh39_content_gate_read(path, 8388608, original) && original.length >= 64;
    DBuffer digest = d_buffer_create(65); if valid { winmd_sha256_hex(original.data, original.length - 64, digest); valid = digest.ok && cli_zip_bytes_equal(digest.data, original.data + original.length - 64, 64); }
    d_buffer_destroy(digest); sh39_content_gate_assert(gate, valid, "frontend payload authenticated by original exact trailing SHA-256");
    bool readable = true; usize type_offset = cli_zip_read_u32(original.data, original.length, 24, readable); usize symbol_offset = cli_zip_read_u32(original.data, original.length, 28, readable); usize detail_offset = cli_zip_read_u32(original.data, original.length, 32, readable);
    usize[7] offsets = {0,4,24,symbol_offset,symbol_offset + 16,detail_offset + 16,type_offset + 728};
    usize[7] values = {0,4294967295,0,4294967295,4294967295,4294967295,18};
    text names = "frontend-checksum\0frontend-version\0frontend-extent\0frontend-symbol-kind\0frontend-symbol-span\0frontend-symbol-owner\0frontend-type-cycle\0frontend-oversize\0frontend-missing\0";
    valid = valid && readable; usize index = 0;
    while valid && index < 9 {
        bool written = false;
        if index < 7 {
            DBuffer changed = d_buffer_create(original.length); d_put_raw(changed, original.data, original.length);
            written = offsets[index] <= original.length - 4; if written { sh28_u32(changed.data, offsets[index], values[index]); if index != 0 { written = sh39_cc_rehash_tail(changed); } }
            if written { status saved = file.write_bytes(path, changed.data, changed.length); written = saved.ok; } d_buffer_destroy(changed);
        } else if index == 7 { written = sh39_cc_sized_file(path, 8388609); }
        else { written = sh39_cc_delete(path, false); }
        Sh39CacheBuild result = sh39_cc_build_result(); bool built = written && sh39_cc_artifact(gate, gate.compiler, project, sh39_ci_table_value(names, index), true, 32, prefix, result);
        bool misses = built && sh39_cc_counter(result, "frontend_cache", "predeclare_hits", "0");
        if index < 7 { misses = misses && sh39_cc_counter(result, "frontend_cache", "resolution_hits", "0"); }
        misses = misses && sh39_cc_counter(result, "object_cache", "hits", "32") && d_buffer_text(result.hash) == expected_hash;
        sh39_content_gate_assert(gate, misses, "rejected unauthenticated/structurally forged/oversized/missing frontend reparses with native objects retained and exact original output");
        ptr byte owner = reinterpret(ptr byte, &result); sh39_cc_build_destroy(owner); valid = valid && misses; index = index + 1;
    }
    d_buffer_destroy(original); d_buffer_destroy(filename); return valid && index == 9;
}
