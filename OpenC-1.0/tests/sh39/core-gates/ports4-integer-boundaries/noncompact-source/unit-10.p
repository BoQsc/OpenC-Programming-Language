import system.io;
import system.memory;
import system.text;

unsafe bool sh39_lifetime_project(text root, text directory, text row, bool coff) {
    DBuffer project = d_buffer_create(4096);
    if coff { d_put(project, "{\"modules\":{\"app\":["); }
    else {
        d_put(project, "{\"name\":"); sh39_library_json(project, sh39_library_field(row, "name"));
        d_put(project, ",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"probe\":[");
    }
    sh39_library_json(project, sh39_library_join(directory, "main.p")); d_put(project, "]");
    if !coff && sh39_library_raw(row, "actual_memory_module") == "true" {
        d_put(project, ",\"system.memory\":["); sh39_library_json(project, sh39_library_join(root, "standard_library/system.memory/source/memory.p")); d_put(project, "]");
    }
    d_put(project, "}}"); bool okay = project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return okay;
}

unsafe void sh39_lifetime_command(ref DBuffer command, text compiler, text directory, text operation) {
    if operation == "native" { sh39_host_quote(command, sh39_library_join(directory, "program.exe")); return; }
    sh39_host_quote(command, compiler);
    if operation == "build" {
        d_put(command, " build"); sh39_library_arg(command, sh39_library_join(directory, "main.p"));
        sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "program.exe"))); d_put(command, " --no-cache");
    } else if operation == "coff" {
        d_put(command, " artifact"); sh39_library_arg(command, text.concat("--project=", sh39_library_join(directory, "openc.project.json")));
        d_put(command, " --kind=module-coff-set"); sh39_library_arg(command, text.concat("--output=", sh39_library_join(directory, "objects")));
        sh39_library_arg(command, text.concat("--linked-exe=", sh39_library_join(directory, "program.exe")));
    } else if operation == "check" {
        d_put(command, " --native-check"); sh39_library_arg(command, sh39_library_join(directory, "openc.project.json"));
    } else if operation == "vm" {
        d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "script.p"));
    } else { command.ok = false; }
}

unsafe bool sh39_lifetime_phase(text compiler, text directory, text operation, text expectation, bool ready, ref bool completed, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); sh39_lifetime_command(command, compiler, directory, operation);
    usize capacity = sh39_json_integer(expectation, "output_limit"); usize timeout = sh39_json_integer(expectation, "timeout_ms");
    Sh39Capture captured = sh39_capture_create(capacity); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = false; if ready && command.ok { ran = sh39_process_capture(d_buffer_text(command), directory, "", timeout, captured); }
    completed = captured.complete; bool passed = ran && sh39_semantic_assert(captured, expectation);
    d_put(report, "{\"operation\":"); sh39_library_json(report, operation); d_put(report, ",\"command\":"); sh39_library_json(report, d_buffer_text(command));
    DBuffer digest = d_buffer_create(65); winmd_sha256_hex(command.data, command.length, digest); d_put(report, ",\"command_sha256\":"); sh39_library_json(report, d_buffer_text(digest));
    d_put(report, ",\"ready\":"); native_put_bool(report, ready); d_put(report, ",\"expected\":"); d_put(report, expectation);
    d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, captured); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    d_buffer_destroy(digest); d_buffer_destroy(command); return passed && report.ok;
}

unsafe bool sh39_lifetime_case(text compiler, text root, text output, text gate, text row, bool admitted, ref usize completed, ref DBuffer report) {
    text name = sh39_library_field(row, "name"); bool fields = gate == "resource-fields"; bool coff = gate == "native-cleanup-coff";
    text directory = sh39_library_join(output, name); bool created = admitted && sh39_library_mkdir(directory);
    bool native_ready = created && sh39_semantic_render(root, directory, row, false);
    bool vm_ready = false; if !fields { vm_ready = created && sh39_semantic_render(root, directory, row, true); }
    if fields || coff { native_ready = native_ready && sh39_lifetime_project(root, directory, row, coff); }
    d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"assertion\":"); sh39_library_json(report, sh39_library_field(row, "assertion"));
    d_put(report, ",\"native_source_sha256\":"); sh39_library_json(report, sh39_library_field(row, "native_source_sha256"));
    d_put(report, ",\"native_render_sha256\":"); sh39_library_json(report, sh39_library_field(row, "native_render_sha256"));
    bool built = native_ready;
    if !fields {
        d_put(report, ",\"build\":"); bool build_completed = false; text build_operation = "build"; if coff { build_operation = "coff"; }
        built = sh39_lifetime_phase(compiler, directory, build_operation, sh39_library_raw(row, "build"), native_ready, build_completed, report);
    }
    d_put(report, ",\"native\":"); bool native_completed = false; text native_operation = "native"; if fields { native_operation = "check"; }
    bool native = sh39_lifetime_phase(compiler, directory, native_operation, sh39_library_raw(row, "native"), built, native_completed, report);
    bool vm = true; bool vm_completed = false;
    if !fields {
        d_put(report, ",\"vm\":"); vm = sh39_lifetime_phase(compiler, directory, "vm", sh39_library_raw(row, "vm"), vm_ready, vm_completed, report);
    }
    if native_completed { completed = completed + 1; } if vm_completed { completed = completed + 1; }
    bool immutable = true;
    if native_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "main.p"), sh39_library_field(row, "native_render_sha256"), 131072) && immutable; }
    if vm_ready { immutable = sh39_semantic_bound(sh39_library_join(directory, "script.p"), sh39_library_field(row, "vm_render_sha256"), 131072) && immutable; }
    bool passed = native && vm && built && immutable;
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, passed); d_put(report, "}");
    io.print(gate); io.print(" "); io.print(name); if passed { io.println(" PASS"); } else { io.println(" FAIL/BLOCKED"); } return passed && report.ok;
}
