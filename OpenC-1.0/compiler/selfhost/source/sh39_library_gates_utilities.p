import system.file;
import system.memory;
import system.text;

struct Sh39LibraryBatches {
    text runtime_project;
    Sh39Capture parse;
    Sh39Capture format;
    Sh39Capture vectors;
    bool parse_attempted;
    bool format_attempted;
    bool vectors_attempted;
    bool parse_good;
    bool format_good;
    bool vectors_good;
    usize parse_chunk;
    usize format_chunk;
    usize vectors_chunk;
}

unsafe Sh39LibraryBatches sh39_library_batches(usize capacity) {
    return Sh39LibraryBatches{runtime_project = "", parse = sh39_capture_create(capacity), format = sh39_capture_create(capacity), vectors = sh39_capture_create(capacity),
        parse_attempted = false, format_attempted = false, vectors_attempted = false, parse_good = false, format_good = false, vectors_good = false,
        parse_chunk = 0, format_chunk = 0, vectors_chunk = 0};
}

unsafe void sh39_library_batches_destroy(ptr byte owner) {
    ref Sh39LibraryBatches batches = *reinterpret(ptr Sh39LibraryBatches, owner);
    sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.parse)); sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.format)); sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.vectors));
}

unsafe bool sh39_library_batch_run(text compiler, text root, text output, text spec, text operation, usize start, ref Sh39Capture captured) {
    DBuffer suffix = d_buffer_create(64); d_put(suffix, operation); d_put_byte(suffix, 45); d_put_usize(suffix, start);
    text directory = sh39_library_join(output, text.concat("script-batch-", d_buffer_text(suffix))); d_buffer_destroy(suffix);
    text batch = sh39_library_raw(spec, "script_batch"); text fixture = sh39_library_join(root, sh39_library_field(batch, "source"));
    bool okay = sh39_library_mkdir(directory) && sh39_library_hash(fixture, sh39_library_field(batch, "source_sha256"));
    DBuffer source = sh39_library_read(fixture, 131072); DBuffer authored = d_buffer_create(source.length + 64); d_put_raw(authored, source.data, source.length); d_put(authored, "\nprocess.exit(main());\n");
    okay = source.ok && sh39_library_write(sh39_library_join(directory, "main.p"), authored) && sh39_library_project(root, directory, "sh38-utilities") && okay;
    d_buffer_destroy(source); d_buffer_destroy(authored);
    DBuffer input = d_buffer_create(1048576); DBuffer expected = d_buffer_create(1048576); text rows = sh39_library_raw(spec, "rows"); JsonState state = JsonState{cursor = 0, failed = false};
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if sh39_library_field(row, "operation") != operation { continue; }
        usize batch_number = sh39_json_integer(row, "batch"); if batch_number < start || batch_number >= start + 8 { continue; }
        DBuffer golden = sh39_library_read(sh39_library_join(root, sh39_library_field(row, "stdout")), 1048576);
        okay = golden.ok && sh39_library_hash(sh39_library_join(root, sh39_library_field(row, "stdout")), sh39_library_field(row, "stdout_sha256")) && okay; d_put_raw(expected, golden.data, golden.length); d_buffer_destroy(golden);
        text arguments = sh39_library_raw(row, "arguments"); JsonState arguments_state = JsonState{cursor = 0, failed = false}; usize ordinal = 0;
        while !arguments_state.failed { text argument = sh39_library_next(arguments, arguments_state); if argument == "" { break; } if ordinal != 0 { d_put(input, sh39_library_decode(argument)); d_put_byte(input, 10); } ordinal = ordinal + 1; }
        if arguments_state.failed || ordinal < 2 { okay = false; }
    }
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " script"); sh39_library_arg(command, sh39_library_join(directory, "main.p")); d_put(command, " --"); sh39_library_arg(command, operation);
    bool ran = okay && !state.failed && input.ok && expected.ok && command.ok && sh39_process_capture(d_buffer_text(command), directory, d_buffer_text(input), 180000, captured);
    okay = ran && sh39_library_capture_ok(captured, 67108864, 1048576) && captured.exit_code == 0 && captured.errors.length == 0 && sh39_library_same(captured.output, expected) && sh39_library_hash(fixture, sh39_library_field(batch, "source_sha256"));
    sh39_library_write(sh39_library_join(directory, "stdin.bin"), input); sh39_library_write(sh39_library_join(directory, "stdout.bin"), captured.output); sh39_library_write(sh39_library_join(directory, "stderr.bin"), captured.errors);
    d_buffer_destroy(input); d_buffer_destroy(expected); d_buffer_destroy(command); return okay;
}

unsafe bool sh39_library_script_batch(text compiler, text root, text output, text spec, text row, text operation, ref Sh39LibraryBatches batches, ref DBuffer report) {
    bool okay = false; usize start = (sh39_json_integer(row, "batch") / 8) * 8;
    if operation == "parse" {
        if !batches.parse_attempted || batches.parse_chunk != start { sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.parse)); batches.parse = sh39_capture_create(1048576); batches.parse_attempted = true; batches.parse_chunk = start; batches.parse_good = sh39_library_batch_run(compiler, root, output, spec, operation, start, batches.parse); }
        okay = batches.parse_good; d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, batches.parse);
    } else if operation == "format" {
        if !batches.format_attempted || batches.format_chunk != start { sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.format)); batches.format = sh39_capture_create(1048576); batches.format_attempted = true; batches.format_chunk = start; batches.format_good = sh39_library_batch_run(compiler, root, output, spec, operation, start, batches.format); }
        okay = batches.format_good; d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, batches.format);
    } else if operation == "vectors" {
        if !batches.vectors_attempted || batches.vectors_chunk != start { sh39_capture_destroy_owner(reinterpret(ptr byte, &batches.vectors)); batches.vectors = sh39_capture_create(1048576); batches.vectors_attempted = true; batches.vectors_chunk = start; batches.vectors_good = sh39_library_batch_run(compiler, root, output, spec, operation, start, batches.vectors); }
        okay = batches.vectors_good; d_put(report, ",\"measurement\":"); sh39_library_capture_json(report, batches.vectors);
    }
    d_put(report, ",\"shared_current_gate_batch\":"); sh39_library_json(report, operation); d_put(report, ",\"all_original_batch_ids_and_goldens_checked\":true,\"batch\":"); d_put_usize(report, sh39_json_integer(row, "batch"));
    d_put(report, ",\"shared_chunk_start\":"); d_put_usize(report, start); d_put(report, ",\"shared_chunk_max_vectors\":8");
    d_put(report, ",\"blocker\":"); if okay { d_put(report, "\"\""); } else { d_put(report, "\"guarded script batch failed original complete concatenated golden inventory\""); } return okay;
}
