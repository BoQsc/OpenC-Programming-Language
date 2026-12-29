import system.io;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 3 { return 64; }
    text image = process.argument(0); text root = process.argument(1); text output = process.argument(2);
    text filename = sh39_library_join(root, "tests/sh39/release-automation/evidence-inventory.json");
    DBuffer manifest = sh39_library_read(filename, 4194304); ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    DBuffer compiler_hash = d_buffer_create(65); ptr byte hash_owner = reinterpret(ptr byte, &compiler_hash); scope d_buffer_destroy_owner(hash_owner);
    bool admitted = manifest.ok && sh39_library_hash(filename, "1477aa9f7e418be32200d5bbbb60dcb64613661d384c868253305c90246ae47b") && cli_workflow_sha256(image, compiler_hash) &&
        compiler_hash.length == 64 && sh39_library_mkdir(output);
    text spec = d_buffer_text(manifest);
    admitted = sh39_library_field(spec, "schema") == "openc.sh39.release_evidence_tests.v1" && sh39_json_integer(spec, "case_count") == 47 && admitted;
    DBuffer bindings = d_buffer_create(65536); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    text authorities = sh39_library_raw(spec, "authorities"); JsonState authority_state = JsonState{cursor = 0, failed = false}; usize authority_count = 0;
    while !authority_state.failed {
        text authority = sh39_library_next(authorities, authority_state); if authority == "" { break; }
        text path = sh39_library_join(root, sh39_library_field(authority, "path"));
        admitted = sh39_library_hash(path, sh39_library_field(authority, "sha256")) && sh39_library_hash_input(path, 131072, bindings) && admitted;
        authority_count = authority_count + 1;
    }
    admitted = !authority_state.failed && authority_count == 4 && admitted;
    admitted = sh39_library_hash_input(sh39_library_join(root, "compiler/selfhost/source/sh39_release_json.p"), 131072, bindings) &&
        sh39_library_hash_input(sh39_library_join(root, "compiler/selfhost/source/sh39_release_evidence.p"), 131072, bindings) && admitted;
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_evidence_component.v1\",\"scope\":\"evidence-policy-not-full-release-tests-or-authorized-publication\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"compiler_sha256\":");
    sh39_library_json(report, d_buffer_text(compiler_hash)); d_put(report, ",\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"frozen_sources\":"); sh39_library_bindings_json(report, bindings); d_put(report, ",\"cases\":[");
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        text kind = sh39_library_field(row, "kind"); DBuffer errors = d_buffer_create(4096); bool observed = false; bool recognized = true;
        if admitted {
            if kind == "production" || kind == "scaling" {
                usize samples = 20; if kind == "scaling" { samples = 5; }
                observed = sh39_release_comparators(sh39_library_raw(row, "report"), sh39_library_field(row, "compiler_sha256"), sh39_library_field(row, "corpus_sha256"), sh39_library_raw(row, "names"), samples, errors);
            } else if kind == "modules" { observed = sh39_release_modules(sh39_library_raw(row, "report"), sh39_library_field(row, "compiler_sha256"), errors); }
            else if kind == "ratio" { observed = sh39_release_ratio(sh39_library_field(row, "token")); }
            else { recognized = false; }
        }
        text expected = sh39_library_raw(row, "expected"); bool matched = admitted && recognized && errors.ok && ((expected == "true" && observed) || (expected == "false" && !observed));
        d_put(report, "{\"name\":"); sh39_library_json(report, sh39_library_field(row, "name")); d_put(report, ",\"observed\":"); native_put_bool(report, observed);
        d_put(report, ",\"expected\":"); d_put(report, expected); d_put(report, ",\"diagnostics\":"); sh39_library_json(report, d_buffer_text(errors)); d_put(report, ",\"status\":"); sh39_put_status(report, matched); d_put_byte(report, 125);
        d_buffer_destroy(errors); count = count + 1; if matched { passed = passed + 1; } if count > 47 { state.failed = true; break; }
    }
    DBuffer after = d_buffer_create(65536); JsonState after_state = JsonState{cursor = 0, failed = false}; bool immutable = true;
    while !after_state.failed {
        text authority = sh39_library_next(authorities, after_state); if authority == "" { break; }
        immutable = sh39_library_hash_input(sh39_library_join(root, sh39_library_field(authority, "path")), 131072, after) && immutable;
    }
    immutable = sh39_library_hash_input(sh39_library_join(root, "compiler/selfhost/source/sh39_release_json.p"), 131072, after) &&
        sh39_library_hash_input(sh39_library_join(root, "compiler/selfhost/source/sh39_release_evidence.p"), 131072, after) &&
        sh39_library_same(bindings, after) && sh39_library_hash(filename, "1477aa9f7e418be32200d5bbbb60dcb64613661d384c868253305c90246ae47b") && sh39_library_hash(image, d_buffer_text(compiler_hash)) && !after_state.failed && immutable;
    d_buffer_destroy(after); bool complete = admitted && !state.failed && count == 47 && passed == 47 && immutable && report.ok;
    d_put(report, "],\"required\":47,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && written { return 0; } return 1;
}
