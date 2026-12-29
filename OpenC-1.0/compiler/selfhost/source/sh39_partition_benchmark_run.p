import system.memory;
import system.text;

unsafe bool sh39_partition_object_set(text directory, usize partitions, ref DBuffer identity) {
    DBuffer source = d_buffer_create(2097152);
    bool passed = sh39_content_gate_read(sh39_resources_join(directory, "part.modules.json"), 2097152, source);
    Sh39ReferenceJson manifest = sh39_jcreate(d_buffer_text(source)); d_buffer_destroy(source);
    passed = passed && manifest.ok && sh39_jget(manifest, 0, "schema") == "openc.source_partition_coff_set.v1" &&
        sh39_jget(manifest, 0, "status") == "COMPLETE";
    usize rows = sh39_jfield(manifest, 0, "partitions");
    passed = passed && sh39_jcount(manifest, rows) == partitions;
    d_put(identity, "["); usize index = 0;
    while passed && index < partitions {
        usize row = sh39_jat(manifest, rows, index);
        text digest = sh39_jget(manifest, row, "sha256");
        text object = sh39_jget(manifest, row, "object");
        DBuffer expected = d_buffer_create(text.byte_length(directory) + 64);
        d_put(expected, sh39_resources_join(directory, "part.part.")); d_put_usize(expected, index); d_put(expected, ".obj");
        passed = expected.ok && object == d_buffer_text(expected) && sh39_digest_valid(digest) && sh39_hash_matches(object, digest);
        d_buffer_destroy(expected);
        if index != 0 { d_put_byte(identity, 44); }
        sh39_json_text(identity, digest); index = index + 1;
    }
    d_put(identity, "]"); passed = passed && manifest.ok && identity.ok;
    sh39_jdestroy(manifest); return passed;
}

unsafe bool sh39_partition_run(text compiler, text project, text directory, usize partitions,
    ref usize ticks, ref usize frequency, ref DBuffer identity, ref DBuffer report) {
    bool ready = sh39_library_attributes(directory) == 4294967295 && sh39_library_mkdir(directory);
    DBuffer command = d_buffer_create(65536);
    sh39_host_quote(command, compiler); d_put(command, " artifact --kind=module-coff-set --source-chunks=1");
    sh39_content_gate_named(command, "--project=", project);
    sh39_content_gate_named(command, "--output=", sh39_resources_join(directory, "part"));
    sh39_content_gate_named(command, "--linked-exe=", sh39_resources_join(directory, "program.exe"));
    sh39_content_gate_named(command, "--timings=", sh39_resources_join(directory, "timings.json"));
    DBuffer number = d_buffer_create(32); d_put_usize(number, partitions);
    sh39_content_gate_named(command, "--source-partitions=", d_buffer_text(number)); d_buffer_destroy(number);
    Sh39Capture capture = sh39_capture_create(1048576); capture.sample_interval_ms = 10;
    ptr byte capture_owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(capture_owner);
    bool executed = false;
    if ready && command.ok { executed = sh39_process_capture(d_buffer_text(command), directory, "", 120000, capture); }
    bool passed = executed && sh39_compiler_capture_valid(capture) && capture.exit_code == 0 &&
        capture.elapsed_ticks > 0 && capture.ticks_per_second > 0;
    DBuffer image = d_buffer_create(65); DBuffer objects = d_buffer_create(8192); DBuffer timings = d_buffer_create(2097152);
    passed = passed && cli_workflow_sha256(sh39_resources_join(directory, "program.exe"), image) &&
        sh39_partition_object_set(directory, partitions, objects) &&
        sh39_content_gate_read(sh39_resources_join(directory, "timings.json"), 2097152, timings) &&
        sh39_json_valid(d_buffer_text(timings));
    if passed {
        ticks = capture.elapsed_ticks; frequency = capture.ticks_per_second;
        d_put(identity, d_buffer_text(image)); d_put_byte(identity, 10); d_put(identity, d_buffer_text(objects));
    }
    d_put(report, "{\"command\":"); sh39_json_text(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":"); sh39_capture_report(report, capture);
    d_put(report, ",\"exe_sha256\":"); sh39_json_text(report, d_buffer_text(image));
    d_put(report, ",\"objects_sha256\":");
    if objects.ok && sh39_json_valid(d_buffer_text(objects)) { d_put(report, d_buffer_text(objects)); } else { d_put(report, "null"); }
    d_put(report, ",\"phases_ms\":"); text phases = sh39_json_field(d_buffer_text(timings), "phases_ms");
    if phases != "" && sh39_json_valid(phases) { d_put(report, phases); } else { d_put(report, "{}"); }
    d_put(report, ",\"failure_phase\":");
    text failure = "none";
    if !ready { failure = "fresh-output-directory"; }
    else if !command.ok { failure = "command-construction"; }
    else if !executed || !sh39_compiler_capture_valid(capture) { failure = "process-supervision"; }
    else if capture.exit_code != 0 { failure = "compiler-exit"; }
    else if !passed { failure = "artifact-manifest-hash-or-timing-validation"; }
    sh39_json_text(report, failure);
    d_put(report, ",\"passed\":"); native_put_bool(report, passed); d_put(report, "}");
    d_buffer_destroy(image); d_buffer_destroy(objects); d_buffer_destroy(timings); d_buffer_destroy(command);
    return passed && identity.ok && report.ok;
}

unsafe bool sh39_partition_discard_outputs(text directory, usize partitions) {
    bool passed = true; usize index = 0;
    while index <= partitions {
        DBuffer name = d_buffer_create(text.byte_length(directory) + 64);
        if index == partitions { d_put(name, sh39_resources_join(directory, "program.exe")); }
        else { d_put(name, sh39_resources_join(directory, "part.part.")); d_put_usize(name, index); d_put(name, ".obj"); }
        usize attributes = sh39_library_attributes(d_buffer_text(name));
        if attributes != 4294967295 {
            passed = (attributes & 1040) == 0 && passed;
            if (attributes & 1040) == 0 { passed = sh39_library_remove(d_buffer_text(name)) && passed; }
        }
        d_buffer_destroy(name); index = index + 1;
    }
    return passed;
}
