import system.memory;
import system.text;

text sh39_worker_case_name(usize index) {
    if index == 0 { return "persistent-no-replay"; }
    if index == 1 { return "compile-failure-retains-session"; }
    if index == 2 { return "payload-cannot-forge-frame"; }
    if index == 3 { return "stderr-is-framed"; }
    if index == 4 { return "runtime-fault-ends-worker"; }
    if index == 5 { return "partial-header"; }
    if index == 6 { return "invalid-magic"; }
    if index == 7 { return "invalid-version"; }
    if index == 8 { return "invalid-kind"; }
    if index == 9 { return "oversized-request"; }
    if index == 10 { return "truncated-payload"; }
    return "";
}

unsafe void sh39_worker_request(ref DBuffer input, text cell) {
    d_put(input, "SH28"); pe32_put_u32(input, 1); pe32_put_u32(input, 1);
    pe32_put_u32(input, text.byte_length(cell)); d_put(input, cell);
}

unsafe void sh39_worker_input(usize index, ref DBuffer input) {
    if index == 0 {
        sh39_worker_request(input, "i32 x = 1; io.println(\"once\");"); sh39_worker_request(input, "x = x + 1; x");
        sh39_worker_request(input, ":type x + 2"); sh39_worker_request(input, ":vars"); sh39_worker_request(input, ":quit");
    } else if index == 1 {
        sh39_worker_request(input, "i32 x = 7;"); sh39_worker_request(input, "unknown_binding + 1");
        sh39_worker_request(input, "x"); sh39_worker_request(input, ":quit");
    } else if index == 2 { sh39_worker_request(input, "io.println(\"SH28\");"); sh39_worker_request(input, ":quit"); }
    else if index == 3 { sh39_worker_request(input, "io.error(\"warning\\n\");"); sh39_worker_request(input, ":quit"); }
    else if index == 4 { sh39_worker_request(input, "1 / 0"); sh39_worker_request(input, "42"); }
    else if index == 5 { d_put(input, "SH"); }
    else {
        text magic = "SH28"; if index == 6 { magic = "BAD!"; } d_put(input, magic);
        usize version = 1; if index == 7 { version = 2; } pe32_put_u32(input, version);
        usize kind = 1; if index == 8 { kind = 99; } pe32_put_u32(input, kind);
        usize length = 0; if index == 9 { length = 65537; } if index == 10 { length = 20; }
        pe32_put_u32(input, length); if index == 10 { d_put(input, "short"); }
    }
}

unsafe bool sh39_worker_frames(usize index, ref DBuffer output) {
    usize cursor = 0; usize completions = 0; usize values = 0;
    bool diagnostic = false; bool forged = false; bool stderr_frame = false; bool forbidden = false;
    DBuffer stdout = d_buffer_create(4194304); ptr byte stdout_owner = reinterpret(ptr byte, &stdout); scope d_buffer_destroy_owner(stdout_owner);
    while cursor < output.length {
        if output.length - cursor < 16 || !span_equals_ascii(d_buffer_text(output), cursor, 4, "SH28") { return false; }
        usize version = sh28_read32(output.data, cursor + 4); usize kind = sh28_read32(output.data, cursor + 8);
        usize length = sh28_read32(output.data, cursor + 12); cursor = cursor + 16;
        if version != 1 || kind < 2 || kind > 6 || length > 1048576 || length > output.length - cursor { return false; }
        text payload = project_slice(d_buffer_text(output), cursor, length); cursor = cursor + length;
        if kind == 2 { d_put(stdout, payload); if payload == "SH28\n" { forged = true; } }
        if kind == 3 && length != 0 { diagnostic = true; }
        if kind == 4 {
            if payload == "42" { forbidden = true; }
            if (index == 0 && payload != "2") || (index == 1 && payload != "7") { return false; }
            values = values + 1;
        }
        if kind == 5 { completions = completions + 1; }
        if kind == 6 && payload == "warning\n" { stderr_frame = true; }
    }
    if !stdout.ok { return false; }
    if index == 0 { return d_buffer_text(stdout) == "once\ni32\nx : i32 = 2\n" && values == 1 && completions == 5; }
    if index == 1 { return diagnostic && values == 1; }
    if index == 2 { return forged; }
    if index == 3 { return stderr_frame; }
    if index == 4 { return diagnostic && !forbidden; }
    return true;
}

unsafe bool sh39_worker_gate(text compiler, text root, text output, ref DBuffer report) {
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "worker", "compiler/selfhost/verify_sh28_worker.py",
        "424014d91faf60a9ab30581e6ca590787f968289e9e36d66c04705b3c88e8972", 11, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    usize index = 0;
    while index < 11 {
        DBuffer input = d_buffer_create(65553); sh39_worker_input(index, input);
        DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, compiler, "--sh28-session-worker");
        Sh39Capture capture = sh39_capture_create(4194304);
        bool completed = false;
        if run.admitted && input.ok { completed = sh39_retained_observe(command, root, d_buffer_text(input), 30000, capture); }
        i32 expected_exit = 0; if index == 4 { expected_exit = 1; } if index >= 5 { expected_exit = 2; }
        bool passed = completed && capture.exit_code == expected_exit && capture.errors.length == 0 && sh39_worker_frames(index, capture.output);
        sh39_retained_row(run, sh39_worker_case_name(index), command, capture, completed, passed, report);
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command); d_buffer_destroy(input);
        index = index + 1;
    }
    return sh39_worker_case_name(index) == "" && sh39_retained_finish(run, index, report);
}
