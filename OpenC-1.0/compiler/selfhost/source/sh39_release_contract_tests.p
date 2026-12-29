import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 sh39_release_evidence_test_run(text image, text root, text output, bool announce) {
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
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && written { return 0; } return 1;
}

unsafe Sh39ReleaseContext sh39_release_test_context(text document) {
    return Sh39ReleaseContext{version = sh39_library_field(document, "version"), source_commit = sh39_library_field(document, "source_commit"),
        release_commit = sh39_library_field(document, "release_commit"), master_commit = sh39_library_field(document, "master_commit"), compiler_hash = sh39_library_field(document, "compiler_hash"),
        corpus_hash = sh39_library_field(document, "corpus_hash"), function_scale_hash = sh39_library_field(document, "function_scale_hash"), file_scale_hash = sh39_library_field(document, "file_scale_hash"),
        changes = sh39_library_field(document, "changes"), prior_schema = sh39_library_raw(document, "prior_schema"), schema = sh39_library_raw(document, "schema")};
}

unsafe i32 sh39_release_policy_test_run(text image, text root, text output, bool announce) {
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
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && written { return 0; } return 1;
}

unsafe i32 sh39_release_io_test_run(text root, text output, bool announce) {
    text filename = sh39_library_join(root, "tests/sh39/release-automation/io-inventory.json"); DBuffer manifest = sh39_library_read(filename, 65536);
    ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    bool admitted = manifest.ok && sh39_library_hash(filename, "e1487eee8d01e595bcb946180545a970c11137cc848e504dbeb6087d917f4452") && sh39_library_mkdir(output);
    text source_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_io.p"); DBuffer source_hash = d_buffer_create(65); admitted = cli_workflow_sha256(source_path, source_hash) && admitted;
    DBuffer report = d_buffer_create(65536); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_io_component.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"scope\":\"local-streaming-file-and-digest-not-HTTP-or-publication\",\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"cases\":["); JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(manifest), "rows"); usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        usize length = sh39_json_integer(row, "bytes"); usize chunk = sh39_json_integer(row, "chunk"); text expected = sh39_library_field(row, "sha256");
        ptr byte data = memory.alloc(length + 1); bool ready = admitted && data != null && length <= 2097153 && chunk > 0;
        if ready {
            usize cursor = 0; while cursor < length { *(data + cursor) = cast_unchecked(byte, cast(u8, cursor % 256)); cursor = cursor + 1; }
            if sh39_library_field(row, "kind") == "abc" { *(data + 0) = cast(byte, 97); *(data + 1) = cast(byte, 98); *(data + 2) = cast(byte, 99); }
        }
        Sh39ReleaseHash hash = sh39_release_hash_create(); DBuffer incremental = d_buffer_create(65); bool hash_ok = ready && hash.ok && hash.provider != 0 && sh39_release_hash_update(hash, null, 0); usize offset = 0;
        while hash_ok && offset < length { usize amount = length - offset; if amount > chunk { amount = chunk; } hash_ok = sh39_release_hash_update(hash, data + offset, amount); offset = offset + amount; }
        hash_ok = hash_ok && sh39_release_hash_finish(hash, incremental) && d_buffer_text(incremental) == expected &&
            !sh39_release_hash_finish(hash, incremental) && !sh39_release_hash_update(hash, data, 0);
        sh39_release_hash_destroy_owner(reinterpret(ptr byte, &hash)); d_buffer_destroy(incremental);
        Sh39ReleaseHash software = sh39_release_hash_create_mode(false); DBuffer portable = d_buffer_create(65); bool software_ok = ready && software.ok && software.provider == 0 && sh39_release_hash_update(software, null, 0);
        offset = 0;
        while software_ok && offset < length { usize amount = length - offset; if amount > chunk { amount = chunk; } software_ok = sh39_release_hash_update(software, data + offset, amount); offset = offset + amount; }
        software_ok = software_ok && sh39_release_hash_finish(software, portable) && d_buffer_text(portable) == expected &&
            !sh39_release_hash_finish(software, portable) && !sh39_release_hash_update(software, data, 0);
        sh39_release_hash_destroy_owner(reinterpret(ptr byte, &software)); d_buffer_destroy(portable); hash_ok = hash_ok && software_ok;
        DBuffer label = d_buffer_create(64); d_put(label, "vector-"); d_put_usize(label, count); d_put(label, "-世界.bin"); text path = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        bool disk_ok = false; bool limit_ok = false; bool unchanged = false; bool copy_ok = false;
        if ready {
            status file_written = sh39_release_file_write_new(path, data, length);
            if file_written.ok {
                usize measured; text actual; status read = sh39_release_file_hash(path, length, out measured, out actual);
                if read.ok { disk_ok = measured == length && actual == expected; }
                usize rejected_size; text rejected_hash; usize bound = 0; if length != 0 { bound = length - 1; }
                status rejected = sh39_release_file_hash(path, bound, out rejected_size, out rejected_hash); limit_ok = rejected.code == 2; if length == 0 { limit_ok = rejected.ok; }
                status overwrite = sh39_release_file_write_new(path, data, length);
                if overwrite.code == 2 {
                    usize final_size; text final_hash; status final_read = sh39_release_file_hash(path, length, out final_size, out final_hash);
                    if final_read.ok { unchanged = final_size == length && final_hash == expected; }
                }
                text copy_path = text.concat(path, ".copy"); usize copy_size; text copy_hash;
                status copied = sh39_release_file_copy_new(path, copy_path, length, out copy_size, out copy_hash);
                if copied.ok {
                    bool matches = copy_size == length && copy_hash == expected; usize refused_size; text refused_hash;
                    status refused = sh39_release_file_copy_new(path, copy_path, length, out refused_size, out refused_hash); copy_ok = matches && refused.code == 2;
                }
            }
        }
        if data != null { memory.free(data); }
        bool case_complete = hash_ok && disk_ok && limit_ok && unchanged && copy_ok; d_put(report, "{\"bytes\":"); d_put_usize(report, length);
        d_put(report, ",\"incremental_sha\":"); native_put_bool(report, hash_ok); d_put(report, ",\"file_sha\":"); native_put_bool(report, disk_ok);
        d_put(report, ",\"byte_bound\":"); native_put_bool(report, limit_ok); d_put(report, ",\"existing_file_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"copy_verified_and_not_overwritten\":"); native_put_bool(report, copy_ok);
        d_put(report, ",\"status\":"); sh39_put_status(report, case_complete); d_put_byte(report, 125); count = count + 1; if case_complete { passed = passed + 1; } if count > 10 { state.failed = true; break; }
    }
    usize missing_size; text missing_hash; status missing = sh39_release_file_hash(sh39_library_join(output, "absent.bin"), 1, out missing_size, out missing_hash);
    usize directory_size; text directory_hash; status directory = sh39_release_file_hash(output, 1, out directory_size, out directory_hash);
    bool negatives = missing.code == 2 && directory.code == 2; bool immutable = sh39_library_hash(source_path, d_buffer_text(source_hash)) && sh39_library_hash(filename, "e1487eee8d01e595bcb946180545a970c11137cc848e504dbeb6087d917f4452"); d_buffer_destroy(source_hash);
    bool complete = admitted && !state.failed && count == 10 && passed == 10 && negatives && immutable && report.ok;
    d_put(report, "],\"required\":10,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"missing_and_directory_rejected\":"); native_put_bool(report, negatives);
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); if announce { io.print(d_buffer_text(report)); } if complete && written { return 0; } return 1;
}
