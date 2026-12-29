import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 mi_offline_command() {
    text operation = ""; text request_path = ""; text output = ""; usize index = 2;
    while index < process.argument_count() {
        text argument = process.argument(index);
        if cli_has_prefix(argument, "--operation=") && operation == "" { operation = cli_remove_prefix(argument, "--operation="); }
        else if cli_has_prefix(argument, "--request=") && request_path == "" { request_path = cli_remove_prefix(argument, "--request="); }
        else if cli_has_prefix(argument, "--output=") && output == "" { output = cli_remove_prefix(argument, "--output="); }
        else { return 64; } index = index + 1;
    }
    if (operation != "create" && operation != "verify" && operation != "remove") || request_path == "" || output == "" { return 64; }
    bool fresh = sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    if !fresh && operation != "remove" { io.error("offline-rule requires a fresh owned output directory\n"); return 1; }
    DBuffer source = d_buffer_create(32768);
    if request_path == "-" {
        text line; status input = sh28_platform_read_pipe_line(out line); source.ok = input.ok;
        if input.ok {
            source.ok = text.byte_length(line) <= 32768;
            if source.ok { d_put(source, line); } sh28_platform_release_text(line);
        }
    } else { d_buffer_destroy(source); source = sh39_gate_read(request_path, 32768); }
    bool loaded = source.ok; Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source)); d_buffer_destroy(source);
    MiOfflineRequest request = MiOfflineRequest{name = sh39_jget(document, 0, "rule_name"), program = sh39_jget(document, 0, "program"),
        directory = sh39_jget(document, 0, "owned_directory"), digest = sh39_jget(document, 0, "sha256")};
    bool valid = loaded && document.ok && sh39_jcount(document, 0) == 4;
    MiOfflineEngine engine = mi_engine_new(request); ptr byte owner = reinterpret(ptr byte, &engine);
    text response = ""; if fresh { response = sh39_workflow_join(output, "report.json"); }
    engine.response_path = response; engine.operation = operation;
    bool started = fresh && mi_engine_save(engine, false, false); bool passed = false;
    if !valid { mi_engine_fail(engine, "offline request requires exactly rule_name, program, owned_directory and sha256 strings"); }
    else if started || operation == "remove" { passed = mi_engine_run(engine, operation); }
    bool written = fresh && mi_engine_save(engine, true, passed);
    if fresh {
        DBuffer report = sh39_gate_read(response, 2097152); if report.ok { io.print(d_buffer_text(report)); }
        d_buffer_destroy(report); sh28_platform_release_text(response);
    } else if valid {
        io.error("cleanup attempted without a fresh journal; no passing evidence claimed\n");
        if engine.error.length != 0 { io.error(d_buffer_text(engine.error)); io.error("\n"); }
    }
    mi_engine_destroy(owner); sh39_jdestroy(document);
    if passed && written && started { return 0; } return 1;
}
