import system.file;
import system.memory;
import system.path;
import system.text;

struct Sh39ReferenceGateNames {
    DBuffer bytes;
    ptr byte data;
    PackedBuffer records;
}

struct Sh39ReferenceGate {
    text compiler;
    text root;
    text output;
    text name;
    DBuffer rows;
    DBuffer digests;
    DBuffer compiler_sha;
    DBuffer artifact_digests;
    Sh39ReferenceGateNames inputs;
    Sh39ReferenceGateNames ids;
    Sh39ReferenceGateNames artifacts;
    usize compiler_bytes;
    usize observations;
    usize failures;
    usize commands;
    usize cases;
    usize cases_passed;
    bool script;
    bool ok;
}

unsafe Sh39ReferenceGateNames sh39_gate_names_create() {
    return Sh39ReferenceGateNames{bytes = d_buffer_create(262144), data = memory.alloc(4096 * record_stride()),
        records = PackedBuffer{length = 0, capacity = 4096}};
}

unsafe void sh39_gate_names_destroy(ref Sh39ReferenceGateNames names) {
    d_buffer_destroy(names.bytes); memory.free(names.data);
}

unsafe text sh39_gate_name(ref Sh39ReferenceGateNames names, usize index) {
    if index >= names.records.length { return ""; }
    return text.from_utf8(names.bytes.data + read_record_field(names.data, index, 0), read_record_field(names.data, index, 1));
}

unsafe usize sh39_gate_name_find(ref Sh39ReferenceGateNames names, text value) {
    usize index = 0; while index < names.records.length { if sh39_gate_name(names, index) == value { return index; } index = index + 1; }
    return names.records.length;
}

unsafe bool sh39_gate_name_add(ref Sh39ReferenceGateNames names, text value) {
    if sh39_gate_name_find(names, value) < names.records.length { return true; }
    if names.records.length >= names.records.capacity || text.byte_length(value) > names.bytes.capacity - names.bytes.length { return false; }
    usize record = names.records.length;
    write_record_field(names.data, record, 0, names.bytes.length); write_record_field(names.data, record, 1, text.byte_length(value));
    write_record_field(names.data, record, 2, 0); write_record_field(names.data, record, 3, 0); write_record_field(names.data, record, 4, 0);
    d_put(names.bytes, value); names.records.length = record + 1; return names.bytes.ok;
}

unsafe bool sh39_gate_bytes_equal(ref DBuffer first, ref DBuffer second) {
    if !first.ok || !second.ok || first.length != second.length { return false; }
    usize index = 0; while index < first.length { if *(first.data + index) != *(second.data + index) { return false; } index = index + 1; }
    return true;
}

unsafe bool sh39_gate_text_equal(ref DBuffer actual, text expected) {
    return actual.ok && actual.length == text.byte_length(expected) && d_buffer_text(actual) == expected;
}

unsafe bool sh39_gate_write(text filename, text value) {
    if !cli_release_ensure_directory(path.directory(filename)) { return false; }
    status written = coff_write_text(filename, value); return written.ok;
}

unsafe bool sh39_gate_write_bytes(text filename, ref DBuffer value) {
    if !value.ok || !cli_release_ensure_directory(path.directory(filename)) { return false; }
    status written = coff_write_bytes(filename, value.data, value.length); return written.ok;
}

unsafe DBuffer sh39_gate_read(text filename, usize limit) {
    DBuffer result = d_buffer_create(1); result.ok = false;
    usize handle; usize length;
    status opened = sh39_release_stream_open(filename, out handle, out length);
    if !opened.ok { return result; } scope sh39_release_handle_close(handle);
    if length > limit { return result; }
    d_buffer_destroy(result); result = d_buffer_create(length + 1);
    if result.ok { result.ok = sh39_release_stream_read(handle, result.data, length); }
    if result.ok { result.length = length; } return result;
}

unsafe bool sh39_gate_digest(text filename, usize limit, ref DBuffer digest, ref usize bytes) {
    DBuffer input = sh39_gate_read(filename, limit);
    bool ok = input.ok; bytes = input.length;
    if ok { winmd_sha256_hex(input.data, input.length, digest); }
    d_buffer_destroy(input); return ok && digest.ok && digest.length == 64;
}

unsafe bool sh39_gate_bind(ref Sh39ReferenceGate gate, text relative) {
    if !sh39_relative_path(relative) { gate.ok = false; return false; }
    DBuffer digest = d_buffer_create(64); usize bytes = 0;
    bool ok = sh39_gate_digest(sh39_reference_path(gate.root, relative), 4194304, digest, bytes);
    usize existing = sh39_gate_name_find(gate.inputs, relative);
    if ok && existing < gate.inputs.records.length {
        text previous = text.from_utf8(gate.digests.data + read_record_field(gate.inputs.data, existing, 2), 64);
        ok = previous == d_buffer_text(digest) && read_record_field(gate.inputs.data, existing, 3) == bytes;
    } else if ok {
        ok = gate.digests.capacity - gate.digests.length >= 64 && sh39_gate_name_add(gate.inputs, relative);
        if ok {
            write_record_field(gate.inputs.data, existing, 2, gate.digests.length); write_record_field(gate.inputs.data, existing, 3, bytes);
            d_put(gate.digests, d_buffer_text(digest));
        }
    }
    d_buffer_destroy(digest); gate.ok = gate.ok && ok; return ok;
}

unsafe bool sh39_gate_bindings_unchanged(ref Sh39ReferenceGate gate) {
    bool ok = true; usize index = 0;
    while index < gate.inputs.records.length {
        text relative = sh39_gate_name(gate.inputs, index); DBuffer digest = d_buffer_create(64); usize bytes = 0;
        bool read = sh39_gate_digest(sh39_reference_path(gate.root, relative), 4194304, digest, bytes);
        text previous = text.from_utf8(gate.digests.data + read_record_field(gate.inputs.data, index, 2), 64);
        ok = read && previous == d_buffer_text(digest) && bytes == read_record_field(gate.inputs.data, index, 3) && ok;
        d_buffer_destroy(digest); index = index + 1;
    }
    return ok;
}

unsafe bool sh39_gate_artifacts_intact(ref Sh39ReferenceGate gate) {
    bool ok = true; usize index = 0;
    while index < gate.artifacts.records.length {
        text relative = sh39_gate_name(gate.artifacts, index); DBuffer digest = d_buffer_create(64); usize bytes = 0;
        bool read = sh39_gate_digest(sh39_reference_path(gate.output, relative), 4194304, digest, bytes);
        text previous = text.from_utf8(gate.artifact_digests.data + read_record_field(gate.artifacts.data, index, 2), 64);
        ok = read && previous == d_buffer_text(digest) && bytes == read_record_field(gate.artifacts.data, index, 3) && ok;
        d_buffer_destroy(digest); index = index + 1;
    }
    return ok;
}

unsafe Sh39ReferenceGate sh39_gate_create(text compiler, text root, text output, text name, bool script) {
    usize row_capacity = 8388608; if name == "sh39-ci-controller" { row_capacity = 4194304; }
    Sh39ReferenceGate gate = Sh39ReferenceGate{compiler = compiler, root = root, output = output, name = name,
        rows = d_buffer_create(row_capacity), digests = d_buffer_create(262144), compiler_sha = d_buffer_create(64),
        artifact_digests = d_buffer_create(262144), inputs = sh39_gate_names_create(), ids = sh39_gate_names_create(), artifacts = sh39_gate_names_create(), compiler_bytes = 0,
        observations = 0, failures = 0, commands = 0, cases = 0, cases_passed = 0, script = script, ok = true};
    gate.ok = sh39_links_attributes(output) == 4294967295 && cli_release_ensure_directory(output);
    gate.ok = gate.ok && sh39_gate_digest(compiler, 33554432, gate.compiler_sha, gate.compiler_bytes) && gate.compiler_bytes != 0;
    return gate;
}

unsafe void sh39_gate_destroy(ref Sh39ReferenceGate gate) {
    d_buffer_destroy(gate.rows); d_buffer_destroy(gate.digests); d_buffer_destroy(gate.compiler_sha);
    d_buffer_destroy(gate.artifact_digests); sh39_gate_names_destroy(gate.inputs); sh39_gate_names_destroy(gate.ids); sh39_gate_names_destroy(gate.artifacts);
}

unsafe bool sh39_gate_row_begin(ref Sh39ReferenceGate gate, text id, bool passed) {
    bool unique = sh39_gate_name_find(gate.ids, id) == gate.ids.records.length;
    bool ok = passed && unique && gate.ok; gate.ok = gate.ok && sh39_gate_name_add(gate.ids, id);
    if gate.observations != 0 { d_put(gate.rows, ","); }
    d_put(gate.rows, "{\"id\":"); sh39_json_text(gate.rows, id); d_put(gate.rows, ",\"passed\":"); native_put_bool(gate.rows, ok);
    gate.observations = gate.observations + 1; if !ok { gate.failures = gate.failures + 1; }
    return ok;
}

unsafe bool sh39_gate_assert(ref Sh39ReferenceGate gate, text id, bool passed) {
    bool ok = sh39_gate_row_begin(gate, id, passed); d_put(gate.rows, "}"); return ok;
}

unsafe bool sh39_gate_case(ref Sh39ReferenceGate gate, text id, bool passed) {
    bool ok = sh39_gate_row_begin(gate, id, passed); d_put(gate.rows, ",\"kind\":\"retained-case\"}");
    gate.cases = gate.cases + 1; if ok { gate.cases_passed = gate.cases_passed + 1; } return ok;
}

unsafe void sh39_gate_arg(ref DBuffer command, text value) {
    d_put(command, " "); if !sh39_host_quote(command, value) { command.ok = false; }
}

unsafe void sh39_gate_named(ref DBuffer command, text flag, text value) {
    DBuffer argument = d_buffer_create(text.byte_length(flag) + text.byte_length(value) + 1);
    d_put(argument, flag); d_put(argument, value); sh39_gate_arg(command, d_buffer_text(argument)); d_buffer_destroy(argument);
}

unsafe bool sh39_gate_stream_record(ref Sh39ReferenceGate gate, text name, ref DBuffer bytes) {
    DBuffer relative = d_buffer_create(128); d_put(relative, "raw/"); d_put_usize(relative, gate.commands); d_put(relative, "-"); d_put(relative, name); d_put(relative, ".bin");
    bool written = sh39_gate_write_bytes(sh39_reference_path(gate.output, d_buffer_text(relative)), bytes);
    DBuffer digest = d_buffer_create(64); winmd_sha256_hex(bytes.data, bytes.length, digest);
    usize artifact = gate.artifacts.records.length;
    bool indexed = sh39_gate_name_find(gate.artifacts, d_buffer_text(relative)) == artifact && gate.artifact_digests.capacity - gate.artifact_digests.length >= 64 &&
        sh39_gate_name_add(gate.artifacts, d_buffer_text(relative));
    if indexed {
        write_record_field(gate.artifacts.data, artifact, 2, gate.artifact_digests.length); write_record_field(gate.artifacts.data, artifact, 3, bytes.length);
        d_put(gate.artifact_digests, d_buffer_text(digest));
    }
    d_put(gate.rows, "{\"bytes\":"); d_put_usize(gate.rows, bytes.length); d_put(gate.rows, ",\"sha256\":"); sh39_json_text(gate.rows, d_buffer_text(digest));
    d_put(gate.rows, ",\"artifact\":"); sh39_json_text(gate.rows, d_buffer_text(relative)); d_put(gate.rows, "}");
    d_buffer_destroy(relative); d_buffer_destroy(digest); return written && indexed;
}

unsafe bool sh39_gate_capture_ok(ref Sh39Capture captured) {
    return captured.launched && captured.complete && captured.exit_observed && captured.guarded_before_execution &&
        !captured.timed_out && !captured.memory_exceeded && !captured.output_exceeded && captured.output.ok && captured.errors.ok &&
        captured.peak_private <= 268435456 && captured.peak_job_private <= 268435456 && captured.peak_working_set <= 67108864 &&
        captured.output.length + captured.errors.length <= 4194304;
}

unsafe bool sh39_gate_run(ref Sh39ReferenceGate gate, text id, ref DBuffer command, text directory,
    text input, i32 expected, usize timeout, ref DBuffer output, ref DBuffer errors) {
    Sh39Capture captured = sh39_capture_create(4194304);
    ptr byte owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(owner);
    bool completed = command.ok && gate.ok && sh39_process_capture(d_buffer_text(command), directory, input, timeout, captured);
    bool recorded = sh39_gate_record(gate, id, d_buffer_text(command), directory, expected, captured, output, errors);
    return completed && recorded;
}

unsafe bool sh39_gate_record(ref Sh39ReferenceGate gate, text id, text command, text directory, i32 expected,
    ref Sh39Capture captured, ref DBuffer output, ref DBuffer errors) {
    bool passed = sh39_gate_capture_ok(captured) && captured.exit_code == expected;
    gate.commands = gate.commands + 1; bool row = sh39_gate_row_begin(gate, id, passed);
    d_put(gate.rows, ",\"command\":"); sh39_json_text(gate.rows, command); d_put(gate.rows, ",\"cwd\":"); sh39_json_text(gate.rows, directory);
    d_put(gate.rows, ",\"measurement\":{\"launched\":"); native_put_bool(gate.rows, captured.launched);
    d_put(gate.rows, ",\"supervision_complete\":"); native_put_bool(gate.rows, captured.complete);
    d_put(gate.rows, ",\"guarded_before_execution\":"); native_put_bool(gate.rows, captured.guarded_before_execution);
    d_put(gate.rows, ",\"exit_code\":"); if !captured.exit_observed { d_put(gate.rows, "null"); }
    else if captured.exit_code < 0 { d_put(gate.rows, "-"); d_put_usize(gate.rows, cast(usize, -cast(i64, captured.exit_code))); }
    else { d_put_usize(gate.rows, cast(usize, captured.exit_code)); }
    d_put(gate.rows, ",\"elapsed_ms\":"); d_put_usize(gate.rows, captured.elapsed_ms);
    d_put(gate.rows, ",\"peak_private_bytes\":"); d_put_usize(gate.rows, captured.peak_private);
    d_put(gate.rows, ",\"peak_job_private_bytes\":"); d_put_usize(gate.rows, captured.peak_job_private);
    d_put(gate.rows, ",\"peak_working_set_bytes\":"); d_put_usize(gate.rows, captured.peak_working_set);
    d_put(gate.rows, ",\"timed_out\":"); native_put_bool(gate.rows, captured.timed_out);
    d_put(gate.rows, ",\"memory_limit_exceeded\":"); native_put_bool(gate.rows, captured.memory_exceeded);
    d_put(gate.rows, ",\"output_limit_exceeded\":"); native_put_bool(gate.rows, captured.output_exceeded); d_put(gate.rows, "},\"stdout\":");
    bool stdout_saved = sh39_gate_stream_record(gate, "stdout", captured.output); d_put(gate.rows, ",\"stderr\":");
    bool stderr_saved = sh39_gate_stream_record(gate, "stderr", captured.errors); d_put(gate.rows, "}");
    if !stdout_saved || !stderr_saved { gate.ok = false; }
    d_put_raw(output, captured.output.data, captured.output.length); d_put_raw(errors, captured.errors.data, captured.errors.length);
    return row && stdout_saved && stderr_saved && output.ok && errors.ok;
}

unsafe bool sh39_gate_finish(ref Sh39ReferenceGate gate, usize required_cases, ref DBuffer report) {
    DBuffer current = d_buffer_create(64); usize bytes = 0;
    bool identity = sh39_gate_digest(gate.compiler, 33554432, current, bytes) && bytes == gate.compiler_bytes && d_buffer_text(current) == d_buffer_text(gate.compiler_sha);
    bool bindings = sh39_gate_bindings_unchanged(gate); bool artifacts = sh39_gate_artifacts_intact(gate);
    sh39_gate_assert(gate, "complete-source-and-compiler-identities-unchanged", identity && bindings && artifacts);
    bool passed = gate.ok && gate.rows.ok && gate.failures == 0 && gate.observations > 1 && required_cases > 0 && gate.cases == required_cases && gate.cases_passed == required_cases;
    d_put(report, "{\"schema\":\"openc.sh39.reference_gate.v1\",\"gate\":"); sh39_json_text(report, gate.name);
    d_put(report, ",\"implementation_language\":\"OpenC\",\"python_invoked\":false,\"reused_legacy_report\":false,\"partial\":"); native_put_bool(report, gate.cases != required_cases);
    d_put(report, ",\"compiler_sha256\":"); sh39_json_text(report, d_buffer_text(gate.compiler_sha));
    d_put(report, ",\"compiler_bytes\":"); d_put_usize(report, gate.compiler_bytes); d_put(report, ",\"size_goal_bytes\":12582912,\"size_goal_met\":"); native_put_bool(report, gate.compiler_bytes <= 12582912);
    d_put(report, ",\"revision_warning_bytes\":20971520,\"architecture_revision_required\":"); native_put_bool(report, gate.compiler_bytes >= 20971520);
    d_put(report, ",\"execution\":"); if gate.script { sh39_json_text(report, "cli-script"); } else { sh39_json_text(report, "native"); }
    d_put(report, ",\"source_bindings\":["); usize index = 0;
    while index < gate.inputs.records.length {
        if index != 0 { d_put(report, ","); } d_put(report, "{\"path\":"); sh39_json_text(report, sh39_gate_name(gate.inputs, index));
        d_put(report, ",\"bytes\":"); d_put_usize(report, read_record_field(gate.inputs.data, index, 3)); d_put(report, ",\"sha256\":");
        sh39_json_text(report, text.from_utf8(gate.digests.data + read_record_field(gate.inputs.data, index, 2), 64)); d_put(report, "}"); index = index + 1;
    }
    d_put(report, "],\"required_cases\":"); d_put_usize(report, required_cases); d_put(report, ",\"cases_total\":"); d_put_usize(report, gate.cases);
    d_put(report, ",\"cases_passed\":"); d_put_usize(report, gate.cases_passed); d_put(report, ",\"observations\":"); d_put_usize(report, gate.observations);
    d_put(report, ",\"failures\":"); d_put_usize(report, gate.failures); d_put(report, ",\"rows\":["); d_put(report, d_buffer_text(gate.rows));
    d_put(report, "],\"status\":"); if passed { sh39_json_text(report, "PASS"); } else { sh39_json_text(report, "FAIL"); } d_put(report, "}\n");
    bool written = report.ok && sh39_gate_write(sh39_reference_path(gate.output, "report.json"), d_buffer_text(report));
    d_buffer_destroy(current); return passed && written;
}
