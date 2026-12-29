import system.text;

unsafe bool sh39_core_statement_gate(text compiler, text root, text output, ref DBuffer report) {
    return sh39_core_statement_snapshot_gate(compiler, root, output, sh39_library_join(root, "compiler/selfhost/openc.project.json"), report);
}

unsafe bool sh39_core_statement_snapshot_gate(text compiler, text root, text output, text source_project, ref DBuffer report) {
    Sh39CoreRun run = sh39_core_begin(compiler, root, output, "compiler/selfhost/verify_sh27_statement_handoff.py", "9e92a16827b9c1f1f2840c49acbfe5f77ab92b95b3206652867a171006b762cc", "sh39_core_gates_handoff.p"); ptr byte owner = reinterpret(ptr byte, &run); scope sh39_core_destroy(owner);
    text fixture_relative = "tests/sh39/core-gates/statement-handoff-current.p"; text fixture = sh39_library_join(root, fixture_relative);
    bool fixture_bound = sh39_library_hash(sh39_library_join(root, "tests/sh27_statement_handoff/probe.p"), "7239b4ba0de8b8785bb206fb507d987e2868e24163bfb891e22b5cb34414d77a") && sh39_library_hash(fixture, "804377f7918ce9d678371c4e2dde3736b965ebb3c0252657c6222aa53e3121f6") && sh39_platform_bind(root, "tests/sh27_statement_handoff/probe.p", run.bindings) && sh39_platform_bind(root, fixture_relative, run.bindings);
    text directory = sh39_library_join(output, "source-snapshot"); bool prepared = run.disk && fixture_bound && sh39_core_snapshot_from(root, source_project, directory, "statement", fixture, run);
    sh39_platform_check(run.checks, "complete_current_contract_fixture_and_source_snapshot", prepared);
    text project = sh39_library_join(directory, "openc.project.json"); text[2] modes = {"1", "auto"}; usize mode = 0; bool all = prepared; text first = "";
    while mode < 2 {
        text binary = sh39_library_join(output, text.concat(modes[mode], ".exe")); if mode == 0 { first = binary; }
        Sh39Capture build = sh39_capture_create(2097152); Sh39Capture execution = sh39_capture_create(4096);
        bool built = false; if prepared { built = sh39_core_artifact(compiler, project, binary, modes[mode], "exe", "", root, 180000, 536870912, 268435456, build, run.observations) && build.exit_code == 0; }
        bool executed = false; if built { executed = sh39_core_execute(binary, output, 10000, 67108864, 33554432, 4096, execution, run.observations); }
        bool passed = built && executed && execution.exit_code == 0 && d_buffer_text(execution.output) == "statement-handoff-ok\n" && execution.errors.length == 0;
        sh39_platform_check(run.checks, text.concat("current_contract_all_internal_assertions_mode_", modes[mode]), passed); all = passed && all;
        if mode == 1 { sh39_platform_check(run.checks, "serial_adaptive_bytes_exact", sh39_platform_equal_files(first, binary, 33554432)); }
        if built { sh39_library_hash_input(binary, 33554432, run.bindings); } sh39_capture_destroy_owner(reinterpret(ptr byte, &build)); sh39_capture_destroy_owner(reinterpret(ptr byte, &execution)); mode = mode + 1;
    }
    sh39_platform_check(run.checks, "all_builds_and_internal_oracles_pass", all); return sh39_core_finish(run, "statement-handoff", report);
}
