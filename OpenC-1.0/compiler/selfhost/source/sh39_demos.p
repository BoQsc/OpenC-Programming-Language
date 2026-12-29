import system.io;
import system.process;
import system.text;

text sh39_demo_expected(usize index) {
    text[6] expected = {"Hello, OpenC!\nWelcome to the OpenC programming language.\nThis is a demo of the Hosted I/O system.\n", "42 + 10 = 52\n42 - 10 = 32\n42 * 10 = 420\n42 / 10 = 4\n42 % 10 = 2\n", "Rectangle area: 5000\nColor code for green: 65280\nColor code for red: 16711680\n", "String handling demo\n-------------------\nPrinting multiple values: 1, 2, 3\nNewlines are supported\nvia io.println.\n", "Ownership and resource demo\nfile_open: opened descriptor 7\nFile descriptor in use: 7\nfile_close: closed descriptor 7\n", "Initial value: 0\nAfter unsafe write: 42\n"};
    if index >= 6 { return ""; } return expected[index];
}

unsafe bool sh39_demos_gate(text compiler, text root, text output, bool check_only, ref DBuffer report) {
    Sh39ReferenceGate gate = sh39_gate_create(compiler, root, output, "native-demos", false);
    sh39_gate_bind(gate, "compiler/selfhost/source/sh39_demos.p"); sh39_gate_bind(gate, "demos/run_all.py");
    sh39_gate_assert(gate, "original-six-demo-output-authority-unchanged", sh39_library_hash(sh39_reference_path(root, "demos/run_all.py"), "444671e9a01ef5a392997705fa24e0cba468407054a0914cfb204517ae00a0c7"));
    text[6] names = {"hello", "calculator", "types", "strings", "ownership", "unsafe"}; usize index = 0;
    while index < 6 {
        text relative = text.concat("demos/", names[index]); text project = text.concat(relative, "/openc.project.json");
        sh39_gate_bind(gate, project); sh39_gate_bind(gate, text.concat(relative, "/main.p"));
        usize mode = 0; usize count = 2; if check_only { count = 1; }
        while mode < count {
            DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler);
            text operation = "check"; if mode == 1 { operation = "run"; } d_put_byte(command, 32); d_put(command, operation);
            sh39_gate_named(command, "--project=", sh39_reference_path(root, project));
            DBuffer stdout = d_buffer_create(4194304); DBuffer stderr = d_buffer_create(4194304);
            text id = text.concat(names[index], text.concat("-", operation));
            bool ran = sh39_gate_run(gate, text.concat(id, "-command"), command, root, "", 0, 30000, stdout, stderr);
            text expected = "OpenC check: PASS\n"; if mode == 1 { expected = sh39_demo_expected(index); }
            sh39_gate_case(gate, id, ran && d_buffer_text(stdout) == expected && stderr.length == 0);
            d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr); mode = mode + 1;
        }
        index = index + 1;
    }
    usize required = 12; if check_only { required = 6; }
    bool passed = sh39_gate_finish(gate, required, report); sh39_gate_destroy(gate); return passed;
}

unsafe i32 sh39_demos_command() {
    usize count = process.argument_count(); bool check_only = count == 5 && process.argument(4) == "--check-only";
    if count != 4 && !check_only { io.error("usage: openc tool demos ROOT FRESH_OUTPUT [--check-only]\n"); return 64; }
    text root = sh39_workflow_absolute(process.argument(2)); text output = sh39_workflow_absolute(process.argument(3));
    if root == "" || output == "" { return 64; } scope sh28_platform_release_text(root); scope sh28_platform_release_text(output);
    DBuffer report = d_buffer_create(8388608); bool passed = sh39_demos_gate(process.executable_path(), root, output, check_only, report); d_buffer_destroy(report);
    if passed { io.println("native demos: PASS"); return 0; } return 1;
}
