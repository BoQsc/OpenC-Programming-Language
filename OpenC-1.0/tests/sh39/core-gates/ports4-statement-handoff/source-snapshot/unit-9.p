import system.text;

usize sh39_lifetime_count(text gate) {
    if gate == "native-cleanup" || gate == "native-cleanup-coff" { return 63; }
    if gate == "resource-fields" { return 42; }
    if gate == "worker-resources" { return 9; }
    return 0;
}

usize sh39_lifetime_modes(text gate) {
    if gate == "native-cleanup" || gate == "native-cleanup-coff" { return 2; }
    if gate == "resource-fields" || gate == "worker-resources" { return 1; }
    return 0;
}

text sh39_lifetime_digest(text gate) {
    if gate == "native-cleanup" { return "95f1c09b1cb6ed69f74c94a7ededb51e971b458d2706a7fa919c17b99b777425"; }
    if gate == "native-cleanup-coff" { return "391aa818b475c737d43fed532be7413d2fc1529e6a7d39cb26b87afb5a0d0828"; }
    if gate == "resource-fields" { return "e07261afdb0e1135cfa15313856d2c465b4773a0a855f5bbe33fb9b847a886a7"; }
    if gate == "worker-resources" { return "43df6cca5b24d8c4da8a4c76cff283375d0b84561a71b71dc154e6d2a552b3b2"; }
    return "";
}

unsafe bool sh39_lifetime_inventory(text spec, text gate) {
    usize required = sh39_lifetime_count(gate);
    if required == 0 || !sh39_json_valid(spec) || sh39_library_field(spec, "schema") != "openc.sh39.lifetime_golden.v1" ||
        sh39_library_field(spec, "gate") != gate || sh39_json_integer(spec, "case_count") != required ||
        sh39_json_integer(spec, "required_observations") != required * sh39_lifetime_modes(gate) ||
        sh39_library_raw(spec, "allow_selection") != "false" { return false; }
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    DBuffer seen = d_buffer_create(32768); d_put_byte(seen, 10); bool okay = true;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } text name = sh39_library_field(row, "name");
        DBuffer key = d_buffer_create(128); d_put_byte(key, 10); d_put(key, name); d_put_byte(key, 10);
        if !sh39_semantic_name(name) || native_contains(d_buffer_text(seen), d_buffer_text(key)) { okay = false; }
        d_put(seen, name); d_put_byte(seen, 10); d_buffer_destroy(key); count = count + 1;
        if count > required { okay = false; break; }
    }
    okay = okay && seen.ok && !state.failed && count == required; d_buffer_destroy(seen); return okay;
}

unsafe bool sh39_lifetime_sources(text root, text spec, text gate, ref DBuffer bindings) {
    bool okay = true;
    if gate == "worker-resources" {
        okay = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_library_field(spec, "authority_sha256"), bindings);
    } else { okay = sh39_semantic_sources(root, spec, bindings); }
    text authorities = sh39_library_raw(spec, "authorities");
    if authorities != "" {
        JsonState state = JsonState{cursor = 0, failed = false};
        while !state.failed {
            text authority = sh39_library_next(authorities, state); if authority == "" { break; }
            bool bound = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(authority, "path")), sh39_library_field(authority, "sha256"), bindings);
            okay = bound && okay;
        }
        okay = !state.failed && okay;
    }
    if gate == "resource-fields" {
        text filename = sh39_library_join(root, "standard_library/system.memory/source/memory.p"); DBuffer digest = d_buffer_create(65);
        bool hashed = sh39_semantic_hash(filename, 131072, digest); d_put(bindings, filename); d_put_byte(bindings, 0);
        d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10); d_buffer_destroy(digest); okay = hashed && okay;
    }
    return okay && bindings.ok;
}
