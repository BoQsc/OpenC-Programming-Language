import system.file;
import system.io;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_contract_test_write(text root, text path, text source) {
    text filename = sh39_reference_path(root, path);
    if !cli_release_ensure_directory(path.directory(filename)) { return false; }
    status written = file.write_text(filename, source); return written.ok;
}

unsafe bool sh39_contract_test(text root) {
    Sh39ReferenceJson repeated_fields = sh39_jcreate("{\"entries\":[{\"module\":\"system.fixture\",\"kind\":\"field\",\"api_id\":\"system.fixture.A.count\",\"signature\":\"usize count;\"},{\"module\":\"system.fixture\",\"kind\":\"field\",\"api_id\":\"system.fixture.B.count\",\"signature\":\"usize count;\"}]}");
    usize first_field = sh39_topics_contract_match_scoped(repeated_fields, "system.fixture", "field", "usize count;", "system.fixture.A");
    usize second_field = sh39_topics_contract_match_scoped(repeated_fields, "system.fixture", "field", "usize count;", "system.fixture.B");
    bool fields_distinct = repeated_fields.ok && first_field < repeated_fields.nodes.length && second_field < repeated_fields.nodes.length && first_field != second_field;
    sh39_jdestroy(repeated_fields);
    if !fields_distinct { return false; }
    Sh39ReferenceOutputs missing = sh39_ref_outputs();
    bool missing_rejected = !sh39_reference_contracts39(sh39_reference_path(root, "missing-author-input"), missing) && missing.records.length == 0;
    sh39_ref_outputs_destroy(missing);
    if !missing_rejected { return false; }
    text path = "standard_library/system.fixture/source/fixture.p";
    text source = "export resource Buffer { own ptr byte data; usize length; }\nexport unsafe status take(ref Buffer buffer, usize count);\n";
    text prose = "# Reviewed metadata fixture\n\n## Stored record\n\nStored fields are not calls. The schema fixture makes no execution or ABI claim.\n\n<a id=\"system.fixture.Buffer\"></a>\n<a id=\"system.fixture.Buffer.data\"></a>\n<a id=\"system.fixture.Buffer.length\"></a>\n\n## Operation contract\n\nParameters, failure and ownership are authored fixture text, not API qualification.\n\n<a id=\"system.fixture.take\"></a>\n";
    text fixture = "i32 main() { return 0; }\n";
    bool ok = sh39_contract_test_write(root, "standard_library/openc.project.json", "{\"modules\":{\"system.fixture\":[\"system.fixture/source/fixture.p\"]}}\n") &&
        sh39_contract_test_write(root, path, source) && sh39_contract_test_write(root, "docs/fixture.md", prose) &&
        sh39_contract_test_write(root, "tests/sh39/reference/source.p", fixture);
    DBuffer source_sha = d_buffer_create(64); sh39_sha_text(source, source_sha);
    DBuffer prose_sha = d_buffer_create(64); sh39_sha_text(prose, prose_sha);
    DBuffer fixture_sha = d_buffer_create(64); sh39_sha_text(fixture, fixture_sha);
    Sh39MetadataUnit unit = sh39_unit_create(source); ok = ok && unit.ok;
    DBuffer spec = d_buffer_create(65536);
    d_put(spec, "{\"schema\":\"openc.sh39.library_contracts.v1\",\"evidence_state\":\"AUTHORED_NOT_QUALIFIED\",\"reading_order\":[\"docs/REFERENCE.md\"],\"sources\":["); sh39_json_text(spec, path); d_put(spec, "],\"entries\":[");
    usize node = 0; usize emitted = 0;
    while ok && node < unit.syntax.length {
        if sh39_unit_exported(unit, node) {
            text name = sh39_node_name(unit, node); text id = text.concat("system.fixture.", name);
            DBuffer signature = d_buffer_create(1024); sh39_unit_signature(unit, node, signature); DBuffer signature_sha = d_buffer_create(64); sh39_sha_text(d_buffer_text(signature), signature_sha);
            if emitted != 0 { d_put(spec, ","); }
            d_put(spec, "{\"api_id\":"); sh39_json_text(spec, id); d_put(spec, ",\"module\":\"system.fixture\",\"kind\":");
            usize kind = read_record_field(unit.syntax_data, node, 0); sh39_json_text(spec, sh39_kind_name(kind));
            d_put(spec, ",\"signature\":"); sh39_json_text(spec, d_buffer_text(signature)); d_put(spec, ",\"signature_sha256\":"); sh39_json_text(spec, d_buffer_text(signature_sha));
            d_put(spec, ",\"source\":"); sh39_json_text(spec, path); d_put(spec, ",\"source_sha256\":"); sh39_json_text(spec, d_buffer_text(source_sha));
            d_put(spec, ",\"readme\":\"docs/fixture.md\",\"readme_sha256\":"); sh39_json_text(spec, d_buffer_text(prose_sha));
            d_put(spec, ",\"readme_anchor\":"); sh39_json_text(spec, id); d_put(spec, ",\"documentation\":[");
            if kind == 4 { sh39_json_text(spec, "Stored record"); } else { sh39_json_text(spec, "Operation contract"); }
            d_put(spec, "],\"fixtures\":[{\"id\":\"metadata-positive\",\"path\":\"tests/sh39/reference/source.p\",\"sha256\":"); sh39_json_text(spec, d_buffer_text(fixture_sha)); d_put(spec, "}],\"execution_verified\":false");
            if kind == 4 {
                d_put(spec, ",\"fields\":["); usize child = 0; usize fields = 0;
                while child < unit.syntax.length {
                    if read_record_field(unit.syntax_data, child, 0) == 9 && sh39_node_inside(unit, node, child) {
                        if fields != 0 { d_put(spec, ","); }
                        usize start = read_record_field(unit.syntax_data, child, 1); usize length = read_record_field(unit.syntax_data, child, 2);
                        text spelling = text.from_utf8(unit.source.data + start, length); DBuffer hash = d_buffer_create(64); sh39_sha_text(spelling, hash);
                        d_put(spec, "{\"name\":"); sh39_json_text(spec, sh39_node_name(unit, child)); d_put(spec, ",\"signature\":"); sh39_json_text(spec, spelling);
                        d_put(spec, ",\"signature_sha256\":"); sh39_json_text(spec, d_buffer_text(hash)); d_put(spec, ",\"description\":\"Stored schema-fixture field; not a callable operation.\"}");
                        d_buffer_destroy(hash); fields = fields + 1;
                    }
                    child = child + 1;
                }
                d_put(spec, "]");
            }
            d_put(spec, "}"); d_buffer_destroy(signature); d_buffer_destroy(signature_sha); emitted = emitted + 1;
        }
        node = node + 1;
    }
    d_put(spec, "]}\n"); ok = ok && sh39_contract_test_write(root, "docs/sh39/library_contracts.json", d_buffer_text(spec));
    Sh39ReferenceOutputs outputs = sh39_ref_outputs(); ok = ok && sh39_reference_contracts39(root, outputs) && outputs.records.length == 2;
    usize coverage = sh39_ref_lookup(outputs, "docs/sh39/generated/API_CONTRACT_COVERAGE.json");
    Sh39ReferenceJson document = sh39_jcreate(sh39_ref_value(outputs, coverage));
    ok = ok && document.ok && sh39_jcount(document, sh39_jfield(document, 0, "entries")) == 4;
    if ok { ok = sh39_ref_publish(root, outputs, false); } sh39_jdestroy(document); sh39_ref_outputs_destroy(outputs);
    Sh39ReferenceOutputs regenerated = sh39_ref_outputs(); ok = ok && sh39_reference_contracts39(root, regenerated);
    if ok { ok = sh39_ref_publish(root, regenerated, true); } sh39_ref_outputs_destroy(regenerated);
    Sh39ReferenceJson complete = sh39_jcreate(d_buffer_text(spec)); DBuffer omitted = d_buffer_create(65536);
    d_put(omitted, "{"); usize property_index = 0;
    while property_index < sh39_jcount(complete, 0) {
        if property_index != 0 { d_put(omitted, ","); }
        usize property = sh39_jat(complete, 0, property_index); text key = sh39_jstr(complete, property);
        sh39_json_text(omitted, key); d_put(omitted, ":");
        if key == "entries" {
            d_put(omitted, "["); sh39_jemit(complete, sh39_jat(complete, property + 1, 0), omitted, false, false, 0); d_put(omitted, "]");
        } else { sh39_jemit(complete, property + 1, omitted, false, false, 0); }
        property_index = property_index + 1;
    }
    d_put(omitted, "}"); ok = ok && complete.ok && omitted.ok && sh39_contract_test_write(root, "docs/sh39/library_contracts.json", d_buffer_text(omitted));
    Sh39ReferenceOutputs uncovered = sh39_ref_outputs(); ok = ok && !sh39_reference_contracts39(root, uncovered) && uncovered.records.length == 0; sh39_ref_outputs_destroy(uncovered);
    ok = ok && sh39_contract_test_write(root, "docs/sh39/library_contracts.json", d_buffer_text(spec));
    sh39_jdestroy(complete); d_buffer_destroy(omitted);
    ok = ok && sh39_contract_test_write(root, "tests/sh39/reference/source.p", "i32 main() { return 9; }\n");
    Sh39ReferenceOutputs rejected = sh39_ref_outputs(); ok = ok && !sh39_reference_contracts39(root, rejected) && rejected.records.length == 0; sh39_ref_outputs_destroy(rejected);
    sh39_unit_destroy(unit); d_buffer_destroy(spec); d_buffer_destroy(source_sha); d_buffer_destroy(prose_sha); d_buffer_destroy(fixture_sha); return ok;
}

unsafe i32 main() {
    if process.argument_count() != 1 { return 64; }
    if !sh39_contract_test(process.argument(0)) { io.error("SH39 reviewed contract fixture failed\n"); return 1; }
    io.println("SH39 reviewed contract/field/fixture native generation and stale-fixture rejection PASS"); return 0;
}
