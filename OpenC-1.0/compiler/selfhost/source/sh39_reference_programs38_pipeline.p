import system.memory;
import system.process;
import system.text;

text sh39_programs38_pipeline_child() {
    return "import system.file;\nimport system.io;\nimport system.memory;\nimport system.process;\nimport system.text;\nimport system.utility;\ni32 main() {\n    text mode = process.argument(0);\n    if mode == \"produce\" || mode == \"produce9\" || mode == \"stream\" {\n        Bytes bytes; status encoded = text.encode_utf8(\"pipeline 世界🙂\\n\", out bytes); if !encoded.ok { return 11; } scope memory.bytes_destroy(bytes);\n        status written = io.write_chunk(bytes, bytes.length, false); if !written.ok { return 12; }\n        io.error(\"producer-error\\n\");\n        if mode == \"stream\" {\n            while true {\n                DirectoryEntry entry; status exists = file.info(process.argument(1), out entry); if exists.ok { break; }\n                status slept = utility.sleep(10); if !slept.ok { return 13; }\n            }\n        }\n        if mode == \"produce9\" { return 9; } return 0;\n    }\n    Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 14; } scope memory.bytes_destroy(buffer);\n    while true {\n        usize received; status read = io.read_chunk(buffer, out received); if !read.ok { return 15; } if received == 0 { break; }\n        status written = io.write_chunk(buffer, received, false); if !written.ok { return 16; }\n    }\n    io.error(\"consumer-error\\n\");\n    if mode == \"consume6\" { return 6; } return 0;\n}\n";
}

unsafe bool sh39_programs38_pipeline_streams(ref DBuffer diagnostic) {
    text value = d_buffer_text(diagnostic);
    return diagnostic.ok && (value == "consumer-error\nproducer-error\n" || value == "producer-error\nconsumer-error\n");
}

unsafe bool sh39_programs38_pipeline_live(ref Sh39Programs38Suite suite, text program, bool helper) {
    text name = "consumer-output-before-producer-exit"; text id = text.concat("SH38_TASK_PIPELINE:", name);
    text directory = sh39_programs38_case_directory(suite, 3, name); text release = sh39_reference_path(directory, "release.txt"); text expected = "pipeline 世界🙂\n";
    DBuffer arguments = d_buffer_create(32768); sh39_gate_arg(arguments, program); sh39_gate_arg(arguments, "stream"); sh39_gate_arg(arguments, release);
    sh39_gate_arg(arguments, "--"); sh39_gate_arg(arguments, program); sh39_gate_arg(arguments, "consume");
    text command = sh39_programs38_command(suite, 3, d_buffer_text(arguments)); Sh39Programs38Host host = sh39_programs38_host_create();
    bool started = helper && suite.prepared[3] && sh39_programs38_host_start(command, directory, 90000, false, host);
    bool good = started; bool live = false; usize began = process.monotonic_milliseconds();
    while good && !live && !host.child.observed && process.monotonic_milliseconds() - began < 60000 {
        good = sh39_programs38_host_step(host); live = sh39_gate_text_equal(host.child.output, expected);
        if good && !live { sh39_capture_sleep(1); }
    }
    live = live && good && !host.child.observed && sh39_links_attributes(release) == 4294967295;
    bool released = false; if live { released = sh39_gate_write(release, "continue"); }
    bool waited = good && released; began = process.monotonic_milliseconds();
    while waited && !sh39_network_child_finished(host.child) && process.monotonic_milliseconds() - began < 20000 {
        waited = sh39_programs38_host_step(host); if waited { sh39_capture_sleep(1); }
    }
    waited = waited && sh39_network_child_finished(host.child);
    bool recorded = sh39_programs38_record(suite.gate, id, command, directory, host, 0, false);
    bool streams = sh39_gate_text_equal(host.child.output, expected) && sh39_programs38_pipeline_streams(host.child.errors);
    bool proof = sh39_gate_row_begin(suite.gate, text.concat(id, ":consumer-output-before-producer-release"), live);
    d_put(suite.gate.rows, ",\"consumer_output_before_producer_release\":"); native_put_bool(suite.gate.rows, live); d_put(suite.gate.rows, "}");
    bool passed = sh39_gate_case(suite.gate, id, started && good && live && released && waited && recorded && streams && proof);
    sh39_programs38_host_close(reinterpret(ptr byte, &host)); d_buffer_destroy(arguments); return passed;
}

unsafe bool sh39_programs38_pipeline(ref Sh39Programs38Suite suite) {
    text directory = sh39_programs38_case_directory(suite, 3, "usage");
    bool ok = sh39_programs38_run(suite, 3, "usage", directory, "", "", "", 2, false, "", "usage: task-pipeline PRODUCER [ARG ...] -- CONSUMER [ARG ...]\n", 0);
    text invocation = ""; bool helper = sh39_programs38_prepare(suite, "pipeline-child", sh39_programs38_pipeline_child(), false, invocation);
    sh39_programs38_effect(suite, 3, "pipeline-child:required-native-preparation", helper);
    text program = sh39_reference_path(sh39_reference_path(suite.gate.output, "pipeline-child"), "program.exe");
    usize scenario = 0;
    while scenario < 5 {
        text name = "streamed-payload"; text producer = "produce"; text consumer = "consume"; i32 code = 0; usize stderr_mode = 2;
        text expected = "pipeline 世界🙂\n"; text diagnostic = "";
        if scenario == 1 { name = "producer-exit"; producer = "produce9"; code = 9; }
        if scenario == 2 { name = "consumer-exit-precedence"; producer = "produce9"; consumer = "consume6"; code = 6; }
        if scenario == 3 { name = "missing-producer"; code = 3; expected = ""; diagnostic = "Could not run or forward pipeline\n"; stderr_mode = 0; }
        if scenario == 4 { name = "missing-consumer"; producer = "stream"; code = 3; expected = ""; diagnostic = "Could not run or forward pipeline\n"; stderr_mode = 0; }
        directory = sh39_programs38_case_directory(suite, 3, name); DBuffer arguments = d_buffer_create(32768);
        text producer_program = program; if scenario == 3 { producer_program = sh39_reference_path(directory, "missing.exe"); }
        sh39_gate_arg(arguments, producer_program);
        if scenario != 3 { sh39_gate_arg(arguments, producer); }
        if scenario == 4 { sh39_gate_arg(arguments, sh39_reference_path(directory, "never-release")); }
        sh39_gate_arg(arguments, "--"); text consumer_program = program; if scenario == 4 { consumer_program = sh39_reference_path(directory, "missing.exe"); }
        sh39_gate_arg(arguments, consumer_program); if scenario != 4 { sh39_gate_arg(arguments, consumer); }
        bool ran = sh39_programs38_run(suite, 3, name, directory, d_buffer_text(arguments), "", "", code, false, expected, diagnostic, stderr_mode);
        bool prepared = sh39_programs38_effect(suite, 3, text.concat(name, ":helper-prepared"), helper);
        ok = ran && prepared && ok; d_buffer_destroy(arguments); scenario = scenario + 1;
    }
    bool live = sh39_programs38_pipeline_live(suite, program, helper); return live && ok;
}
