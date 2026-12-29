import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_eval_observe(ref DBuffer command, text cwd, text input, usize started, usize maximum, bool admitted, ref Sh39Capture capture) {
    usize elapsed = process.monotonic_milliseconds() - started;
    if !admitted || elapsed >= 1200000 { return false; }
    usize remaining = 1200000 - elapsed; if remaining > maximum { remaining = maximum; }
    return sh39_retained_observe(command, cwd, input, remaining, capture);
}

bool sh39_eval_completed(ref Sh39Capture capture) {
    return capture.launched && capture.complete && capture.exit_observed && capture.guarded_before_execution &&
        !capture.timed_out && !capture.memory_exceeded && !capture.output_exceeded;
}

unsafe void sh39_eval_extra(ref DBuffer report, text role, ref DBuffer command, ref Sh39Capture capture) {
    d_put(report, "{\"role\":"); cli_json_text(report, role); d_put(report, ",\"command\":"); cli_json_text(report, d_buffer_text(command));
    d_put(report, ",\"measurement\":"); if capture.launched { sh39_capture_report(report, capture); } else { d_put(report, "null"); } d_put(report, "}");
}

unsafe void sh39_eval_basic(ref Sh39RetainedRun run, usize index, usize started, ref DBuffer report) {
    text[5] names = {"expression-add", "expression-precedence", "expression-short-circuit", "expression-text-equality", "persistent-no-replay-failed-cell"};
    text[4] expressions = {"1 + 2", "(8 * 7) - 2", "false && (1 / 0 == 0)", "\"hello\" == \"hello\""};
    text[5] expected = {"3\n", "54\n", "false\n", "true\n", "once\n2\n2\n"};
    DBuffer command = d_buffer_create(32768); Sh39Capture capture = sh39_capture_create(4194304); text input = "";
    if index < 4 { sh39_scripting_command(command, run.compiler, "eval"); sh39_scripting_argument(command, expressions[index]); }
    else {
        sh39_scripting_command(command, run.compiler, "repl");
        input = "i32 counter=1; io.println(\"once\");\ncounter=counter+1; counter\ni32 broken=true;\ncounter\n:quit\n";
    }
    bool observed = sh39_eval_observe(command, run.root, input, started, 300000, run.admitted, capture);
    bool passed = observed && capture.exit_code == 0 && d_buffer_text(capture.output) == expected[index];
    if index == 4 {
        text errors = d_buffer_text(capture.errors); usize cursor = 0; usize count = 0;
        while cursor < text.byte_length(errors) { if starts_with_ascii(errors, cursor, "error[SH28-CHECK]") { count = count + 1; } cursor = cursor + 1; }
        passed = passed && count == 1;
    }
    sh39_retained_row(run, names[index], command, capture, sh39_eval_completed(capture), passed, report);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &capture)); d_buffer_destroy(command);
}

unsafe void sh39_eval_differential(ref Sh39RetainedRun run, ref Sh39ReferenceJson inputs, usize index, usize started, ref DBuffer report) {
    Sh39EvalVector vector = sh39_eval_vector(inputs, index);
    text directory = sh39_workflow_join(run.output, vector.name); status created = sh28_template_create_directory(directory);
    DBuffer program = d_buffer_create(131072); DBuffer cell = d_buffer_create(131072); sh39_eval_vector_sources(vector, program, cell);
    text source = sh39_workflow_join(directory, "main.p"); text executable = sh39_workflow_join(directory, "native.exe");
    bool prepared = run.admitted && inputs.ok && created.ok && program.ok && cell.ok && sh39_write_new(source, d_buffer_text(program)) && sh39_eval_public_project(run.root, directory, vector.name);
    DBuffer source_hash = d_buffer_create(65); if program.ok { winmd_sha256_hex(program.data, program.length, source_hash); }
    DBuffer build = d_buffer_create(32768); DBuffer evaluation = d_buffer_create(262144); DBuffer native_command = d_buffer_create(32768);
    cli_workflow_command_start(build, run.compiler, "build");
    cli_workflow_command_named_argument(build, "--project=", sh39_workflow_join(directory, "openc.project.json"));
    cli_workflow_command_named_argument(build, "--output=", executable); d_put(build, " --no-cache");
    Sh39Capture compiled = sh39_capture_create(4194304); Sh39Capture evaluated = sh39_capture_create(4194304); Sh39Capture executed = sh39_capture_create(4194304);
    bool built = sh39_eval_observe(build, run.root, "", started, 300000, prepared, compiled) && compiled.exit_code == 0;
    sh39_scripting_command(evaluation, run.compiler, "eval"); sh39_scripting_argument(evaluation, d_buffer_text(cell));
    bool checked = sh39_eval_observe(evaluation, run.root, "", started, 300000, prepared, evaluated);
    DBuffer native_hash = d_buffer_create(65); bool image_bound = false; if built { image_bound = cli_workflow_sha256(executable, native_hash); }
    sh39_scripting_command(native_command, executable, "");
    bool ran = sh39_eval_observe(native_command, run.root, "", started, 300000, built && image_bound, executed);
    bool passed = built && checked && ran && d_buffer_text(executed.output) == d_buffer_text(evaluated.output) &&
        (!vector.expected_present || d_buffer_text(executed.output) == vector.expected);
    if vector.checked_failure {
        passed = passed && executed.exit_code != 0 && evaluated.exit_code == 1 && native_contains(d_buffer_text(executed.errors), "OpenC checked failure") &&
            native_contains(d_buffer_text(evaluated.errors), "SH28-RUNTIME");
    } else { passed = passed && executed.exit_code == 0 && evaluated.exit_code == 0; }
    bool immutable = prepared && sh39_hash_matches(source, d_buffer_text(source_hash)) && image_bound && sh39_hash_matches(executable, d_buffer_text(native_hash));
    DBuffer extra = d_buffer_create(16777216); d_put(extra, "["); sh39_eval_extra(extra, "native-build", build, compiled); d_put(extra, ","); sh39_eval_extra(extra, "native-run", native_command, executed);
    d_put(extra, ",{\"role\":\"differential-bindings\",\"source_sha256\":"); cli_json_text(extra, d_buffer_text(source_hash));
    d_put(extra, ",\"native_sha256\":"); cli_json_text(extra, d_buffer_text(native_hash)); d_put(extra, ",\"inputs_and_program_unchanged\":"); native_put_bool(extra, immutable);
    d_put(extra, ",\"expected_present\":"); native_put_bool(extra, vector.expected_present); d_put(extra, ",\"expected_stdout\":");
    if vector.expected_present { cli_json_text(extra, vector.expected); } else { d_put(extra, "null"); } d_put(extra, "}]");
    sh39_retained_row_extra(run, vector.name, evaluation, evaluated, sh39_eval_completed(compiled) && sh39_eval_completed(evaluated) && sh39_eval_completed(executed),
        passed && immutable && extra.ok, d_buffer_text(extra), report);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &compiled)); sh39_capture_destroy_owner(reinterpret(ptr byte, &evaluated)); sh39_capture_destroy_owner(reinterpret(ptr byte, &executed));
    d_buffer_destroy(program); d_buffer_destroy(cell); d_buffer_destroy(build); d_buffer_destroy(evaluation); d_buffer_destroy(native_command);
    d_buffer_destroy(source_hash); d_buffer_destroy(native_hash); d_buffer_destroy(extra);
    sh28_platform_release_text(directory); sh28_platform_release_text(source); sh28_platform_release_text(executable);
}

unsafe bool sh39_evaluator_gate(text compiler, text root, text output, ref DBuffer report) {
    usize started = process.monotonic_milliseconds();
    Sh39RetainedRun run = sh39_retained_begin(compiler, root, output, "evaluator", "compiler/selfhost/verify_sh28_eval.py",
        "c710eeb41d19de8b9e960d87e4de291a8310279c60f855193ab85356b1526671", 144, report);
    ptr byte run_owner = reinterpret(ptr byte, &run); scope sh39_retained_destroy_owner(run_owner);
    run.admitted = run.admitted && sh39_hash_matches(sh39_workflow_join(root, "compiler/selfhost/test_sh28_eval.py"), sh39_eval_vector_authority_hash()) &&
        sh39_eval_vector_count() == 92 && sh39_eval_life_count() == 45;
    Sh39ReferenceJson inputs = sh39_eval_fixture_inputs(root); run.admitted = run.admitted && inputs.ok;
    bool prepared = false; if run.admitted { prepared = sh39_eval_prepare(run); }
    usize index = 0; while index < 5 { sh39_eval_basic(run, index, started, report); index = index + 1; }
    index = 0; while index < 92 { sh39_eval_differential(run, inputs, index, started, report); index = index + 1; }
    index = 0; while index < 45 { sh39_eval_lifecycle(run, inputs, index, started, prepared, report); index = index + 1; }
    sh39_eval_piped(run, started, report);
    Sh39Capture artifact = sh39_capture_create(1); DBuffer command = d_buffer_create(1);
    bool unchanged = run.admitted && sh39_hash_matches(compiler, d_buffer_text(run.compiler_hash));
    sh39_retained_row(run, "compiler-artifact-unchanged", command, artifact, unchanged, unchanged, report);
    d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &artifact));
    run.admitted = run.admitted && inputs.ok; sh39_jdestroy(inputs);
    return sh39_retained_finish(run, 144, report);
}
