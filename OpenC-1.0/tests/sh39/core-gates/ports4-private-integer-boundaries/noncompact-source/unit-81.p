import system.io;
import system.memory;
import system.text;

bool sh39_semantic_name(text name) {
    usize length = text.byte_length(name); if length == 0 || length > 96 { return false; } usize cursor = 0;
    while cursor < length {
        u8 value = byte_at_or_zero(name, cursor);
        if !((value >= 65 && value <= 90) || (value >= 97 && value <= 122) || (value >= 48 && value <= 57) || value == 45 || value == 95) { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_semantic_inventory(text spec, text gate) {
    usize required = sh39_semantic_count(gate);
    if required == 0 || !sh39_json_valid(spec) || sh39_library_field(spec, "schema") != "openc.sh39.semantic_golden.v1" ||
        sh39_library_field(spec, "gate") != gate || sh39_json_integer(spec, "case_count") != required ||
        sh39_json_integer(spec, "required_observations") != required * 2 || sh39_library_raw(spec, "allow_selection") != "false" { return false; }
    text modes = sh39_library_raw(spec, "required_modes"); JsonState modes_state = JsonState{cursor = 0, failed = false};
    text native = sh39_library_decode(sh39_library_next(modes, modes_state)); text vm = sh39_library_decode(sh39_library_next(modes, modes_state)); text extra = sh39_library_next(modes, modes_state);
    if native != "native" || vm != "vm" || extra != "" || modes_state.failed { return false; }
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    DBuffer seen = d_buffer_create(32768); d_put(seen, "\n"); bool okay = true;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } text name = sh39_library_field(row, "name");
        DBuffer key = d_buffer_create(128); d_put(key, "\n"); d_put(key, name); d_put(key, "\n");
        if !sh39_semantic_name(name) || native_contains(d_buffer_text(seen), d_buffer_text(key)) { okay = false; }
        d_put(seen, name); d_put_byte(seen, 10); d_buffer_destroy(key);
        text assertion = sh39_library_field(row, "assertion");
        if assertion != "value" && assertion != "checked-fault" && assertion != "target-fault" && assertion != "rejection" && assertion != "build-rejection" { okay = false; }
        if (assertion == "rejection" || assertion == "build-rejection") && sh39_library_raw(row, "build") != "null" { okay = false; }
        count = count + 1; if count > required { okay = false; break; }
    }
    okay = okay && seen.ok && !state.failed && count == required; d_buffer_destroy(seen); return okay;
}

unsafe bool sh39_semantic_checkpoint(text output, usize start, usize cases, usize completed, ref DBuffer report) {
    usize saved = report.length; d_put(report, "],\"cases_recorded\":"); d_put_usize(report, cases); d_put(report, ",\"observations_completed\":"); d_put_usize(report, completed);
    d_put(report, ",\"partial\":true,\"status\":\"RUNNING\"}\n");
    DBuffer filename = d_buffer_create(text.byte_length(output) + 64); d_put(filename, output); d_put(filename, "/progress-"); d_put_usize(filename, cases); d_put(filename, ".json");
    DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = report.ok};
    bool okay = filename.ok && sh39_library_write(d_buffer_text(filename), contents); report.length = saved; d_buffer_destroy(filename); return okay;
}

unsafe bool sh39_semantic_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    usize start = report.length; usize required = sh39_semantic_count(gate_name); bool known = required != 0;
    text golden_path = sh39_library_join(sh39_library_join(root, "tests/sh39/semantic-gates"), sh39_library_join(gate_name, "author.golden.json"));
    DBuffer golden = sh39_library_read(golden_path, 2097152); ptr byte golden_owner = reinterpret(ptr byte, &golden); scope d_buffer_destroy_owner(golden_owner);
    text spec = d_buffer_text(golden); bool schema = known && golden.ok && sh39_semantic_inventory(spec, gate_name);
    bool golden_bound = schema && sh39_semantic_bound(golden_path, sh39_semantic_digest(gate_name), 2097152);
    DBuffer image = sh39_library_read(compiler, 33554432); usize compiler_bytes = image.length; DBuffer compiler_hash = d_buffer_create(65);
    if image.ok { winmd_sha256_hex(image.data, image.length, compiler_hash); }
    bool identity = image.ok && compiler_bytes >= 256 && compiler_hash.ok && compiler_hash.length == 64; d_buffer_destroy(image);
    bool fresh = known && sh39_library_mkdir(output);
    DBuffer before = d_buffer_create(262144); bool sources = golden_bound && sh39_semantic_sources(root, spec, before);
    bool admitted = known && schema && golden_bound && identity && fresh && sources;
    d_put(report, "{\"schema\":\"openc.sh39.semantic_gate.v1\",\"gate\":"); sh39_library_json(report, gate_name);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"execution\":\"native-and-typed-IR-VM\",\"selection\":\"\",\"reused_legacy_report\":false,\"overall_sh39_qualified\":false,\"compiler_sha256\":"); sh39_library_json(report, d_buffer_text(compiler_hash));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, compiler_bytes); d_put(report, ",\"verifier_input_limit_bytes\":33554432,\"target_bytes\":12582912,\"revision_warning_bytes\":20971520,\"within_target\":"); native_put_bool(report, identity && compiler_bytes <= 12582912);
    d_put(report, ",\"revision_required\":"); native_put_bool(report, compiler_bytes >= 20971520);
    d_put(report, ",\"golden\":"); sh39_library_json(report, golden_path); d_put(report, ",\"golden_sha256\":"); sh39_library_json(report, sh39_semantic_digest(gate_name));
    d_put(report, ",\"authority\":"); sh39_library_json(report, sh39_library_field(spec, "authority")); d_put(report, ",\"authority_sha256\":"); sh39_library_json(report, sh39_library_field(spec, "authority_sha256"));
    d_put(report, ",\"expected_cases\":"); d_put_usize(report, required); d_put(report, ",\"expected_observations\":"); d_put_usize(report, required * 2);
    d_put(report, ",\"admission\":{\"known_gate\":"); native_put_bool(report, known); d_put(report, ",\"golden_schema\":"); native_put_bool(report, schema);
    d_put(report, ",\"golden_bound\":"); native_put_bool(report, golden_bound); d_put(report, ",\"compiler_identity\":"); native_put_bool(report, identity); d_put(report, ",\"fresh_output\":"); native_put_bool(report, fresh); d_put(report, ",\"sources_bound\":"); native_put_bool(report, sources); d_put(report, "},\"cases\":[");
    usize count = 0; usize passed = 0; usize completed = 0; bool checkpoints = true;
    if fresh { checkpoints = sh39_semantic_checkpoint(output, start, 0, 0, report); }
    text rows = "[]"; if schema { rows = sh39_library_raw(spec, "rows"); } JsonState state = JsonState{cursor = 0, failed = false};
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if count != 0 { d_put(report, ","); }
        bool okay = sh39_semantic_case(compiler, root, output, gate_name, row, admitted, completed, report); if okay { passed = passed + 1; } count = count + 1;
        if fresh { bool checkpoint = sh39_semantic_checkpoint(output, start, count, completed, report); checkpoints = checkpoint && checkpoints; }
        if count > required { state.failed = true; break; }
    }
    DBuffer after = d_buffer_create(262144); bool immutable = sources && sh39_semantic_sources(root, spec, after) && sh39_library_same(before, after) &&
        sh39_semantic_bound(compiler, d_buffer_text(compiler_hash), 33554432) && sh39_semantic_bound(golden_path, sh39_semantic_digest(gate_name), 2097152);
    DBuffer bindings_hash = d_buffer_create(65); if before.ok { winmd_sha256_hex(before.data, before.length, bindings_hash); }
    bool partial = count != required || completed != required * 2;
    bool success = admitted && !state.failed && checkpoints && count == required && passed == required && !partial && immutable;
    d_put(report, "],\"cases_total\":"); d_put_usize(report, count); d_put(report, ",\"cases_passed\":"); d_put_usize(report, passed); d_put(report, ",\"observations\":"); d_put_usize(report, count * 2);
    d_put(report, ",\"observations_completed\":"); d_put_usize(report, completed); d_put(report, ",\"partial\":"); native_put_bool(report, partial);
    d_put(report, ",\"source_bindings_sha256\":"); sh39_library_json(report, d_buffer_text(bindings_hash)); d_put(report, ",\"source_and_compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"status\":"); sh39_put_status(report, success); d_put(report, "}\n");
    bool written = false;
    if fresh && report.ok {
        DBuffer contents = DBuffer{data = report.data + start, length = report.length - start, capacity = report.length - start, ok = true}; written = sh39_library_write(sh39_library_join(output, "report.json"), contents);
    }
    d_buffer_destroy(bindings_hash); d_buffer_destroy(after); d_buffer_destroy(before); d_buffer_destroy(compiler_hash); return success && written && report.ok;
}
