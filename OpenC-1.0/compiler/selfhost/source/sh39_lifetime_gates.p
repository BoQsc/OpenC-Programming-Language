import system.memory;
import system.process;
import system.text;

unsafe bool sh39_lifetime_checkpoint(text output, usize start, usize count, usize completed, ref DBuffer report) {
    usize saved = report.length; d_put(report, "],\"cases_recorded\":"); d_put_usize(report, count);
    d_put(report, ",\"observations_completed\":"); d_put_usize(report, completed); d_put(report, ",\"partial\":true,\"status\":\"RUNNING\"}\n");
    DBuffer filename = d_buffer_create(text.byte_length(output) + 64); d_put(filename, output); d_put(filename, "/progress-"); d_put_usize(filename, count); d_put(filename, ".json");
    DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = report.ok};
    bool okay = filename.ok && sh39_library_write(d_buffer_text(filename), contents); report.length = saved; d_buffer_destroy(filename); return okay;
}

unsafe bool sh39_lifetime_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    usize start = report.length; usize required = sh39_lifetime_count(gate_name); usize observations = required * sh39_lifetime_modes(gate_name); bool known = required != 0;
    text golden_path = ""; if known { golden_path = sh39_library_join(sh39_library_join(root, "tests/sh39/lifetime-gates"), sh39_library_join(gate_name, "author.golden.json")); }
    DBuffer golden = sh39_library_read(golden_path, 2097152); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    text spec = d_buffer_text(golden); bool schema = known && golden.ok && sh39_lifetime_inventory(spec, gate_name);
    bool golden_bound = schema && sh39_semantic_bound(golden_path, sh39_lifetime_digest(gate_name), 2097152);
    DBuffer image = sh39_library_read(compiler, 33554432); usize compiler_bytes = image.length; DBuffer compiler_hash = d_buffer_create(65);
    if image.ok { winmd_sha256_hex(image.data, image.length, compiler_hash); }
    bool identity = image.ok && compiler_bytes >= 256 && compiler_hash.ok && compiler_hash.length == 64; d_buffer_destroy(image);
    DBuffer relay_hash = d_buffer_create(65); bool relay_identity = true;
    if gate_name == "worker-resources" { relay_identity = sh39_semantic_hash(process.executable_path(), 33554432, relay_hash); }
    bool fresh = known && sh39_library_mkdir(output);
    DBuffer before = d_buffer_create(262144); bool sources = golden_bound && sh39_lifetime_sources(root, spec, gate_name, before);
    bool admitted = known && schema && golden_bound && identity && relay_identity && fresh && sources;
    d_put(report, "{\"schema\":\"openc.sh39.lifetime_gate.v1\",\"gate\":"); sh39_library_json(report, gate_name);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"selection\":\"\",\"reused_legacy_report\":false,\"overall_sh39_qualified\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes);
    d_put(report, ",\"verifier_input_limit_bytes\":33554432,\"target_bytes\":12582912,\"revision_warning_bytes\":20971520,\"within_target\":"); native_put_bool(report, identity && compiler_bytes <= 12582912);
    d_put(report, ",\"revision_required\":"); native_put_bool(report, compiler_bytes >= 20971520);
    d_put(report, ",\"golden_sha256\":"); sh39_library_json(report, sh39_lifetime_digest(gate_name));
    d_put(report, ",\"expected_cases\":"); d_put_usize(report, required); d_put(report, ",\"expected_observations\":"); d_put_usize(report, observations);
    if gate_name == "worker-resources" {
        d_put(report, ",\"expected_requests\":1425,\"expected_completed_cells\":1422,\"worker_transport_available\":true,\"combined_relay_worker_private_limit_bytes\":134217728,\"suite_timeout_ms\":120000,\"relay_image_sha256\":");
        sh39_library_json(report, d_buffer_text(relay_hash));
    }
    d_put(report, ",\"admission\":{\"known_gate\":"); native_put_bool(report, known); d_put(report, ",\"golden_schema\":"); native_put_bool(report, schema);
    d_put(report, ",\"golden_bound\":"); native_put_bool(report, golden_bound); d_put(report, ",\"compiler_identity\":"); native_put_bool(report, identity);
    d_put(report, ",\"fresh_output\":"); native_put_bool(report, fresh); d_put(report, ",\"sources_bound\":"); native_put_bool(report, sources); d_put(report, "},\"cases\":[");
    usize count = 0; usize passed = 0; usize completed = 0; usize worker_cells = 0; bool checkpoints = true;
    usize suite_started = process.monotonic_milliseconds();
    if fresh { checkpoints = sh39_lifetime_checkpoint(output, start, 0, 0, report); }
    text rows = "[]"; if schema { rows = sh39_library_raw(spec, "rows"); } JsonState state = JsonState{cursor = 0, failed = false};
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put(report, ","); }
        bool okay = false;
        if gate_name == "worker-resources" { okay = sh39_lifetime_worker_run(compiler, output, row, admitted, suite_started, completed, worker_cells, report); }
        else { okay = sh39_lifetime_case(compiler, root, output, gate_name, row, admitted, completed, report); }
        if okay { passed = passed + 1; } count = count + 1;
        if fresh { bool checkpoint = sh39_lifetime_checkpoint(output, start, count, completed, report); checkpoints = checkpoint && checkpoints; }
        if count > required { state.failed = true; break; }
    }
    usize execution_elapsed_ms = process.monotonic_milliseconds() - suite_started;
    DBuffer after = d_buffer_create(262144); bool immutable = sources && sh39_lifetime_sources(root, spec, gate_name, after) && sh39_library_same(before, after) &&
        sh39_semantic_bound(compiler, d_buffer_text(compiler_hash), 33554432) && sh39_semantic_bound(golden_path, sh39_lifetime_digest(gate_name), 2097152);
    if gate_name == "worker-resources" { immutable = relay_identity && sh39_semantic_bound(process.executable_path(), d_buffer_text(relay_hash), 33554432) && immutable; }
    DBuffer digest = d_buffer_create(65); if before.ok { winmd_sha256_hex(before.data, before.length, digest); }
    usize suite_elapsed_ms = process.monotonic_milliseconds() - suite_started;
    bool deadline = gate_name != "worker-resources" || suite_elapsed_ms <= 120000;
    bool partial = count != required || completed != observations || (gate_name == "worker-resources" && worker_cells != 1422);
    bool success = admitted && !state.failed && checkpoints && count == required && passed == required && !partial && immutable && deadline;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, count); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed);
    d_put(report, ",\"observations\":"); d_put_usize(report, count * sh39_lifetime_modes(gate_name)); d_put(report, ",\"observations_completed\":"); d_put_usize(report, completed);
    if gate_name == "worker-resources" {
        d_put(report, ",\"completed_cells\":"); d_put_usize(report, worker_cells);
        d_put(report, ",\"execution_elapsed_ms\":"); d_put_usize(report, execution_elapsed_ms);
        d_put(report, ",\"final_audit_elapsed_ms\":"); d_put_usize(report, suite_elapsed_ms - execution_elapsed_ms);
        d_put(report, ",\"suite_elapsed_ms\":"); d_put_usize(report, suite_elapsed_ms);
        d_put(report, ",\"suite_deadline_met\":"); native_put_bool(report, deadline);
    }
    d_put(report, ",\"partial\":"); native_put_bool(report, partial); d_put(report, ",\"source_bindings_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = false; if fresh && report.ok {
        DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = true};
        written = sh39_library_write(sh39_library_join(output, "report.json"), contents);
    }
    d_buffer_destroy(digest); d_buffer_destroy(after); d_buffer_destroy(before); d_buffer_destroy(relay_hash); d_buffer_destroy(compiler_hash); return success && written && report.ok;
}
