import system.memory;
import system.text;

text sh39_snapshot_resource_signature(usize index) {
    text[13] signatures = {"usizesh28_content_count()", "usizesh28_content_total_decoded_bytes()", "textsh28_content_bundle_hash()", "textsh28_content_path(usizeid)",
        "usizesh28_content_decoded_bytes(usizeid)", "textsh28_content_sha256(usizeid)", "usizesh28_content_packed_bytes(usizeid)", "textsh28_content_packed(usizeid)",
        "textsh28_content_module_path(textmodule)", "usizesh28_content_module_count()", "textsh28_content_module_name(usizeindex)",
        "usizesh28_content_module_source_count(textmodule)", "textsh28_content_module_source_path(textmodule,usizeindex)"};
    if index >= 13 { return ""; } return signatures[index];
}

unsafe text sh39_snapshot_resource_token(ref Sh39MetadataUnit unit, usize index) {
    return project_slice(d_buffer_text(unit.source), read_record_field(unit.token_data, index, 1), read_record_field(unit.token_data, index, 2));
}

unsafe bool sh39_snapshot_resource_shape(text source) {
    Sh39MetadataUnit unit = sh39_unit_create(source); bool valid = unit.ok; usize cursor = 0; usize count = 0;
    DBuffer signature = d_buffer_create(1024);
    while valid && cursor + 2 < unit.tokens.length {
        text name = sh39_snapshot_resource_token(unit, cursor + 1);
        if !starts_with_ascii(name, 0, "sh28_content_") || !sh39_commands_token(unit, cursor + 2, "(") { cursor = cursor + 1; continue; }
        signature.length = 0; usize end = cursor;
        while end < unit.tokens.length && !sh39_commands_token(unit, end, "{") { d_put(signature, sh39_snapshot_resource_token(unit, end)); end = end + 1; }
        valid = end < unit.tokens.length && signature.ok && d_buffer_text(signature) == sh39_snapshot_resource_signature(count);
        usize depth = 1; end = end + 1;
        while valid && depth != 0 && end < unit.tokens.length {
            if sh39_commands_token(unit, end, "{") { depth = depth + 1; }
            if sh39_commands_token(unit, end, "}") { depth = depth - 1; } end = end + 1;
        }
        valid = valid && depth == 0; cursor = end; count = count + 1;
    }
    valid = valid && count == 13; d_buffer_destroy(signature); sh39_unit_destroy(unit); return valid;
}

unsafe bool sh39_snapshot_resource_members(text project_source, text manifest_source) {
    Sh39ReferenceJson project = sh39_jcreate(project_source); Sh39ReferenceJson manifest = sh39_jcreate(manifest_source);
    usize files = sh39_jfield(project, sh39_jfield(project, 0, "modules"), "openc.selfhost.main");
    usize resources = sh39_jfield(manifest, 0, "resources"); usize expected = sh39_jcount(manifest, resources);
    bool valid = project.ok && manifest.ok && expected > 0 && expected <= 192 && sh39_jkind(project, files, 2) &&
        sh39_jget(manifest, 0, "schema") == "openc.sh28.content.v1";
    Sh39ReferenceGateNames actual = sh39_gate_names_create(); usize index = 0; usize indexes = 0;
    while valid && index < sh39_jcount(project, files) {
        text name = sh39_jstr(project, sh39_jat(project, files, index));
        if name == "source/sh28_content_index.p" { indexes = indexes + 1; }
        if starts_with_ascii(name, 0, "source/sh28_content_data_") { valid = sh39_gate_name_find(actual, name) == actual.records.length && sh39_gate_name_add(actual, name); }
        index = index + 1;
    }
    valid = valid && indexes == 1 && actual.records.length == expected; index = 0;
    while valid && index < expected {
        usize entry = sh39_jat(manifest, resources, index); DBuffer name = d_buffer_create(128); d_put(name, "source/sh28_content_data_");
        if index < 10 { d_put_byte(name, 48); } d_put_usize(name, index); d_put(name, ".p");
        valid = name.ok && sh39_jnumber(manifest, entry, "id") == index && sh39_gate_name_find(actual, d_buffer_text(name)) < actual.records.length;
        d_buffer_destroy(name); index = index + 1;
    }
    sh39_gate_names_destroy(actual); sh39_jdestroy(project); sh39_jdestroy(manifest); return valid;
}

unsafe bool sh39_snapshot_resources_valid(text root, text project) {
    DBuffer index = sh39_library_read(sh39_library_join(root, "compiler/selfhost/source/sh28_content_index.p"), 4194304);
    DBuffer manifest = sh39_library_read(sh39_library_join(root, "compiler/selfhost/sh28_content_manifest.json"), 4194304);
    bool valid = index.ok && manifest.ok && sh39_snapshot_resource_shape(d_buffer_text(index)) && sh39_snapshot_resource_members(project, d_buffer_text(manifest));
    d_buffer_destroy(index); d_buffer_destroy(manifest); return valid;
}
