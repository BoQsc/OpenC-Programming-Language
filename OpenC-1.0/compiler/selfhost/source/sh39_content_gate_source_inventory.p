import system.memory;
import system.text;

unsafe bool sh39_content_gate_lines(text value, ref Sh39ContentSet set, bool header) {
    usize cursor = 0;
    if header { while cursor < text.byte_length(value) && byte_at_or_zero(value, cursor) != 10 { cursor = cursor + 1; } cursor = cursor + 1; }
    while cursor < text.byte_length(value) {
        usize start = cursor; while cursor < text.byte_length(value) && byte_at_or_zero(value, cursor) != 10 { cursor = cursor + 1; }
        usize count = cursor - start; if count != 0 && byte_at_or_zero(value, start + count - 1) == 13 { count = count - 1; }
        if count != 0 && !sh39_content_gate_add(set, project_slice(value, start, count)) { return false; } cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_content_gate_source_inventory(ref Sh39ContentGate gate, bool require_plan) {
    Sh39ContentSet source = sh39_content_gate_set(); Sh39ContentSet other = sh39_content_gate_set(); Sh39ContentSet canonical = sh39_content_gate_set();
    Sh39ContentSet registered = sh39_content_gate_set(); Sh39ContentSet registered_other = sh39_content_gate_set();
    Sh39ContentSet plan = sh39_content_gate_set(); Sh39ContentSet required = sh39_content_gate_set(); Sh39ContentSet listed = sh39_content_gate_set();
    ptr byte source_owner = reinterpret(ptr byte, &source); scope sh39_content_gate_set_destroy(source_owner);
    ptr byte other_owner = reinterpret(ptr byte, &other); scope sh39_content_gate_set_destroy(other_owner);
    ptr byte canonical_owner = reinterpret(ptr byte, &canonical); scope sh39_content_gate_set_destroy(canonical_owner);
    ptr byte registered_owner = reinterpret(ptr byte, &registered); scope sh39_content_gate_set_destroy(registered_owner);
    ptr byte registered_other_owner = reinterpret(ptr byte, &registered_other); scope sh39_content_gate_set_destroy(registered_other_owner);
    ptr byte plan_owner = reinterpret(ptr byte, &plan); scope sh39_content_gate_set_destroy(plan_owner);
    ptr byte required_owner = reinterpret(ptr byte, &required); scope sh39_content_gate_set_destroy(required_owner);
    ptr byte listed_owner = reinterpret(ptr byte, &listed); scope sh39_content_gate_set_destroy(listed_owner);
    bool prepared = sh39_content_gate_required(gate.root, source, other, canonical);
    DBuffer contract = d_buffer_create(4194304); DBuffer release_plan = d_buffer_create(4194304); DBuffer inventory = d_buffer_create(16777216);
    ptr byte contract_owner = reinterpret(ptr byte, &contract); scope d_buffer_destroy_owner(contract_owner);
    ptr byte release_plan_owner = reinterpret(ptr byte, &release_plan); scope d_buffer_destroy_owner(release_plan_owner);
    ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    prepared = prepared && sh39_content_gate_read(sh39_resources_join(gate.root, "SOURCE_COMPLETENESS_CONTRACT.json"), 4194303, contract) &&
        sh39_content_gate_read(sh39_resources_join(gate.root, "release/SH21_NATIVE_RELEASE_PLAN.tsv"), 4194303, release_plan) &&
        sh39_content_gate_read(sh39_resources_join(gate.root, "SOURCE_IMPLEMENTATION_INVENTORY.json"), 16777215, inventory);
    prepared = prepared && sh39_content_gate_groups(sh39_json_field(d_buffer_text(contract), "groups"), registered, "") &&
        sh39_content_gate_array(sh39_json_field(d_buffer_text(contract), "required_non_source"), registered_other, "") &&
        sh39_content_gate_lines(d_buffer_text(release_plan), plan, true);
    sh39_content_gate_assert(gate, prepared, "complete retained inventory inputs and required path discovery");
    if !prepared { return false; }
    usize index = 0;
    while index < source.count {
        text name = sh39_content_gate_set_at(source, index);
        sh39_content_gate_assert(gate, sh39_content_gate_has(registered, name), sh39_resources_join("source contract", name));
        if starts_with_ascii(name, 0, "compiler/selfhost/source/") { sh39_content_gate_assert(gate, sh39_content_gate_has(canonical, name), sh39_resources_join("canonical compiler project", name)); }
        if !sh39_content_gate_add(required, name) { return false; } index = index + 1;
    }
    index = 0;
    while index < other.count {
        text name = sh39_content_gate_set_at(other, index);
        sh39_content_gate_assert(gate, sh39_content_gate_has(registered_other, name), sh39_resources_join("non-source contract", name));
        if !sh39_content_gate_add(required, name) { return false; } index = index + 1;
    }
    index = 0;
    while index < registered.count { if !sh39_content_gate_add(required, sh39_content_gate_set_at(registered, index)) { return false; } index = index + 1; }
    index = 0;
    while index < registered_other.count { if !sh39_content_gate_add(required, sh39_content_gate_set_at(registered_other, index)) { return false; } index = index + 1; }
    sh39_content_gate_set_sort(required);
    DBuffer fragment = d_buffer_create(2097152); DBuffer expected = d_buffer_create(2097152);
    sh39_content_gate_fragment(required, expected);
    index = 0;
    while index < required.count {
        text name = sh39_content_gate_set_at(required, index);
        bool expected_empty = starts_with_ascii(name, 0, "tests/sh39/") && sh39_content_gate_has(registered_other, name);
        DBuffer bytes = d_buffer_create(16777216); bool exists = sh39_content_gate_read(sh39_resources_join(gate.root, name), 16777215, bytes) && (bytes.length != 0 || expected_empty);
        d_buffer_destroy(bytes); sh39_content_gate_assert(gate, exists, sh39_resources_join("present and nonempty", name));
        if require_plan { sh39_content_gate_assert(gate, sh39_content_gate_has(plan, name), sh39_resources_join("release plan", name)); }
        index = index + 1;
    }
    bool fragment_read = sh39_content_gate_read(sh39_resources_join(gate.root, "compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv"), 2097151, fragment);
    DBuffer normalized = d_buffer_create(fragment.length + 1); index = 0;
    while index < fragment.length { u8 value = cast(u8, *(fragment.data + index)); if value == 13 && index + 1 < fragment.length && *(fragment.data + index + 1) == cast(byte, 10) { index = index + 1; value = 10; } d_put_byte(normalized, value); index = index + 1; }
    sh39_content_gate_assert(gate, fragment_read && expected.ok && normalized.ok && d_buffer_text(expected) == d_buffer_text(normalized), "complete sorted release additions fragment byte-current");
    d_buffer_destroy(fragment); d_buffer_destroy(expected); d_buffer_destroy(normalized);
    text rows = sh39_json_field(d_buffer_text(inventory), "files"); JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(rows, state, 91) { sh39_content_gate_assert(gate, false, "inventory file rows parse"); return false; }
    while !state.failed {
        project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; }
        usize start = state.cursor; project_json_skip_value(rows, state); text row = project_slice(rows, start, state.cursor - start);
        text name = sh39_decoded_field(row, "path");
        if state.failed || !sh39_relative_safe(name) || !sh39_content_gate_add(listed, name) { return false; }
        DBuffer bytes = d_buffer_create(16777216); bool exists = sh39_content_gate_read(sh39_resources_join(gate.root, name), 16777215, bytes);
        if exists {
            DBuffer digest = d_buffer_create(65); winmd_sha256_hex(bytes.data, bytes.length, digest);
            bool exact = d_buffer_text(digest) == sh39_decoded_field(row, "sha256");
            if !exact {
                DBuffer lf = d_buffer_create(bytes.length + 1); usize cursor = 0;
                while cursor < bytes.length { u8 value = cast(u8, *(bytes.data + cursor)); if value == 13 && cursor + 1 < bytes.length && *(bytes.data + cursor + 1) == cast(byte, 10) { cursor = cursor + 1; value = 10; } d_put_byte(lf, value); cursor = cursor + 1; }
                digest.length = 0; winmd_sha256_hex(lf.data, lf.length, digest); exact = lf.ok && d_buffer_text(digest) == sh39_decoded_field(row, "canonical_lf_sha256"); d_buffer_destroy(lf);
            }
            sh39_content_gate_assert(gate, exact, sh39_resources_join("inventory raw or canonical-LF digest", name)); d_buffer_destroy(digest);
        } else {
            usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel);
            if !opened.ok { d_buffer_destroy(bytes); return false; }
            usize function = sh39_content_gate_export(kernel, "GetFileAttributesW");
            ptr byte wide = sh28_platform_utf16(sh39_resources_join(gate.root, name));
            usize attributes = sh39_content_gate_call(function, 1, sh28_platform_word(wide), 0, 0, 0, 0, 0) & 4294967295;
            memory.free(wide); sh28_platform_library_close(kernel);
            if attributes != 4294967295 && (attributes & 16) == 0 { sh39_content_gate_assert(gate, false, sh39_resources_join("inventory regular file unreadable or beyond bounded read capacity", name)); }
        }
        d_buffer_destroy(bytes); project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; }
        if !project_json_take(rows, state, 44) { return false; }
    }
    index = 0; while index < source.count { text name = sh39_content_gate_set_at(source, index); sh39_content_gate_assert(gate, sh39_content_gate_has(listed, name), sh39_resources_join("source implementation inventory", name)); index = index + 1; }
    return gate.failures == 0;
}
