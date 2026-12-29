import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh39_capture_case(text mode, text input, usize timeout, usize limit, ref Sh39Capture result) {
    DBuffer command = d_buffer_create(text.byte_length(process.executable_path()) * 2 + 256);
    ptr byte owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(owner);
    native_put_quoted(command, process.executable_path());
    d_put(command, " tool capture-actor "); native_put_quoted(command, mode);
    if !command.ok || result.output.capacity != limit || result.errors.capacity != limit { return false; }
    return sh39_process_capture(d_buffer_text(command), process.current_directory(), input, timeout, result);
}

unsafe bool sh39_capture_observation(text name, bool passed, ref DBuffer report, ref usize count) {
    if count != 0 { d_put(report, ","); }
    d_put(report, "{\"name\":"); cli_json_text(report, name);
    d_put(report, ",\"passed\":");
    if passed { d_put(report, "true}"); } else { d_put(report, "false}"); }
    count = count + 1;
    return passed;
}

unsafe bool sh39_capture_unicode_environment() {
    DBuffer environment = d_buffer_create(8192); DBuffer command = d_buffer_create(32768);
    ptr byte environment_owner = reinterpret(ptr byte, &environment); scope d_buffer_destroy_owner(environment_owner);
    ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    bool prepared = sh39_migration_environment(process.current_directory(), environment);
    if !prepared || environment.length < 4 { return false; }
    environment.length = environment.length - 2;
    prepared = sh39_migration_environment_entry(environment, "ZZ_OPENC_CAPTURE_TEST", "世界🙂");
    d_put_byte(environment, 0); d_put_byte(environment, 0);
    native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor unicode-environment");
    Sh39Capture result = sh39_capture_create(8192);
    ptr byte result_owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(result_owner);
    return prepared && environment.ok && command.ok && sh39_capture_environment_valid(environment.data) &&
        sh39_process_capture_extended(d_buffer_text(command), process.current_directory(), "", 10000,
            268435456, 268435456, 67108864, false, environment.data, null, result) &&
        result.launched && result.guarded_before_execution && result.exit_observed && result.exit_code == 0 &&
        result.launch_error == 0 && d_buffer_text(result.output) == "世界🙂" && result.errors.length == 0;
}

unsafe bool sh39_capture_timeout_contracts(text compiler, text directory) {
    DBuffer command = d_buffer_create(32768); cli_workflow_command_start(command, compiler, "tool capture-actor echo");
    ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
    usize index = 0;
    while index < 4 {
        bool root_only = index == 1 || index == 2;
        usize timeout = 10800001;
        if index == 1 { timeout = 18000001; } if index == 2 { timeout = 0; } if index == 3 { timeout = 10800000; }
        Sh39Capture capture = sh39_capture_create(8192);
        bool ran = command.ok && sh39_process_capture_internal(d_buffer_text(command), directory, "qualification-launch-probe", timeout,
            268435456, 268435456, 67108864, root_only, capture);
        bool valid = !ran && !capture.launched && !capture.complete && !capture.guarded_before_execution;
        if index == 3 {
            valid = ran && sh39_gate_capture_ok(capture) && capture.exit_code == 0 && !capture.root_only_process_limit &&
                capture.private_limit == 268435456 && capture.job_private_limit == 268435456 && capture.working_set_limit == 67108864 &&
                d_buffer_text(capture.output) == "qualification-launch-probe" && capture.errors.length == 0;
        }
        sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
        if !valid { return false; } index = index + 1;
    }
    return true;
}

unsafe i32 sh39_capture_check() {
    if process.argument_count() != 2 { return 64; }
    DBuffer report = d_buffer_create(4096);
    ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.process-tests.v1\",\"scope\":\"component-not-qualification\",\"cases\":[");
    usize count = 0; bool passed = true;
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("streams", "", 10000, 8192, result);
        passed = sh39_capture_observation("separate-streams-and-exit", complete && result.guarded_before_execution &&
            result.ticks_per_second > 0 && result.elapsed_ticks > 0 &&
            result.exit_code == 42 && d_buffer_text(result.output) == "standard output\n" &&
            d_buffer_text(result.errors) == "standard error\n", report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        text input = "Unicode: 世界\nNUL:\0:end\r\n";
        bool complete = sh39_capture_case("echo", input, 10000, 8192, result);
        passed = sh39_capture_observation("binary-unicode-stdin", complete && result.exit_code == 0 &&
            d_buffer_text(result.output) == input && result.errors.length == 0 && sh39_capture_unicode_environment(), report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(65536);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("directory", "", 10000, 65536, result);
        passed = sh39_capture_observation("working-directory", complete && result.exit_code == 0 &&
            d_buffer_text(result.output) == process.current_directory(), report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("sleep", "", 100, 8192, result);
        passed = sh39_capture_observation("timeout-job-cleanup", !complete && result.launched && result.guarded_before_execution &&
            result.timed_out && result.elapsed_ms >= 100 && result.elapsed_ms < 5000, report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(1024);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("flood", "", 10000, 1024, result);
        passed = sh39_capture_observation("bounded-output", !complete && result.launched && result.output_exceeded &&
            result.output.length <= 1024, report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("memory", "", 10000, 8192, result);
        passed = sh39_capture_observation("working-set-limit", !complete && result.launched && result.memory_exceeded, report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_process_capture("\"Z:\\openc-does-not-exist-298634.exe\"", "", "", 1000, result);
        passed = sh39_capture_observation("failed-launch", !complete && !result.launched && result.launch_error != 0, report, count) && passed;
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_process_capture("invalid", "directory\0suffix", "", 1000, result);
        passed = sh39_capture_observation("reject-nul-directory", !complete && !result.launched, report, count) && passed;
    }
    usize budget_index = 0;
    usize[4] private_budgets = {8388607, 536870913, 268435456, 268435456};
    usize[4] working_budgets = {67108864, 67108864, 8388607, 536870913};
    text[4] budget_names = {"reject-small-private-budget", "reject-large-private-budget", "reject-small-working-budget", "reject-large-working-budget"};
    while budget_index < 4 {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_process_capture_budget("not-an-application", "", "", 1000, private_budgets[budget_index], working_budgets[budget_index], result);
        passed = sh39_capture_observation(budget_names[budget_index], !complete && !result.launched &&
            !result.guarded_before_execution && !result.exit_observed, report, count) && passed;
        budget_index = budget_index + 1;
    }
    budget_index = 0;
    usize[2] job_budgets = {268435455, 1073741825}; text[2] job_names = {"reject-job-below-process-budget", "reject-excessive-job-budget"};
    while budget_index < 2 {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_process_capture_scoped("not-an-application", "", "", 1000, 268435456, job_budgets[budget_index], 67108864, result);
        passed = sh39_capture_observation(job_names[budget_index], !complete && !result.launched && !result.guarded_before_execution, report, count) && passed;
        budget_index = budget_index + 1;
    }
    {
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor memory");
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = command.ok && sh39_process_capture_budget(d_buffer_text(command), "", "", 5000, 536870912, 536870912, result);
        passed = sh39_capture_observation("explicit-corpus-budget", complete && result.guarded_before_execution && result.exit_code == 0 &&
            !result.memory_exceeded && result.private_limit == 536870912 && result.working_set_limit == 536870912 &&
            result.peak_working_set > 67108864, report, count) && passed;
        d_buffer_destroy(command);
    }
    {
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = sh39_capture_case("memory", "", 10000, 8192, result);
        passed = sh39_capture_observation("default-budget-remains-strict", !complete && result.launched && result.memory_exceeded &&
            result.private_limit == 268435456 && result.working_set_limit == 67108864, report, count) && passed;
    }
    {
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor child-memory");
        ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), "", "", 10000, 16777216, 134217728, 67108864, result);
        passed = sh39_capture_observation("orchestrator-does-not-inherit-root-private-cap", complete && result.exit_observed && result.exit_code == 0 &&
            result.root_only_process_limit && result.guarded_before_execution && result.peak_private <= 16777216 &&
            result.peak_job_private > 67108864 && result.peak_job_private <= 134217728, report, count) && passed;
    }
    {
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor child-memory");
        ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = command.ok && sh39_process_capture_scoped(d_buffer_text(command), "", "", 10000, 16777216, 134217728, 67108864, result);
        passed = sh39_capture_observation("scoped-private-cap-still-inherited", complete && result.exit_observed && result.exit_code != 0 &&
            !result.root_only_process_limit && result.guarded_before_execution, report, count) && passed;
    }
    {
        DBuffer command = d_buffer_create(32768); native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor memory");
        ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(owner);
        bool complete = command.ok && sh39_process_capture_orchestrator(d_buffer_text(command), "", "", 5000, 16777216, 134217728, 67108864, result);
        passed = sh39_capture_observation("orchestrator-root-private-still-enforced", !complete && result.launched && result.memory_exceeded &&
            result.root_only_process_limit && result.guarded_before_execution && result.peak_private > 16777216, report, count) && passed;
    }
    {
        DBuffer proof = d_buffer_create(16384);
        bool launched = sh39_workflow_launch_contract(process.executable_path(), process.current_directory(), proof);
        d_buffer_destroy(proof);
        passed = sh39_capture_observation("workflow-timeout-admission-and-real-enclosing-launch", launched, report, count) && passed;
    }
    d_put(report, "],\"passed\":");
    if passed { d_put(report, "true}\n"); } else { d_put(report, "false}\n"); }
    if !report.ok { return 1; }
    io.print(d_buffer_text(report));
    if passed { return 0; }
    return 1;
}

unsafe i32 sh39_profile_eval_command() {
    if process.argument_count() != 3 { return 64; }
    usize started = process.monotonic_milliseconds();
    Sh28Session session = sh28_session_create();
    usize created = process.monotonic_milliseconds();
    bool compiled = sh28_session_compile(session, process.argument(2), true);
    usize checked = process.monotonic_milliseconds();
    bool executed = false;
    if compiled { executed = sh28_session_execute(session); }
    usize finished = process.monotonic_milliseconds();
    sh28_session_destroy(session);
    usize destroyed = process.monotonic_milliseconds();
    DBuffer report = d_buffer_create(1024);
    d_put(report, "{\"create_ms\":"); d_put_usize(report, created - started);
    d_put(report, ",\"compile_ms\":"); d_put_usize(report, checked - created);
    d_put(report, ",\"execute_ms\":"); d_put_usize(report, finished - checked);
    d_put(report, ",\"destroy_ms\":"); d_put_usize(report, destroyed - finished);
    d_put(report, ",\"executed\":"); native_put_bool(report, executed); d_put(report, "}\n");
    if report.ok { io.print(d_buffer_text(report)); }
    bool passed = report.ok && executed;
    d_buffer_destroy(report);
    if passed { return 0; }
    return 1;
}
