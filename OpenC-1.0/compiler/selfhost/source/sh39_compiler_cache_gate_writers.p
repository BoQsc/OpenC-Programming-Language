import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe i32 sh39_compiler_cache_writer(text compiler, text project, text root, text output, text prefix, text expected_hash) {
    status made = sh28_template_create_directory(output); if !made.ok { return 1; }
    Sh39ContentGate gate = Sh39ContentGate{compiler = compiler, root = root, output = output, observations = d_buffer_create(4194304), assertions = 0, failures = 0, commands = 0};
    bool ready = sh39_content_gate_write(sh39_resources_join(output, "ready"), "ready\n"); text begin = sh39_resources_join(path.directory(prefix), "begin");
    usize started = process.monotonic_milliseconds(); bool released = false;
    while ready && !released && process.monotonic_milliseconds() - started < 20000 {
        released = sh39_cc_attributes(begin) != 4294967295; if !released { sh39_capture_sleep(2); }
    }
    DBuffer marker = d_buffer_create(64); released = released && sh39_content_gate_read(begin, 64, marker) && d_buffer_text(marker) == "go\n"; d_buffer_destroy(marker);
    sh39_content_gate_assert(gate, ready && released, "both native writer controllers ready before shared barrier release");
    Sh39CacheBuild result = sh39_cc_build_result(); bool built = ready && released && sh39_cc_artifact(gate, compiler, project, "writer", true, 32, prefix, result);
    bool exact = built && d_buffer_text(result.hash) == expected_hash; sh39_content_gate_assert(gate, exact, "concurrent shared-cache writer complete image equals direct reference SHA-256");
    DBuffer report = d_buffer_create(6291456); bool written = sh39_content_gate_finish(gate, "cache-writer", report);
    ptr byte owner = reinterpret(ptr byte, &result); sh39_cc_build_destroy(owner); d_buffer_destroy(report); d_buffer_destroy(gate.observations); if exact && written { return 0; } return 1;
}

unsafe bool sh39_cc_writer_report(ref Sh39ContentGate gate, text directory) {
    DBuffer report = d_buffer_create(6291456); bool valid = sh39_content_gate_read(sh39_resources_join(directory, "report.json"), 6291456, report);
    text value = d_buffer_text(report); valid = valid && sh39_decoded_field(value, "gate") == "cache-writer" && sh39_decoded_field(value, "status") == "PASS" &&
        sh39_json_field(value, "commands") == "1" && sh39_json_field(value, "failures") == "0";
    if gate.assertions != 0 { d_put(gate.observations, ","); } d_put(gate.observations, "{\"assertion\":\"concurrent writer exact native capture report\",\"passed\":"); native_put_bool(gate.observations, valid);
    d_put(gate.observations, ",\"worker\":"); if report.length != 0 { d_put(gate.observations, value); } else { d_put(gate.observations, "null"); } d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; gate.commands = gate.commands + 1; if !valid { gate.failures = gate.failures + 1; } d_buffer_destroy(report); return valid;
}

unsafe bool sh39_cc_writers(ref Sh39ContentGate gate, text project, text prefix, text expected_hash) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize query = sh39_content_gate_export(kernel, "QueryInformationJobObject"); if query == 0 { return false; }
    usize job = sh39_capture_create_job(null, null); if job == 0 { return false; } scope sh39_capture_close_handle(job);
    ptr byte state = memory.alloc(1024); ptr byte directory = sh28_platform_utf16(gate.output); if state == null || directory == null { memory.free(state); memory.free(directory); return false; }
    scope memory.free(state); scope memory.free(directory); usize index = 0; while index < 1024 { *(state + index) = cast(byte, 0); index = index + 1; }
    sh28_u32(state, 16, 8960); write_usize(state, 112, 268435456); write_usize(state, 120, 805306368);
    if sh39_capture_limits(job, 9, state, 144) == 0 { return false; }
    ptr byte startup = state + 160; sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 256);
    text first = sh39_resources_join(gate.output, "writer-0"); text second = sh39_resources_join(gate.output, "writer-1");
    bool good = true; usize count = 0; index = 0;
    while good && index < 2 {
        text output = first; if index == 1 { output = second; } DBuffer command = d_buffer_create(65536);
        native_put_quoted(command, process.executable_path()); d_put(command, " tool compiler-cache-writer");
        sh39_content_gate_argument(command, gate.compiler); sh39_content_gate_argument(command, project); sh39_content_gate_argument(command, gate.root);
        sh39_content_gate_argument(command, output); sh39_content_gate_argument(command, prefix); sh39_content_gate_argument(command, expected_hash);
        ptr byte wide = sh28_platform_utf16(d_buffer_text(command)); ptr byte information = state + 272 + index * 24;
        good = command.ok && wide != null && sh39_capture_create_process(null, wide, null, null, 0, 134217732, null, directory, startup, information) != 0;
        memory.free(wide); d_buffer_destroy(command);
        if good {
            count = count + 1; usize child = read_usize(information, 0);
            if sh39_capture_assign(job, child) == 0 { sh39_capture_kill_root(child, 1); sh39_capture_wait(child, 5000); good = false; }
        }
        index = index + 1;
    }
    bool guarded = good && count == 2; sh39_content_gate_assert(gate, guarded, "two native writer controllers assigned suspended to 768MiB aggregate Job before execution; each compiler separately parent-captured at 256/64MiB");
    index = 0; while good && index < 2 { if sh39_capture_resume(read_usize(state + 272 + index * 24, 8)) != 1 { good = false; } index = index + 1; }
    usize started = process.monotonic_milliseconds(); bool ready = false;
    while good && !ready {
        ready = sh39_cc_attributes(sh39_resources_join(first, "ready")) != 4294967295 && sh39_cc_attributes(sh39_resources_join(second, "ready")) != 4294967295;
        if process.monotonic_milliseconds() - started >= 20000 { good = false; }
        index = 0; while !ready && good && index < 2 { if sh39_capture_wait(read_usize(state + 272 + index * 24, 0), 0) == 0 { good = false; } index = index + 1; }
        if good && !ready { sh39_capture_sleep(2); }
    }
    if good { good = sh39_content_gate_write(sh39_resources_join(path.directory(prefix), "begin"), "go\n"); }
    bool exited = false;
    while good && !exited {
        exited = sh39_capture_wait(read_usize(state, 272), 0) == 0 && sh39_capture_wait(read_usize(state, 296), 0) == 0;
        if process.monotonic_milliseconds() - started >= 150000 { good = false; } if good && !exited { sh39_capture_sleep(5); }
    }
    if !good { sh39_capture_kill(job, 1); }
    index = 0; while index < count {
        ptr byte information = state + 272 + index * 24; usize child = read_usize(information, 0); sh39_capture_wait(child, 5000); u32 code = 0;
        bool observed = sh39_capture_exit(child, &code) != 0; good = good && observed && code == 0;
        sh39_capture_close_handle(read_usize(information, 8)); sh39_capture_close_handle(child); index = index + 1;
    }
    ptr byte accounting = state + 336;
    bool queried = sh39_content_gate_call(query, 5, job, 9, sh28_platform_word(accounting), 144, 0, 0) != 0;
    usize aggregate_peak = 0; if queried { aggregate_peak = read_usize(accounting, 136); }
    bool measured = queried && aggregate_peak != 0 && aggregate_peak <= 805306368;
    if gate.assertions != 0 { d_put(gate.observations, ","); }
    d_put(gate.observations, "{\"assertion\":\"real concurrent writer aggregate guard accounting\",\"passed\":"); native_put_bool(gate.observations, good && measured && exited && guarded);
    d_put(gate.observations, ",\"guarded_before_execution\":"); native_put_bool(gate.observations, guarded);
    d_put(gate.observations, ",\"controllers\":"); d_put_usize(gate.observations, count);
    d_put(gate.observations, ",\"per_process_private_limit_bytes\":268435456,\"aggregate_job_private_limit_bytes\":805306368,\"peak_job_private_bytes\":"); d_put_usize(gate.observations, aggregate_peak);
    d_put(gate.observations, ",\"elapsed_ms\":"); d_put_usize(gate.observations, process.monotonic_milliseconds() - started); d_put(gate.observations, "}");
    gate.assertions = gate.assertions + 1; if !(good && measured && exited && guarded) { gate.failures = gate.failures + 1; }
    sh39_content_gate_assert(gate, good && measured && exited && guarded, "both real concurrent writer controllers joined with zero observed exits and bounded aggregate Job peak");
    bool first_report = sh39_cc_writer_report(gate, first); bool second_report = sh39_cc_writer_report(gate, second);
    return good && measured && exited && guarded && first_report && second_report;
}
