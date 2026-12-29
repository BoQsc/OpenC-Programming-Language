import system.memory;
import system.text;

bool sh39_registration_sha(text value) {
    if text.byte_length(value) != 64 { return false; } usize index = 0;
    while index < 64 { u8 digit = byte_at_or_zero(value, index); if !((digit >= 48 && digit <= 57) || (digit >= 97 && digit <= 102)) { return false; } index = index + 1; }
    return true;
}

unsafe usize sh39_registration_api_match(ref Sh39ReferenceJson metadata, usize source, usize declaration, usize member,
    text kind, text parent, ref Sh39ReferenceJson api, ptr byte used) {
    usize entries = sh39_jfield(api, 0, "entries"); usize index = 0; usize found = api.nodes.length; usize selected = 0;
    usize subject = declaration; if kind == "field" { subject = member; }
    text signature = sh39_jget(metadata, subject, "signature");
    while index < sh39_jcount(api, entries) {
        usize entry = sh39_jat(api, entries, index);
        bool matches = sh39_jget(api, entry, "module") == sh39_jget(metadata, source, "module") &&
            sh39_jget(api, entry, "source") == sh39_jget(metadata, source, "source") && sh39_jget(api, entry, "kind") == kind &&
            sh39_jget(api, entry, "signature") == signature;
        if kind == "field" { matches = matches && sh39_jget(api, entry, "api_id") == text.concat(text.concat(parent, "."), sh39_jget(metadata, subject, "name")); }
        if matches { if found != api.nodes.length { return api.nodes.length; } found = entry; selected = index; }
        index = index + 1;
    }
    if found == api.nodes.length || *(used + selected) != cast(byte, 0) { return api.nodes.length; }
    bool valid = sh39_jget(api, found, "source_sha256") == sh39_jget(metadata, source, "source_sha256") &&
        sh39_registration_sha(sh39_jget(api, found, "contract_sha256")) && sh39_topics_id(sh39_jget(api, found, "api_id")) &&
        sh39_jget(api, found, "source_declaration_id") != "" && sh39_jnumber(api, found, "line") == sh39_jnumber(metadata, declaration, "source_line") &&
        sh39_jraw(api, sh39_jfield(api, found, "execution_verified")) == "false" &&
        sh39_jget(api, found, "support") == "source_declaration_and_authored_contract" &&
        sh39_jcount(api, sh39_jfield(api, found, "contract_sections")) != 0;
    if !valid { return api.nodes.length; } *(used + selected) = cast(byte, 1); return found;
}

unsafe bool sh39_registration_api_coverage(ref Sh39ReferenceJson metadata, ref Sh39ReferenceJson api) {
    usize sources = sh39_jfield(metadata, 0, "sources"); usize entries = sh39_jfield(api, 0, "entries"); usize count = sh39_jcount(api, entries);
    bool ok = metadata.ok && api.ok && sh39_jkind(metadata, sources, 2) && sh39_jcount(metadata, sources) != 0 && sh39_jkind(api, entries, 2) && count != 0;
    ptr byte used = memory.alloc(count + 1); usize index = 0; while index <= count { *(used + index) = cast(byte, 0); index = index + 1; }
    Sh39ReferenceGateNames ids = sh39_gate_names_create(); Sh39ReferenceGateNames declaration_ids = sh39_gate_names_create(); index = 0;
    while ok && index < count {
        usize row = sh39_jat(api, entries, index); text id = sh39_jget(api, row, "api_id"); text declaration_id = sh39_jget(api, row, "source_declaration_id");
        ok = sh39_gate_name_find(ids, id) == ids.records.length && sh39_gate_name_add(ids, id) &&
            sh39_gate_name_find(declaration_ids, declaration_id) == declaration_ids.records.length && sh39_gate_name_add(declaration_ids, declaration_id);
        index = index + 1;
    }
    index = 0;
    while ok && index < sh39_jcount(metadata, sources) {
        usize source = sh39_jat(metadata, sources, index); usize declarations = sh39_jfield(metadata, source, "declarations"); usize declaration_index = 0;
        ok = sh39_registration_sha(sh39_jget(metadata, source, "source_sha256"));
        while ok && declaration_index < sh39_jcount(metadata, declarations) {
            usize declaration = sh39_jat(metadata, declarations, declaration_index); text kind = sh39_jget(metadata, declaration, "kind");
            usize matched = sh39_registration_api_match(metadata, source, declaration, 0, kind, "", api, used); ok = matched < api.nodes.length;
            if ok && (kind == "struct" || kind == "resource") {
                text parent = sh39_jget(api, matched, "api_id"); usize members = sh39_jfield(metadata, declaration, "members"); usize member_index = 0;
                while ok && member_index < sh39_jcount(metadata, members) {
                    ok = sh39_registration_api_match(metadata, source, declaration, sh39_jat(metadata, members, member_index), "field", parent, api, used) < api.nodes.length;
                    member_index = member_index + 1;
                }
            }
            declaration_index = declaration_index + 1;
        }
        index = index + 1;
    }
    index = 0; while index < count { ok = ok && *(used + index) == cast(byte, 1); index = index + 1; }
    ok = ok && metadata.ok && api.ok; memory.free(used); sh39_gate_names_destroy(ids); sh39_gate_names_destroy(declaration_ids); return ok;
}

unsafe bool sh39_registration_compiler_membership(text root) {
    DBuffer raw = sh39_gate_read(sh39_reference_path(root, "compiler/selfhost/openc.project.json"), 262144);
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw);
    usize modules = sh39_jfield(project, 0, "modules"); usize sources = sh39_jfield(project, modules, "openc.selfhost.main");
    Sh39ReferenceGateNames registered = sh39_gate_names_create(); bool ok = project.ok && sh39_jkind(project, sources, 2) && sh39_jcount(project, sources) != 0; usize index = 0;
    while ok && index < sh39_jcount(project, sources) {
        text relative = sh39_jstr(project, sh39_jat(project, sources, index));
        ok = sh39_relative_path(relative) && sh39_gate_name_find(registered, relative) == registered.records.length && sh39_gate_name_add(registered, relative);
        index = index + 1;
    }
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0};
    bool opened = sh39_directory_api(api); DBuffer names = d_buffer_create(1048576);
    ok = ok && opened && sh39_register_walk(sh39_reference_path(root, "compiler/selfhost"), "source", 0, api, names);
    NativeCursor cursor = NativeCursor{value = 0};
    while ok && cursor.value < names.length {
        TextSpan line = native_next_line(d_buffer_text(names), cursor); text name = text.from_utf8(names.data + line.start, line.length);
        if cli_release_has_suffix(name, ".p") { ok = sh39_gate_name_find(registered, name) < registered.records.length; }
    }
    index = 0;
    while ok && index < registered.records.length {
        text relative = sh39_gate_name(registered, index);
        ok = sh39_links_attributes(sh39_reference_path(sh39_reference_path(root, "compiler/selfhost"), relative)) != 4294967295; index = index + 1;
    }
    if api.library != 0 { sh28_platform_library_close(api.library); }
    d_buffer_destroy(names); sh39_jdestroy(project); sh39_gate_names_destroy(registered); return ok;
}

unsafe bool sh39_registration_api_mutations(ref Sh39ReferenceJson metadata, ref Sh39ReferenceJson api) {
    Sh39ReferenceJson missing = sh39_jcreate("{\"entries\":[]}"); bool missing_rejected = !sh39_registration_api_coverage(metadata, missing); sh39_jdestroy(missing);
    usize entries = sh39_jfield(api, 0, "entries"); DBuffer changed = d_buffer_create(4194304); d_put(changed, "{\"entries\":["); usize index = 0;
    while index < sh39_jcount(api, entries) { if index != 0 { d_put(changed, ","); } sh39_jemit(api, sh39_jat(api, entries, index), changed, false, false, 0); index = index + 1; }
    if index != 0 { d_put(changed, ","); sh39_jemit(api, sh39_jat(api, entries, 0), changed, false, false, 0); } d_put(changed, "]}");
    Sh39ReferenceJson duplicate = sh39_jcreate(d_buffer_text(changed)); bool duplicate_rejected = duplicate.ok && !sh39_registration_api_coverage(metadata, duplicate);
    sh39_jdestroy(duplicate); d_buffer_destroy(changed); return missing_rejected && duplicate_rejected;
}

unsafe bool sh39_registration_array_change(ref Sh39ReferenceJson document, usize array, usize skip, text append, ref DBuffer output) {
    if !document.ok || !sh39_jkind(document, array, 2) { return false; }
    usize start = read_record_field(document.data, array, 1); usize length = read_record_field(document.data, array, 2);
    if start > document.source.length || length > document.source.length - start { return false; }
    d_put_slice(output, d_buffer_text(document.source), 0, start); d_put(output, "["); usize index = 0; usize emitted = 0;
    while index < sh39_jcount(document, array) {
        if index != skip { if emitted != 0 { d_put(output, ","); } sh39_jemit(document, sh39_jat(document, array, index), output, false, false, 0); emitted = emitted + 1; }
        index = index + 1;
    }
    if append != "" { if emitted != 0 { d_put(output, ","); } sh39_json_text(output, append); }
    d_put(output, "]"); d_put_slice(output, d_buffer_text(document.source), start + length, document.source.length - start - length); return document.ok && output.ok;
}

unsafe bool sh39_registration_negative_membership(ref Sh39ReferenceGate gate, text clone, bool sdk) {
    text relative = "compiler/selfhost/openc.project.json"; text id = "missing-generated-source-membership";
    if sdk { relative = "standard_library/openc.project.json"; id = "missing-sdk-source-rejected"; }
    text filename = sh39_reference_path(clone, relative); DBuffer original = sh39_gate_read(filename, 262144);
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(original)); usize modules = sh39_jfield(project, 0, "modules");
    usize sources = sh39_jfield(project, modules, "openc.selfhost.main"); usize skip = project.nodes.length; text append = "";
    if sdk { sources = sh39_jat(project, modules, 0) + 1; append = "system.sh39-missing/source/missing.p"; }
    else {
        usize index = 0; while index < sh39_jcount(project, sources) {
            if sh39_jstr(project, sh39_jat(project, sources, index)) == "source/sh28_content_data_00.p" { skip = index; } index = index + 1;
        }
    }
    DBuffer changed = d_buffer_create(262144);
    bool prepared = original.ok && project.ok && (sdk || skip < sh39_jcount(project, sources)) && sh39_registration_array_change(project, sources, skip, append, changed) && sh39_gate_write_bytes(filename, changed);
    sh39_jdestroy(project); bool rejected = false;
    if sdk { rejected = prepared && sh39_generator_metadata(gate, clone, sh39_reference_path(gate.output, "unavailable-metadata.json"), false, 1, text.concat(id, ":negative")); }
    else { rejected = prepared && sh39_generator_readonly_command(gate, text.concat(id, ":negative"), "register", clone, " --check", 1); }
    DBuffer retained = sh39_gate_read(filename, 262144); bool unchanged = sh39_gate_bytes_equal(changed, retained);
    bool restored = sh39_gate_write_bytes(filename, original); DBuffer restored_bytes = sh39_gate_read(filename, 262144); restored = restored && sh39_gate_bytes_equal(original, restored_bytes);
    bool passed = sh39_gate_case(gate, id, rejected && unchanged && restored);
    d_buffer_destroy(original); d_buffer_destroy(changed); d_buffer_destroy(retained); d_buffer_destroy(restored_bytes); return passed;
}

unsafe bool sh39_reference_registration_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh39-source-registration", false);
    text clone = sh39_reference_path(output, "isolated-inputs"); DBuffer frozen = d_buffer_create(8388608);
    bool copied = sh39_generator_clone(gate, clone, frozen); sh39_gate_assert(gate, "complete-isolated-input-copy-required", copied);
    sh39_gate_case(gate, "all-compiler-source-units-registered", sh39_registration_compiler_membership(root));
    bool registration = sh39_generator_readonly_command(gate, "source-registration-positive", "register", root, " --check", 0); sh39_gate_case(gate, "source-inventory-completeness-and-release-plan", registration);
    bool resources = sh39_generator_readonly_command(gate, "resource-membership-positive", "resources", root, " --check", 0); sh39_gate_case(gate, "sdk-reference-and-generated-resource-membership", resources);
    bool reference = sh39_generator_readonly_command(gate, "reference-membership-positive", "reference", root, " --phase=all --check", 0); sh39_gate_case(gate, "all-reference-authorities-fresh", reference);
    text filename = sh39_reference_path(output, "public-metadata.json"); bool generated = sh39_generator_metadata(gate, root, filename, false, 0, "sdk-metadata-positive");
    sh39_gate_case(gate, "real-frontend-full-sdk-metadata", generated);
    DBuffer metadata_raw = sh39_gate_read(filename, 4194304); DBuffer api_raw = sh39_gate_read(sh39_reference_path(root, "docs/reference/sh29_api.json"), 4194304);
    Sh39ReferenceJson metadata = sh39_jcreate(d_buffer_text(metadata_raw)); Sh39ReferenceJson api = sh39_jcreate(d_buffer_text(api_raw));
    bool covered = generated && metadata_raw.ok && api_raw.ok && sh39_registration_api_coverage(metadata, api); sh39_gate_case(gate, "every-declaration-field-and-raw-foundation-covered-once", covered);
    sh39_gate_case(gate, "missing-and-duplicate-api-catalog-rejected", covered && sh39_registration_api_mutations(metadata, api));
    sh39_jdestroy(metadata); sh39_jdestroy(api); d_buffer_destroy(metadata_raw); d_buffer_destroy(api_raw);
    bool contracts = sh39_generator_readonly_command(gate, "authored-sh39-contracts-positive", "reference", root, " --phase=contracts39 --check", 0); sh39_gate_case(gate, "new-sdk-contract-review-bindings-fresh", contracts);
    sh39_registration_negative_membership(gate, clone, false); sh39_registration_negative_membership(gate, clone, true);
    DBuffer current = d_buffer_create(8388608); bool unchanged = sh39_discovery_inventory(root, current) && sh39_gate_bytes_equal(frozen, current);
    sh39_gate_assert(gate, "complete-original-inputs-unchanged", unchanged); d_buffer_destroy(frozen); d_buffer_destroy(current);
    bool passed = sh39_gate_finish(gate, 10, report); sh39_gate_destroy(gate); return passed;
}
