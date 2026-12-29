import system.io;
import system.memory;
import system.text;

unsafe bool sh39_semantic_hash(text filename, usize limit, ref DBuffer digest) {
    DBuffer source = sh39_library_read(filename, limit); if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    bool okay = source.ok && digest.ok && digest.length == 64; d_buffer_destroy(source); return okay;
}

unsafe bool sh39_semantic_bound(text filename, text wanted, usize limit) {
    DBuffer digest = d_buffer_create(65); bool okay = sh39_semantic_hash(filename, limit, digest) && d_buffer_text(digest) == wanted; d_buffer_destroy(digest); return okay;
}

unsafe bool sh39_semantic_bind(text filename, text wanted, ref DBuffer bindings) {
    DBuffer digest = d_buffer_create(65); bool okay = sh39_semantic_hash(filename, 131072, digest) && d_buffer_text(digest) == wanted;
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10); d_buffer_destroy(digest); return okay && bindings.ok;
}

unsafe bool sh39_semantic_sources(text root, text spec, ref DBuffer bindings) {
    bool okay = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(spec, "authority")), sh39_library_field(spec, "authority_sha256"), bindings);
    text warning = sh39_library_field(spec, "warning_authority");
    if warning != "" { okay = sh39_semantic_bind(sh39_library_join(root, warning), sh39_library_field(spec, "warning_authority_sha256"), bindings) && okay; }
    text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        bool native = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(row, "native_source")), sh39_library_field(row, "native_source_sha256"), bindings);
        bool vm = sh39_semantic_bind(sh39_library_join(root, sh39_library_field(row, "vm_source")), sh39_library_field(row, "vm_source_sha256"), bindings);
        okay = native && vm && okay; count = count + 1;
    }
    return okay && !state.failed && count == sh39_json_integer(spec, "case_count");
}

unsafe bool sh39_semantic_render(text root, text directory, text row, bool vm) {
    text mode = "native"; text filename = "main.p"; if vm { mode = "vm"; filename = "script.p"; }
    text source_name = text.concat(mode, "_source"); text hash_name = text.concat(mode, "_source_sha256");
    text source_path = sh39_library_join(root, sh39_library_field(row, source_name));
    bool okay = sh39_semantic_bound(source_path, sh39_library_field(row, hash_name), 131072);
    DBuffer source = sh39_library_read(source_path, 131072); usize count = sh39_json_integer(row, text.concat(mode, "_render_bytes"));
    okay = okay && source.ok && count < source.length && source.length - count == 1 && *(source.data + count) == cast(byte, 10);
    DBuffer digest = d_buffer_create(65);
    if okay { source.length = count; winmd_sha256_hex(source.data, source.length, digest); okay = digest.ok && d_buffer_text(digest) == sh39_library_field(row, text.concat(mode, "_render_sha256")); }
    if okay { okay = sh39_library_write(sh39_library_join(directory, filename), source); }
    d_buffer_destroy(digest); d_buffer_destroy(source); return okay;
}

unsafe bool sh39_semantic_project(text directory) {
    DBuffer project = d_buffer_create(4096);
    d_put(project, "{\"name\":\"retained-reference-rejection\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"probe\":[");
    sh39_library_json(project, sh39_library_join(directory, "main.p")); d_put(project, "]}}");
    bool okay = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return okay;
}

unsafe void sh39_semantic_command(ref DBuffer command, text compiler, text directory, text operation) {
    if operation == "native" { sh39_host_quote(command, sh39_library_join(directory, "program.exe")); return; }
    sh39_host_quote(command, compiler);
    if operation == "build" || operation == "build-project" {
        d_put(command, " build");
        if operation == "build-project" { sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json"))); }
        else { sh39_library_arg(command, sh39_library_join(directory, "main.p")); }
        sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "program.exe"))); d_put(command, " --no-cache");
    } else if operation == "check" { d_put(command, " --native-check"); sh39_library_arg(command, sh39_library_join(directory, "openc.project.json")); }
    else if operation == "vm" || operation == "vm-main" {
        text filename = "script.p"; if operation == "vm-main" { filename = "main.p"; }
        d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, filename));
    }
    else { command.ok = false; }
}

unsafe bool sh39_semantic_phase(text compiler, text directory, text cwd, text operation, text expectation, bool ready, ref bool completed, ref DBuffer report) {
    text spec = expectation; if spec == "" { spec = "{}"; }
    DBuffer command = d_buffer_create(32768); sh39_semantic_command(command, compiler, directory, operation);
    usize capacity = sh39_json_integer(spec, "output_limit"); usize timeout = sh39_json_integer(spec, "timeout_ms");
    Sh39Capture captured = sh39_capture_create(capacity); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = false; if ready && command.ok { ran = sh39_process_capture(d_buffer_text(command), cwd, "", timeout, captured); }
    completed = captured.complete; bool passed = ran && sh39_semantic_assert(captured, spec);
    d_put(report, "{\"operation\":"); sh39_library_json(report, operation); d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command));
    DBuffer digest = d_buffer_create(65); winmd_sha256_hex(command.data, command.length, digest); d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"ready\":"); native_put_bool(report, ready); d_put(report, ",\"expected\":"); d_put(report, spec);
    d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    d_buffer_destroy(digest); d_buffer_destroy(command); return passed && report.ok;
}

unsafe bool sh39_semantic_profile_project(text directory, text profile) {
    if profile != "standard" && profile != "critical" { return false; }
    DBuffer project = d_buffer_create(1024);
    d_put(project, "{\"name\":\"reachability\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"target\":\"windows-x86_64\",\"profile\":");
    sh39_library_json(project, profile); d_put(project, ",\"modules\":{\"example\":[\"main.p\"]}}");
    bool okay = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return okay;
}

unsafe bool sh39_semantic_profile_case(text compiler, text root, text output, text row, bool admitted, ref usize completed, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); text profile = sh39_library_field(row, "profile");
    bool rejection = sh39_library_field(row, "assertion") == "build-rejection";
    text directory = sh39_library_join(output, name); bool created = admitted && sh39_library_mkdir(directory);
    bool native_ready = created && sh39_semantic_render(root, directory, row, false) && sh39_semantic_profile_project(directory, profile);
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"profile\":"); sh39_library_json(report, profile);
    d_put(report, ",\"assertion\":"); sh39_library_json(report, sh39_library_field(row, "assertion"));
    bool native_completed = false; bool native = false;
    if rejection {
        d_put(report, ",\"native\":");
        native = sh39_semantic_phase(compiler, directory, directory, "build-project", sh39_library_raw(row, "native"), native_ready, native_completed, report);
        d_put(report, ",\"build\":null");
    } else {
        d_put(report, ",\"build\":"); bool build_completed = false;
        bool built = sh39_semantic_phase(compiler, directory, directory, "build-project", sh39_library_raw(row, "build"), native_ready, build_completed, report);
        d_put(report, ",\"native\":");
        native = sh39_semantic_phase(compiler, directory, directory, "native", sh39_library_raw(row, "native"), built, native_completed, report);
    }
    bool immutable = true;
    if native_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "main.p"), sh39_library_field(row, "native_render_sha256"), 131072); }
    bool vm_ready = created && sh39_semantic_render(root, directory, row, true);
    if vm_ready {
        DBuffer script = sh39_library_read(sh39_library_join(directory, "script.p"), 131072);
        vm_ready = script.ok && sh39_library_write(sh39_library_join(directory, "main.p"), script); d_buffer_destroy(script);
    }
    d_put(report, ",\"vm\":"); bool vm_completed = false;
    bool vm = sh39_semantic_phase(compiler, directory, directory, "vm-main", sh39_library_raw(row, "vm"), vm_ready, vm_completed, report);
    if vm_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "main.p"), sh39_library_field(row, "vm_render_sha256"), 131072) && immutable; }
    if native_completed { completed = completed + 1; } if vm_completed { completed = completed + 1; }
    bool passed = native && vm && immutable;
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    io.print("reachability "); io.print(name); if passed { io.println(" PASS"); } else { io.println(" FAIL/BLOCKED"); } return passed && report.ok;
}

unsafe bool sh39_semantic_case(text compiler, text root, text output, text gate, text row, bool admitted, ref usize completed, ref DBuffer report) {
    if gate == "reachability" { return sh39_semantic_profile_case(compiler, root, output, row, admitted, completed, report); }
    text name = sh39_library_field(row, "name"); text assertion = sh39_library_field(row, "assertion"); bool build_rejection = assertion == "build-rejection"; bool rejection = assertion == "rejection" || build_rejection;
    text directory = sh39_library_join(output, name); bool created = admitted && sh39_library_mkdir(directory);
    bool native_ready = created && sh39_semantic_render(root, directory, row, false);
    bool vm_ready = created && sh39_semantic_render(root, directory, row, true);
    if rejection && !build_rejection { native_ready = native_ready && sh39_semantic_project(directory); }
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"assertion\":"); sh39_library_json(report, assertion);
    d_put(report, ",\"native_source_sha256\":"); sh39_library_json(report, sh39_library_field(row, "native_source_sha256"));
    d_put(report, ",\"native_render_sha256\":"); sh39_library_json(report, sh39_library_field(row, "native_render_sha256"));
    d_put(report, ",\"vm_source_sha256\":"); sh39_library_json(report, sh39_library_field(row, "vm_source_sha256"));
    d_put(report, ",\"vm_render_sha256\":"); sh39_library_json(report, sh39_library_field(row, "vm_render_sha256"));
    bool built = native_ready;
    if !rejection {
        text build_cwd = directory; if gate == "switch" || gate == "slice-ranges" || gate == "initialization" { build_cwd = root; }
        d_put(report, ",\"build\":"); bool build_completed = false;
        built = sh39_semantic_phase(compiler, directory, build_cwd, "build", sh39_library_raw(row, "build"), native_ready, build_completed, report);
    }
    d_put(report, ",\"vm\":"); bool vm_completed = false;
    text vm_cwd = directory; if gate == "initialization" { vm_cwd = root; }
    bool vm = sh39_semantic_phase(compiler, directory, vm_cwd, "vm", sh39_library_raw(row, "vm"), vm_ready, vm_completed, report);
    d_put(report, ",\"native\":"); bool native_completed = false; text operation = "native"; if rejection { operation = "check"; } if build_rejection { operation = "build"; }
    text native_cwd = directory; if build_rejection && gate == "initialization" { native_cwd = root; }
    bool native = sh39_semantic_phase(compiler, directory, native_cwd, operation, sh39_library_raw(row, "native"), built, native_completed, report);
    if vm_completed { completed = completed + 1; } if native_completed { completed = completed + 1; }
    bool immutable = true;
    if created {
        if native_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "main.p"), sh39_library_field(row, "native_render_sha256"), 131072) && immutable; }
        if vm_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "script.p"), sh39_library_field(row, "vm_render_sha256"), 131072) && immutable; }
    }
    bool passed = native && vm && built && immutable;
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    io.print(gate); io.print(" "); io.print(name); if passed { io.println(" PASS"); } else { io.println(" FAIL/BLOCKED"); } return passed && report.ok;
}
