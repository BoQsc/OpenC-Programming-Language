import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool cli_has_prefix(text value, text prefix) {
    usize value_length = text.byte_length(value);
    usize prefix_length = text.byte_length(prefix);
    if value_length < prefix_length { return false; }
    return text.equal(
        project_slice(value, 0, prefix_length), prefix
    );
}

unsafe text cli_remove_prefix(text value, text prefix) {
    usize prefix_length = text.byte_length(prefix);
    return project_slice(
        value, prefix_length, text.byte_length(value) - prefix_length
    );
}

unsafe i32 build_default_windows(
    text project_path,
    text output_executable,
    text timing_path
) {
    return build_default_windows_options(
        project_path, output_executable, timing_path, true);
}

unsafe i32 build_default_windows_options(
    text project_path, text output_executable,
    text timing_path, bool use_cache
) {
    DBuffer record = d_buffer_create(
        text.byte_length(output_executable) + 32
    );
    d_put(record, output_executable);
    d_put(record, ".build.json");
    if !record.ok {
        d_buffer_destroy(record);
        return 1;
    }
    BuildTimings timings = build_timings_empty();
    timings.emission_mode = 2;
    NativeArtifactOptions options = native_artifact_default_options();
    options.subsystem = project_windows_subsystem(project_path);
    if options.subsystem == 0 {
        io.error("error: project subsystem must be console or windows\n");
        d_buffer_destroy(record);
        return 64;
    }
    DBuffer manifest_path=d_buffer_create(32768);ptr byte manifest_cleanup_owner=reinterpret(ptr byte,&manifest_path);scope d_buffer_destroy_owner(manifest_cleanup_owner);
    if !project_windows_manifest(project_path,manifest_path) {io.error("error: project windows_manifest must be one nonempty path string\n");d_buffer_destroy(record);return 64;}
    options.manifest_path=d_buffer_text(manifest_path);
    DBuffer cache_path = d_buffer_create(text.byte_length(output_executable) + 40);
    ptr byte cache_path_cleanup_owner = reinterpret(ptr byte, &cache_path); scope d_buffer_destroy_owner(cache_path_cleanup_owner);
    if use_cache && cache_path.ok {
        d_put(cache_path, output_executable);
        d_put(cache_path, ".openc-cache/objects");
        if cache_path.ok {
            options.kind = native_artifact_cached_executable();
            options.cache_prefix = d_buffer_text(cache_path);
        }
    }
    i32 result = emit_bootstrap_d_mode_artifact(
        project_path, output_executable, true, true, timings, options
    );
    text build_record = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"FAILED\",\n  \"backend\": \"openc-x64-pe32\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false,\n  \"tinycc_invoked\": false,\n  \"external_assembler_invoked\": false,\n  \"external_linker_invoked\": false\n}\n";
    if result == 0 {
        build_record = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"PASS\",\n  \"backend\": \"openc-x64-pe32\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false,\n  \"tinycc_invoked\": false,\n  \"external_assembler_invoked\": false,\n  \"external_linker_invoked\": false\n}\n";
    }
    status record_written = file.write_text(
        d_buffer_text(record), build_record
    );
    bool timing_written = true;
    if text.byte_length(timing_path) != 0 {
        timing_written = write_build_timings(
            timing_path, timings, result == 0
        );
    }
    d_buffer_destroy(record);
    if !record_written.ok || !timing_written { return 1; }
    return result;
}

unsafe i32 cli_build_command(usize arguments) {
    text project = "";
    text output = "";
    text timings = "";
    bool use_cache = true;
    bool valid = true;
    usize argument = 1;
    while argument < arguments {
        text value = process.argument(argument);
        if cli_has_prefix(value, "--project=") {
            if text.byte_length(project) != 0 { valid = false; }
            project = cli_remove_prefix(value, "--project=");
        } else if cli_has_prefix(value, "--output=") {
            if text.byte_length(output) != 0 { valid = false; }
            output = cli_remove_prefix(value, "--output=");
        } else if cli_has_prefix(value, "--timings=") {
            if text.byte_length(timings) != 0 { valid = false; }
            timings = cli_remove_prefix(value, "--timings=");
        } else if value == "--no-cache" { use_cache = false; }
        else if argument == 1 && !cli_has_prefix(value, "--") { project = value; }
        else if argument == 2 && !cli_has_prefix(value, "--") { output = value; }
        else { valid = false; }
        argument = argument + 1;
    }
    if !valid || text.byte_length(project) == 0 || text.byte_length(output) == 0 {
        io.error("usage: openc build --project=PROJECT --output=OUTPUT-EXE [--timings=TIMINGS.json] [--no-cache]\n");
        return 64;
    }
    return build_default_windows_options(project, output, timings, use_cache);
}

unsafe i32 cli_eight_argument_command() {
    if process.argument(0) == "--bootstrap-build" {
        return build_bootstrap_compiler(
            process.argument(1), process.argument(2), process.argument(3),
            process.argument(4), process.argument(5), process.argument(6),
            process.argument(7)
        );
    }
    if process.argument(0) == "--windows-build" {
        return build_windows_c(
            process.argument(1), process.argument(2), process.argument(3),
            process.argument(4), process.argument(5), process.argument(6),
            process.argument(7)
        );
    }
    io.error("usage: openc-selfhost-frontend [--bootstrap-build PROJECT OUTPUT-EXE GENERATED-DIR RUNTIME-DIR LIBRARY-DIR RECORD D-COMPILER | --windows-build PROJECT OUTPUT-EXE GENERATED-C RUNTIME-ROOT NATIVE-RUNTIME-DIR RECORD TCC-EXE]\n");
    return 64;
}

unsafe i32 cli_three_argument_command() {
    if process.argument(0) == "validate" {
        text manifest_path = process.argument(1);
        text report_path = process.argument(2);
        if cli_has_prefix(manifest_path, "--manifest=") {
            manifest_path = cli_remove_prefix(
                manifest_path, "--manifest="
            );
        }
        if cli_has_prefix(report_path, "--output=") {
            report_path = cli_remove_prefix(
                report_path, "--output="
            );
        }
        return validate_native_conformance(manifest_path, report_path);
    }
    if process.argument(0) == "build" {
        text project_path = process.argument(1);
        text output_executable = process.argument(2);
        if cli_has_prefix(project_path, "--project=") {
            project_path = cli_remove_prefix(
                project_path, "--project="
            );
        }
        if cli_has_prefix(output_executable, "--output=") {
            output_executable = cli_remove_prefix(
                output_executable, "--output="
            );
        }
        return build_default_windows(project_path, output_executable, "");
    }
    if process.argument(0) == "--emit-d" {
        return emit_bootstrap_d(process.argument(1), process.argument(2));
    }
    if process.argument(0) == "--bootstrap-emit-d" {
        return emit_trusted_bootstrap_d(
            process.argument(1), process.argument(2)
        );
    }
    if process.argument(0) == "--emit-c" {
        return emit_windows_c(process.argument(1), process.argument(2));
    }
    if process.argument(0) == "--bootstrap-emit-c" {
        return emit_trusted_windows_c(
            process.argument(1), process.argument(2)
        );
    }
    io.error("usage: openc [build --project=PROJECT --output=OUTPUT-EXE | validate --manifest=MANIFEST --output=REPORT | --emit-d | --bootstrap-emit-d | --emit-c | --bootstrap-emit-c] INPUT OUTPUT\n");
    return 64;
}

unsafe i32 cli_observe_source_command(usize arguments) {
    bool parse_mode = false;
    bool project_mode = false;
    bool semantic_declaration_mode = false;
    bool semantic_resolution_mode = false;
    bool semantic_flow_safety_mode = false;
    bool semantic_ir_mode = false;
    bool semantic_ir_native_mode = false;
    text source_path = process.argument(0);
    if arguments == 2 {
        if process.argument(0) == "--parse" {
            parse_mode = true;
        } else if process.argument(0) == "--project" {
            project_mode = true;
        } else if process.argument(0) == "--semantic-decl" {
            semantic_declaration_mode = true;
        } else if process.argument(0) == "--semantic-resolve" {
            semantic_resolution_mode = true;
        } else if process.argument(0) == "--semantic-flow-safety" {
            semantic_flow_safety_mode = true;
        } else if process.argument(0) == "--semantic-ir" {
            semantic_ir_mode = true;
        } else if process.argument(0) == "--semantic-ir-native" {
            semantic_ir_native_mode = true;
        } else {
            io.error("usage: openc-selfhost-frontend [--parse SOURCE.p | --project openc.project.json | --semantic-decl openc.project.json | --semantic-resolve openc.project.json | --semantic-flow-safety openc.project.json | --semantic-ir openc.project.json | --emit-d openc.project.json OUTPUT-DIRECTORY]\n");
            return 64;
        }
        source_path = process.argument(1);
    }
    if project_mode { return observe_project(source_path); }
    if semantic_declaration_mode {
        return observe_semantic_declarations(source_path);
    }
    if semantic_resolution_mode {
        return observe_semantic_resolution(source_path);
    }
    if semantic_flow_safety_mode {
        return observe_semantic_flow_safety(source_path);
    }
    if semantic_ir_mode { return observe_semantic_ir(source_path); }
    if semantic_ir_native_mode { return observe_semantic_ir_mode(source_path,true); }
    text source;
    status loaded = file.read_text(source_path, out source);
    if !loaded.ok {
        if parse_mode {
            io.println("OPENC-PARSE-OBSERVATION 1");
        } else {
            io.println("OPENC-LEX-OBSERVATION 2");
        }
        io.println("SOURCE_ERROR OPENC-SOURCE-INVALID-001 0 0 1 1");
        io.println("SUMMARY 0 1");
        return 1;
    }
    source = source_without_initial_bom(source);
    usize source_length = text.byte_length(source);
    PackedBuffer tokens = PackedBuffer{
        length = 0, capacity = source_length + 1
    };
    PackedBuffer diagnostics = PackedBuffer{
        length = 0, capacity = source_length * 4 + 8
    };
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride());
    scope memory.free(token_data);
    ptr byte diagnostic_data = memory.alloc(
        diagnostics.capacity * record_stride()
    );
    scope memory.free(diagnostic_data);
    lex_source(
        source, token_data, tokens, diagnostic_data, diagnostics
    );
    assign_token_positions(source, token_data, tokens);
    if parse_mode {
        PackedBuffer syntax = PackedBuffer{
            length = 0, capacity = tokens.length * 6 + 8
        };
        ptr byte syntax_data = memory.alloc(
            syntax.capacity * record_stride()
        );
        scope memory.free(syntax_data);
        parse_source_syntax(
            source, token_data, tokens, syntax_data, syntax,
            diagnostic_data, diagnostics
        );
        assign_diagnostic_positions(source, diagnostic_data, diagnostics);
        io.println("OPENC-PARSE-OBSERVATION 1");
        emit_syntax_records(syntax_data, syntax);
        emit_observation_records(diagnostic_data, diagnostics, true);
        io.print("SUMMARY ");
        io.print(syntax.length);
        io.print(" ");
        io.println(diagnostics.length);
        if diagnostics.length != 0 { return 1; }
        return 0;
    }
    assign_diagnostic_positions(source, diagnostic_data, diagnostics);
    io.println("OPENC-LEX-OBSERVATION 2");
    emit_observation_records(token_data, tokens, false);
    emit_observation_records(diagnostic_data, diagnostics, true);
    io.print("SUMMARY ");
    io.print(tokens.length);
    io.print(" ");
    io.println(diagnostics.length);
    if diagnostics.length != 0 { return 1; }
    return 0;
}

unsafe i32 regression_legacy_main() { return 64; }

unsafe i32 sh28_default_command() {
    if sh28_platform_default_host()==2 {sh28_platform_detach_owned_console();return sh28_gui_command();}
    sh28_cli_print_help();
    return 0;
}

unsafe i32 sh28_edit_command() {
    text source="";bool source_set=false;usize mode=0;bool fresh=false;usize index=1;bool valid=true;
    while index<process.argument_count() {
        text argument=process.argument(index);
        if argument=="--gui" || argument=="--tui" {if mode!=0 {valid=false;}mode=1;if argument=="--tui" {mode=2;}}
        else if argument=="--new-window" {if fresh {valid=false;}fresh=true;}
        else if text.byte_length(argument)==0 || sh28_prefix(argument,"-") || source_set {valid=false;}
        else {source=argument;source_set=true;}
        index=index+1;
    }
    if !valid || (mode==2 && fresh) {io.error("usage: openc edit [--gui|--tui] [--new-window] [FILE.p]\n");return 64;}
    if mode==2 {return sh28_tui_start_command(source);}
    sh28_platform_detach_owned_console();return sh28_gui_start_command(source,fresh);
}

bool sh28_graphical_source_file(text path) {
    usize length = text.byte_length(path);
    if length < 2 { return false; }
    text extension = project_slice(path, length - 2, 2);
    return extension == ".p" || extension == ".P";
}

unsafe i32 sh28_graphical_open_command() {
    // File-open actions always edit, never evaluate or execute the source.
    // A caller's shared console and redirected handles are left attached.
    sh28_platform_detach_owned_console();
    return sh28_gui_command();
}

unsafe i32 sh28_associate_command(usize arguments) {
    bool defaults = arguments == 2 && process.argument(1) == "--default";
    if arguments != 1 && !defaults {
        io.error("usage: openc associate [--default]\n");
        return 1;
    }
    if !sh28_shell_register(cli_self_executable()) {
        io.error("OpenC could not register .p file support for this Windows user.\n");
        return 1;
    }
    io.println("OpenC .p file support registered for this Windows user.");
    if defaults {
        if !sh28_shell_defaults() {
            io.error("Registration succeeded, but Windows Default Apps could not be opened.\n");
            return 1;
        }
        io.println("Windows Default Apps opened; choose OpenC for .p files.");
    }
    return 0;
}

void sh28_cli_print_help() {
    sh29_print_reference_help();
}
