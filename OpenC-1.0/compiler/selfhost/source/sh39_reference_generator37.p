import system.memory;
import system.text;

unsafe bool sh39_generator37_copy(ref Sh39ReferenceGate gate, text destination, text relative) {
    bool ok = sh39_gate_bind(gate, relative); DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, relative), 4194304);
    ok = ok && raw.ok && sh39_gate_write_bytes(sh39_reference_path(destination, relative), raw); d_buffer_destroy(raw); return ok;
}

unsafe bool sh39_generator37_fixture(ref Sh39ReferenceGate gate, text destination, ref DBuffer project) {
    bool ok = sh39_links_attributes(destination) == 4294967295 && sh39_gate_bind(gate, "standard_library/openc.project.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, "standard_library/openc.project.json"), 131072);
    Sh39ReferenceJson sdk = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw); usize modules = sh39_jfield(sdk, 0, "modules");
    text[6] baseline = {"system.file", "system.io", "system.memory", "system.path", "system.process", "system.text"};
    d_put(project, "{\"modules\":{"); usize index = 0;
    while ok && index < 6 {
        text module = baseline[index]; usize sources = sh39_jfield(sdk, modules, module); usize source_index = 0;
        ok = sdk.ok && sh39_jkind(sdk, sources, 2) && sh39_jcount(sdk, sources) > 0;
        if index != 0 { d_put(project, ","); } sh39_json_text(project, module); d_put(project, ":"); sh39_jemit(sdk, sources, project, false, false, 0);
        while ok && source_index < sh39_jcount(sdk, sources) {
            text relative = text.concat("standard_library/", sh39_jstr(sdk, sh39_jat(sdk, sources, source_index)));
            ok = sh39_generator37_copy(gate, destination, relative); source_index = source_index + 1;
        }
        ok = ok && sh39_generator37_copy(gate, destination, text.concat(text.concat("standard_library/", module), "/README.md")); index = index + 1;
    }
    d_put(project, "}}\n"); ok = ok && sdk.ok && project.ok && sh39_gate_write(sh39_reference_path(destination, "standard_library/openc.project.json"), d_buffer_text(project)) &&
        sh39_generator37_copy(gate, destination, "docs/sh37/library_contracts.json") && sh39_generator37_copy(gate, destination, "docs/sh39/library_contracts.json") && sh39_generator37_copy(gate, destination, "VERSION");
    sh39_jdestroy(sdk); return ok;
}

unsafe bool sh39_generator37_coverage(text root, ref DBuffer coverage) {
    Sh39ReferenceOutputs outputs = sh39_ref_outputs(); bool ok = sh39_reference_contracts37(root, outputs);
    usize entry = sh39_ref_lookup(outputs, "docs/reference/HOSTED_CONTRACT_COVERAGE.json");
    if ok && entry < outputs.records.length { d_put(coverage, sh39_ref_value(outputs, entry)); } else { ok = false; }
    sh39_ref_outputs_destroy(outputs); return ok && coverage.ok;
}

unsafe bool sh39_generator37_inventory(ref Sh39ReferenceGate gate, text fixture, ref DBuffer before) {
    bool generated = sh39_generator37_coverage(fixture, before); Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(before));
    usize counts = sh39_jfield(document, 0, "counts"); usize entries = sh39_jfield(document, 0, "entries");
    bool ok = generated && document.ok && sh39_jnumber(document, counts, "functions") == 77 && sh39_jnumber(document, counts, "resources") == 3 &&
        sh39_jnumber(document, counts, "structs") == 1 && sh39_jnumber(document, counts, "fields") == 11 && sh39_jcount(document, entries) == 92;
    usize index = 0; bool copied = false; bool temporary = false; Sh39ReferenceGateNames ids = sh39_gate_names_create();
    while ok && index < sh39_jcount(document, entries) {
        usize row = sh39_jat(document, entries, index); text id = sh39_jget(document, row, "api_id");
        ok = sh39_gate_name_find(ids, id) == ids.records.length && sh39_gate_name_add(ids, id) &&
            sh39_jraw(document, sh39_jfield(document, row, "execution_verified")) == "false" && native_find(id, "runtime_") >= text.byte_length(id);
        if id == "system.file.copy" { copied = true; } if id == "system.file.temporary" { temporary = true; } index = index + 1;
    }
    sh39_gate_names_destroy(ids); sh39_jdestroy(document); return sh39_gate_case(gate, "inventory-and-honest-claims", ok && copied && temporary);
}

unsafe bool sh39_generator37_bad_signature(text source, ref DBuffer changed) {
    Sh39ReferenceJson spec = sh39_jcreate(source); bool ok = spec.ok; d_put(changed, "{"); usize module_index = 0; usize changes = 0;
    while ok && module_index < sh39_jcount(spec, 0) {
        usize key = sh39_jat(spec, 0, module_index); text module = sh39_jstr(spec, key);
        if module_index != 0 { d_put(changed, ","); } sh39_json_text(changed, module); d_put(changed, ":");
        if module != "system.memory" { sh39_jemit(spec, key + 1, changed, false, false, 0); }
        else {
            d_put(changed, "["); usize index = 0;
            while index < sh39_jcount(spec, key + 1) {
                if index != 0 { d_put(changed, ","); } usize entry = sh39_jat(spec, key + 1, index);
                if index != 0 { sh39_jemit(spec, entry, changed, false, false, 0); }
                else {
                    d_put(changed, "{"); usize field_index = 0;
                    while field_index < sh39_jcount(spec, entry) {
                        usize field = sh39_jat(spec, entry, field_index); text name = sh39_jstr(spec, field);
                        if field_index != 0 { d_put(changed, ","); } sh39_json_text(changed, name); d_put(changed, ":");
                        if name == "signature" { sh39_json_text(changed, "export unsafe status changed_signature(u32 index);"); changes = changes + 1; }
                        else { sh39_jemit(spec, field + 1, changed, false, false, 0); } field_index = field_index + 1;
                    }
                    d_put(changed, "}");
                }
                index = index + 1;
            }
            d_put(changed, "]");
        }
        module_index = module_index + 1;
    }
    d_put(changed, "}"); sh39_jdestroy(spec); return ok && changed.ok && changes == 1;
}

unsafe bool sh39_generator37_projects(ref Sh39ReferenceGate gate, text fixture, ref DBuffer baseline, ref DBuffer before) {
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(baseline)); usize modules = sh39_jfield(project, 0, "modules");
    DBuffer changed = d_buffer_create(131072); d_put(changed, "{\"modules\":{"); usize index = 0;
    while index < sh39_jcount(project, modules) {
        usize key = sh39_jat(project, modules, index);
        if index != 0 { d_put(changed, ","); } sh39_json_text(changed, sh39_jstr(project, key)); d_put(changed, ":"); sh39_jemit(project, key + 1, changed, false, false, 0); index = index + 1;
    }
    d_put(changed, ",\"system.future\":[\"system.future/source/future.p\"]}}\n");
    text filename = sh39_reference_path(fixture, "standard_library/openc.project.json");
    bool wrote = project.ok && changed.ok && sh39_gate_write_bytes(filename, changed); DBuffer after = d_buffer_create(4194304);
    bool retained = wrote && sh39_generator37_coverage(fixture, after) && sh39_gate_bytes_equal(before, after);
    changed.length = 0; d_put(changed, "{\"modules\":{"); index = 0; usize emitted = 0;
    while index < sh39_jcount(project, modules) {
        usize key = sh39_jat(project, modules, index); text name = sh39_jstr(project, key);
        if name != "system.io" {
            if emitted != 0 { d_put(changed, ","); } sh39_json_text(changed, name); d_put(changed, ":"); sh39_jemit(project, key + 1, changed, false, false, 0); emitted = emitted + 1;
        }
        index = index + 1;
    }
    d_put(changed, "}}\n"); DBuffer missing = d_buffer_create(4194304);
    bool rejected = changed.ok && sh39_gate_write_bytes(filename, changed) && !sh39_generator37_coverage(fixture, missing);
    bool restored = sh39_gate_write_bytes(filename, baseline);
    sh39_jdestroy(project); d_buffer_destroy(changed); d_buffer_destroy(after); d_buffer_destroy(missing);
    return sh39_gate_case(gate, "retained-inventory-separate-from-extensions-and-baseline-required", retained && rejected && restored);
}

unsafe bool sh39_generator37_raw(ref Sh39ReferenceGate gate, bool large) {
    DBuffer bytes = d_buffer_create(65536); usize index = 0;
    while index < 4096 { if large { d_put(bytes, "bounded evidence"); } else { d_put(bytes, "世界🙂"); } index = index + 1; }
    text id = "exact-raw-externalization-tamper-and-hash-verification"; text name = "unicode-fixture";
    if large { id = "large-raw-not-duplicated-before-spooling"; name = "large-fixture"; }
    sh39_gate_row_begin(gate, text.concat(id, ":artifact"), bytes.ok); d_put(gate.rows, ",\"raw_fixture\":");
    bool saved = sh39_gate_stream_record(gate, name, bytes); d_put(gate.rows, "}");
    text relative = text.concat(text.concat("raw/0-", name), ".bin"); text filename = sh39_reference_path(gate.output, relative);
    DBuffer observed = sh39_gate_read(filename, 65536); bool intact = sh39_gate_bytes_equal(bytes, observed) && sh39_gate_artifacts_intact(gate);
    bool tampered = sh39_gate_write(filename, "tampered") && !sh39_gate_artifacts_intact(gate);
    bool restored = sh39_gate_write_bytes(filename, bytes) && sh39_gate_artifacts_intact(gate);
    bool no_duplicate = native_find(d_buffer_text(gate.rows), "base64") >= gate.rows.length && native_find(d_buffer_text(gate.rows), "bounded evidence") >= gate.rows.length;
    d_buffer_destroy(bytes); d_buffer_destroy(observed); return sh39_gate_case(gate, id, saved && intact && tampered && restored && no_duplicate);
}

unsafe bool sh39_generator37_public_cases(ref Sh39ReferenceGate gate) {
    Sh39ReferenceOutputs cases = sh39_ref_outputs(); bool ok = sh39_reference_cases37(gate.root, cases) && cases.records.length == 18;
    usize index = 0; usize selected = 0; bool copied = false; bool temporary = false;
    while ok && index < cases.records.length {
        text relative = text.from_utf8(cases.paths.data + read_record_field(cases.data, index, 0), read_record_field(cases.data, index, 1));
        ok = sh39_gate_bind(gate, relative); DBuffer existing = sh39_gate_read(sh39_reference_path(gate.root, relative), 65536);
        ok = ok && existing.ok && d_buffer_text(existing) == sh39_ref_value(cases, index);
        if !cli_release_has_suffix(relative, "sh37_environment_child.p") {
            Sh39ReferenceGateNames pending = sh39_gate_names_create();
            ok = ok && sh39_gate_imports(sh39_ref_value(cases, index), pending, false) && sh39_gate_name_find(pending, "system.file") < pending.records.length &&
                sh39_gate_name_find(pending, "system.io") < pending.records.length && sh39_gate_name_find(pending, "system.memory") < pending.records.length;
            sh39_gate_names_destroy(pending); selected = selected + 1;
        }
        if cli_release_has_suffix(relative, "sh37_file-copy-atomic-path.p") { copied = true; }
        if cli_release_has_suffix(relative, "sh37_file-temporary-owned-roundtrip.p") { temporary = true; }
        d_buffer_destroy(existing); index = index + 1;
    }
    sh39_ref_outputs_destroy(cases); return sh39_gate_case(gate, "public-core-cases-use-real-library-graph-and-shared-file-cases", ok && selected == 17 && copied && temporary);
}

unsafe bool sh39_generator37_catalog_case(ref Sh39ReferenceGate gate, text id, usize count, usize rows, usize variant, bool expected) {
    DBuffer source = d_buffer_create(65536); sh39_catalog37_fixture(count, rows, variant, source); DBuffer metadata = d_buffer_create(65536);
    bool accepted = source.ok && sh39_catalog37_validate(d_buffer_text(source), "", metadata);
    bool ok = accepted == expected;
    if expected {
        Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(metadata));
        ok = ok && document.ok && sh39_jnumber(document, 0, "cache_end") == 160 && sh39_jnumber(document, 0, "maximum_scalar_arity") == 8;
        sh39_jdestroy(document);
    }
    d_buffer_destroy(source); d_buffer_destroy(metadata); return sh39_gate_case(gate, id, ok);
}

unsafe bool sh39_generator37_source_bound(ref Sh39ReferenceGate gate) {
    bool ok = sh39_gate_bind(gate, "compiler/selfhost/openc.project.json");
    DBuffer raw = sh39_gate_read(sh39_reference_path(gate.root, "compiler/selfhost/openc.project.json"), 131072);
    Sh39ReferenceJson project = sh39_jcreate(d_buffer_text(raw)); d_buffer_destroy(raw); usize modules = sh39_jfield(project, 0, "modules"); usize index = 0; usize sources = 0;
    while ok && index < sh39_jcount(project, modules) {
        usize key = sh39_jat(project, modules, index); usize members = key + 1; usize source_index = 0;
        while ok && source_index < sh39_jcount(project, members) {
            text relative = sh39_jstr(project, sh39_jat(project, members, source_index)); DBuffer logical = d_buffer_create(32768);
            ok = sh39_discovery_project_member("compiler/selfhost", relative, logical) && sh39_gate_bind(gate, d_buffer_text(logical));
            DBuffer source = sh39_gate_read(sh39_reference_path(gate.root, d_buffer_text(logical)), 131072); ok = ok && source.ok;
            d_buffer_destroy(source); d_buffer_destroy(logical); source_index = source_index + 1; sources = sources + 1;
        }
        index = index + 1;
    }
    ok = ok && project.ok && sources > 0; sh39_jdestroy(project); return sh39_gate_case(gate, "all-compiler-inputs-fit-131072-byte-cache-source-bound", ok);
}

unsafe bool sh39_reference_generator37_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "sh37-generator-tests", false);
    bool authority = sh39_gate_bind(gate, "tests/test_sh37_reference.py") && sh39_gate_bind(gate, "compiler/selfhost/source/sh38_system.p");
    sh39_gate_assert(gate, "retained-test-and-catalog-authorities-bound", authority);
    text fixture = sh39_reference_path(output, "isolated-contract-inputs"); DBuffer baseline = d_buffer_create(131072);
    bool copied = sh39_generator37_fixture(gate, fixture, baseline); sh39_gate_assert(gate, "real-baseline-and-separately-reviewed-addition-inputs-copied", copied);
    DBuffer before = d_buffer_create(4194304); sh39_generator37_inventory(gate, fixture, before);
    text spec_path = sh39_reference_path(fixture, "docs/sh37/library_contracts.json"); DBuffer spec = sh39_gate_read(spec_path, 4194304); DBuffer changed = d_buffer_create(4194304);
    DBuffer ignored = d_buffer_create(4194304);
    bool changed_signature = spec.ok && sh39_generator37_bad_signature(d_buffer_text(spec), changed) && sh39_gate_write_bytes(spec_path, changed) && !sh39_generator37_coverage(fixture, ignored);
    bool restored = sh39_gate_write_bytes(spec_path, spec); sh39_gate_case(gate, "changed-authored-signature-rejected", changed_signature && restored);
    sh39_generator37_projects(gate, fixture, baseline, before);
    text memory_path = sh39_reference_path(fixture, "standard_library/system.memory/source/memory.p"); DBuffer memory_source = sh39_gate_read(memory_path, 4194304);
    changed.length = 0; d_put_raw(changed, memory_source.data, memory_source.length); d_put(changed, "\nexport i32 undocumented() { return 1; }\n"); ignored.length = 0;
    bool missing = memory_source.ok && changed.ok && sh39_gate_write_bytes(memory_path, changed) && !sh39_generator37_coverage(fixture, ignored);
    restored = sh39_gate_write_bytes(memory_path, memory_source); sh39_gate_case(gate, "missing-public-contract-rejected-without-addition-hash-confounding", missing && restored);
    changed.length = 0; d_put_raw(changed, memory_source.data, memory_source.length); d_put(changed, "\n"); ignored.length = 0;
    bool source_changed = changed.ok && sh39_gate_write_bytes(memory_path, changed) && sh39_generator37_coverage(fixture, ignored) && !sh39_gate_bytes_equal(before, ignored);
    restored = sh39_gate_write_bytes(memory_path, memory_source); sh39_gate_case(gate, "baseline-source-change-updates-coverage-identity", source_changed && restored);
    sh39_generator37_raw(gate, false); sh39_generator37_raw(gate, true); sh39_generator37_public_cases(gate);
    sh39_generator37_catalog_case(gate, "catalog-bound-source-eight-argument-boundary", 2, 2, 0, true);
    sh39_generator37_catalog_case(gate, "catalog-incomplete-entries-rejected", 2, 1, 0, false);
    sh39_generator37_catalog_case(gate, "catalog-duplicate-ids-rejected", 2, 2, 1, false);
    sh39_generator37_catalog_case(gate, "catalog-duplicate-names-rejected", 2, 2, 2, false);
    sh39_generator37_catalog_case(gate, "catalog-runtime-cache-overflow-rejected", 47, 47, 0, false);
    usize variant = 3; bool arities = true;
    while variant < 7 {
        DBuffer source = d_buffer_create(65536); DBuffer arity_metadata = d_buffer_create(65536); sh39_catalog37_fixture(1, 1, variant, source);
        arities = !sh39_catalog37_validate(d_buffer_text(source), "", arity_metadata) && arities; d_buffer_destroy(source); d_buffer_destroy(arity_metadata); variant = variant + 1;
    }
    sh39_gate_case(gate, "catalog-all-out-of-thunk-arities-rejected", arities);
    DBuffer catalog = sh39_gate_read(sh39_reference_path(root, "compiler/selfhost/source/sh38_system.p"), 131072); DBuffer metadata = d_buffer_create(65536); DBuffer digest = d_buffer_create(64);
    sh39_sha_text(d_buffer_text(catalog), digest);
    bool bound = catalog.ok && sh39_catalog37_validate(d_buffer_text(catalog), d_buffer_text(digest), metadata);
    metadata.length = 0; bool wrong_sha = !sh39_catalog37_validate(d_buffer_text(catalog), "0000000000000000000000000000000000000000000000000000000000000000", metadata);
    metadata.length = 0; bool malformed_sha = !sh39_catalog37_validate(d_buffer_text(catalog), "not-a-digest", metadata);
    sh39_gate_case(gate, "catalog-source-sha-mismatch-and-malformed-sha-rejected", bound && wrong_sha && malformed_sha);
    changed.length = 0; d_put_raw(changed, catalog.data, catalog.length); d_put(changed, "\n"); metadata.length = 0;
    sh39_gate_case(gate, "catalog-source-change-after-freeze-rejected", bound && !sh39_catalog37_validate(d_buffer_text(changed), d_buffer_text(digest), metadata));
    sh39_generator37_source_bound(gate);
    bool passed = sh39_gate_finish(gate, 17, report);
    d_buffer_destroy(baseline); d_buffer_destroy(before); d_buffer_destroy(spec); d_buffer_destroy(changed); d_buffer_destroy(ignored);
    d_buffer_destroy(memory_source); d_buffer_destroy(catalog); d_buffer_destroy(metadata); d_buffer_destroy(digest); sh39_gate_destroy(gate); return passed;
}
