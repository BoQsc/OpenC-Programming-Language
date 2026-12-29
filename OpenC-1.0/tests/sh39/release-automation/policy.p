import system.io;
import system.process;
import system.text;

unsafe Sh39ReleaseContext sh39_release_test_context(text document) {
    return Sh39ReleaseContext{version = sh39_library_field(document, "version"), source_commit = sh39_library_field(document, "source_commit"),
        release_commit = sh39_library_field(document, "release_commit"), master_commit = sh39_library_field(document, "master_commit"), compiler_hash = sh39_library_field(document, "compiler_hash"),
        corpus_hash = sh39_library_field(document, "corpus_hash"), function_scale_hash = sh39_library_field(document, "function_scale_hash"), file_scale_hash = sh39_library_field(document, "file_scale_hash"),
        changes = sh39_library_field(document, "changes"), prior_schema = sh39_library_raw(document, "prior_schema"), schema = sh39_library_raw(document, "schema")};
}

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    text image = process.argument(0); text root = process.argument(1); text output = process.argument(2);
    text filename = sh39_library_join(root, "tests/sh39/release-automation/policy-inventory.json");
    DBuffer manifest = sh39_library_read(filename, 4194304); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    DBuffer image_hash = d_buffer_create(65); ptr byte image_owner = reinterpret(ptr byte, &image_hash); scope d_buffer_destroy_owner(image_owner);
    DBuffer before = d_buffer_create(65536); ptr byte before_owner = reinterpret(ptr byte, &before); scope d_buffer_destroy_owner(before_owner);
    bool admitted = manifest.ok && sh39_library_hash(filename, "1e2e2b4ea691c7b909f445c3b955f1bf09d6d6b9c406d7444d7ba41347d8441d") && cli_workflow_sha256(image, image_hash) && image_hash.length == 64 && sh39_library_mkdir(output);
    text[3] sources = {"sh39_release_json.p", "sh39_release_evidence.p", "sh39_release_policy.p"}; usize input_index = 0;
    while input_index < 3 { admitted = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, before) && admitted; input_index = input_index + 1; }
    text spec = d_buffer_text(manifest); admitted = sh39_library_field(spec, "schema") == "openc.sh39.release_policy_tests.v1" && sh39_json_integer(spec, "case_count") == 44 && admitted;
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_policy_component.v1\",\"scope\":\"policy-not-network-publication-or-full-release-integration\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"bound_image_sha256\":");
    sh39_library_json(report, d_buffer_text(image_hash)); d_put(report, ",\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"frozen_sources\":"); sh39_library_bindings_json(report, before); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text kind = sh39_library_field(row, "kind"); DBuffer errors = d_buffer_create(4096); bool observed = false; bool recognized = true;
        if admitted {
            if kind == "intent-v2" {
                Sh39ReleaseContext context = sh39_release_test_context(sh39_library_raw(row, "context"));
                observed = sh39_release_intent_v2(sh39_library_raw(row, "intent"), sh39_library_raw(row, "qualification"), context, sh39_library_raw(row, "publish") == "true", errors);
            } else if kind == "source" {
                observed = sh39_release_source_policy(sh39_library_field(row, "base"), sh39_library_field(row, "commit"), sh39_library_field(row, "changes"), false, "", "", true, errors);
            } else if kind == "schema" { observed = sh39_release_schema_upgrade(sh39_library_raw(row, "previous"), sh39_library_raw(row, "current")); }
            else if kind == "gate-id" { observed = sh39_release_gate_id(sh39_library_field(row, "token")); }
            else if kind == "lookup" {
                text selection; status selected = sh39_release_select(sh39_library_raw(row, "lookup"), sh39_library_raw(row, "listing"), "v1.0.1", out selection);
                if selected.ok {
                    if selection == "" { observed = sh39_json_integer(row, "id") == 0; }
                    else { usize identifier; status parsed = sh39_release_uint(sh39_library_raw(selection, "id"), out identifier); if parsed.ok { observed = identifier == sh39_json_integer(row, "id"); } }
                }
            } else { recognized = false; }
        }
        text expected = sh39_library_raw(row, "expected"); bool matched = admitted && recognized && errors.ok && ((expected == "true" && observed) || (expected == "false" && !observed));
        d_put(report, "{\"name\":"); sh39_library_json(report, sh39_library_field(row, "name")); d_put(report, ",\"observed\":"); native_put_bool(report, observed); d_put(report, ",\"expected\":"); d_put(report, expected);
        d_put(report, ",\"diagnostics\":"); sh39_library_json(report, d_buffer_text(errors)); d_put(report, ",\"status\":"); sh39_put_status(report, matched); d_put_byte(report, 125);
        d_buffer_destroy(errors); count = count + 1; if matched { passed = passed + 1; } if count > 44 { state.failed = true; break; }
    }
    DBuffer after = d_buffer_create(65536); bool immutable = true; input_index = 0;
    while input_index < 3 { immutable = sh39_library_hash_input(sh39_library_join(root, text.concat("compiler/selfhost/source/", sources[input_index])), 131072, after) && immutable; input_index = input_index + 1; }
    immutable = sh39_library_same(before, after) && sh39_library_hash(filename, "1e2e2b4ea691c7b909f445c3b955f1bf09d6d6b9c406d7444d7ba41347d8441d") && sh39_library_hash(image, d_buffer_text(image_hash)) && immutable; d_buffer_destroy(after);
    bool complete = admitted && !state.failed && count == 44 && passed == 44 && immutable && report.ok;
    d_put(report, "],\"required\":44,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && written { return 0; } return 1;
}
