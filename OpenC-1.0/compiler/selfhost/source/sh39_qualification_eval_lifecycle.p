import system.file;
import system.memory;
import system.process;
import system.text;

unsafe void sh39_eval_lifecycle(ref Sh39RetainedRun run, ref Sh39ReferenceJson inputs, usize index, usize started, bool prepared, ref DBuffer report) {
    Sh39EvalLife fixture = sh39_eval_life(inputs, index);
    DBuffer argument = d_buffer_create(131072); DBuffer input = d_buffer_create(131072);
    sh39_eval_substitute(run, fixture.argument, argument); sh39_eval_substitute(run, fixture.input, input);
    if index == 8 { d_put(input, "1"); usize count = 0; while count < 65536 { d_put_byte(input, 32); count = count + 1; } d_put(input, "\n2\n:quit\n"); }
    bool ready = run.admitted && inputs.ok && prepared && argument.ok && input.ok;
    if index == 42 || index == 43 {
        text value = "import calc; io.print(calc.add(40,2));";
        if index == 43 { value = "i32 win_foundation_encode_runtime(){return 37;} io.print(win_foundation_encode_runtime());"; }
        status written = file.write_text(sh39_workflow_join(run.output, "module-execution/script.p"), value); ready = ready && written.ok;
    }
    text executable = run.compiler; text cwd = run.root;
    if index == 44 {
        cwd = sh39_workflow_join(run.output, "foreign"); status created = sh28_template_create_directory(cwd);
        executable = sh39_workflow_join(cwd, "openc.exe");
        ready = ready && created.ok && sh39_snapshot_file(run.compiler, executable, true) && sh39_hash_matches(executable, d_buffer_text(run.compiler_hash));
    }
    DBuffer command = d_buffer_create(262144);
    text verb = fixture.mode; if verb == "copy-eval" { verb = "eval"; }
    sh39_scripting_command(command, executable, verb);
    if argument.length != 0 { sh39_scripting_argument(command, d_buffer_text(argument)); }
    if index == 22 { d_put(command, " -- alpha beta"); }
    Sh39Capture capture = sh39_capture_create(4194304); usize timeout = 300000; if index == 44 { timeout = 30000; }
    bool observed = sh39_eval_observe(command, cwd, d_buffer_text(input), started, timeout, ready, capture);
    bool passed = observed;
    if fixture.nonzero_exit { passed = passed && capture.exit_code != 0; } else { passed = passed && capture.exit_code == fixture.exit_code; }
    if fixture.stdout_exact { passed = passed && d_buffer_text(capture.output) == fixture.expected; }
    if fixture.stderr_empty { passed = passed && capture.errors.length == 0; }
    if fixture.diagnostic != "" { passed = passed && native_contains(d_buffer_text(capture.errors), fixture.diagnostic); }
    if fixture.secondary != "" { passed = passed && native_contains(d_buffer_text(capture.errors), fixture.secondary); }
    if index == 44 { passed = passed && sh39_hash_matches(executable, d_buffer_text(run.compiler_hash)); }
    sh39_retained_row(run, fixture.name, command, capture, sh39_eval_completed(capture), passed, report);
    d_buffer_destroy(argument); d_buffer_destroy(input); d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
    if index == 44 { sh28_platform_release_text(cwd); sh28_platform_release_text(executable); }
}

unsafe void sh39_eval_piped(ref Sh39RetainedRun run, usize started, ref DBuffer report) {
    DBuffer command = d_buffer_create(32768); sh39_scripting_command(command, run.compiler, "repl");
    Sh39Capture capture = sh39_capture_create(4194304);
    bool observed = sh39_eval_observe(command, run.root, "i32 x = 1; io.println(\"once\");\nx = x + 1; x\n:type x + 2\n:vars\nx\n:quit\n", started, 300000, run.admitted, capture);
    bool passed = observed && capture.exit_code == 0 && d_buffer_text(capture.output) == "once\n2\ni32\nx : i32 = 2\n2\n";
    sh39_retained_row(run, "piped-repl-type-vars", command, capture, sh39_eval_completed(capture), passed, report);
    d_buffer_destroy(command); sh39_capture_destroy_owner(reinterpret(ptr byte, &capture));
}
