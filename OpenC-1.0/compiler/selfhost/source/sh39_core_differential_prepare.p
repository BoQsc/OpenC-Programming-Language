import system.file;
import system.memory;
import system.path;
import system.text;

struct Sh39CDPrepared {
    text directory;
    text native_directory;
    text script_directory;
    text native_source;
    text original_source;
    text native_project;
    text script_source;
    text script_project;
    text script_document;
    text binary;
    text marker;
    bool project_build;
    bool frontend_only;
    bool trailer;
    bool okay;
}

unsafe Sh39CDPrepared cd_prepare_case(ref Sh39ReferenceGate gate, ref Sh39CD context, ptr Sh39CDNode fixture, ptr Sh39CDNode row) {
    text directory = cd_case_directory(context, cd_s(fixture, "id"));
    text native_directory = cd_path(context, directory, "native-effects"); text script_directory = cd_path(context, directory, "script-effects");
    bool fresh = sh39_links_attributes(directory) == 4294967295 && cli_release_ensure_directory(native_directory) && cli_release_ensure_directory(script_directory);
    text native_source = cd_path(context, directory, "native.p"); ptr Sh39CDNode sources = cd_get(fixture, "sources");
    ptr Sh39CDNode artifacts = cd_arr(context); ptr Sh39CDNode source_calls = cd_arr(context); usize index = 0; usize entry = 0; usize main_kind = 0; bool has_main = false;
    while context.ok && index < cd_len(sources) {
        text filename = cd_text(cd_at(sources, index)); text source = cd_read(context, filename); cd_add(context, artifacts, cd_artifact(context, filename));
        usize kind = cd_main_kind(source);
        if !has_main && kind != 0 { has_main = true; main_kind = kind; entry = index; }
        else if !has_main && text.byte_length(filename) >= 7 && starts_with_ascii(filename, text.byte_length(filename) - 7, "/main.p") { entry = index; }
        Sh39ReferenceGateNames calls = sh39_gate_names_create(); sh39_hosted_collect(source, calls); usize call_index = 0;
        while call_index < calls.records.length { cd_setadd(context, source_calls, cd_join(context, "system.", sh39_gate_name(calls, call_index))); call_index = call_index + 1; }
        sh39_gate_names_destroy(calls);
        if index == 0 { fresh = sh39_gate_write(native_source, source) && fresh; }
        index = index + 1;
    }
    if cd_len(sources) == 0 { context.ok = false; }
    cd_set(context, row, "sources", artifacts); cd_set(context, row, "source_hosted_call_candidates", cd_sorted(context, source_calls)); cd_putb(context, row, "multi_source", cd_len(sources) != 1);
    text original_source = cd_text(cd_at(sources, entry)); text entry_source = cd_read(context, original_source);
    bool positive = cd_s(fixture, "expected") == "accept" || cd_s(fixture, "expected") == "warning";
    bool frontend = positive && (!has_main || cd_truth(cd_get(fixture, "link_incomplete_fixture")));
    text depth = "declarations-only"; if has_main { depth = "full-main"; } if frontend { depth = "frontend-only"; }
    cd_puts(context, row, "entry_depth", depth); cd_putb(context, row, "frontend_only", frontend); cd_putb(context, row, "behavior_parity", false);
    text digest = cd_hash(context, entry_source); text marker = cd_join(context, cd_join(context, "SH28_MAIN_", cd_slice(context, digest, 0, 20)), "=");
    DBuffer script = d_buffer_create(text.byte_length(entry_source) + 2048); d_put(script, "import system.io;\n"); bool trailer = has_main && !frontend;
    if trailer {
        if main_kind == 2 { d_put(script, "\nunsafe { main(); } io.print(\""); d_put(script, marker); d_put(script, "0_END\");\n"); }
        else {
            d_put(script, "\ni32 __sh28_differential_result = 0; unsafe { __sh28_differential_result = main(); } io.print(\""); d_put(script, marker);
            d_put(script, "\"); io.print(__sh28_differential_result); io.print(\"_END\");\n");
        }
    }
    text script_source = cd_path(context, directory, "script.p"); fresh = script.ok && sh39_gate_write(script_source, d_buffer_text(script)) && fresh;
    cd_puts(context, row, "script_input_sha256", cd_hash(context, d_buffer_text(script))); d_buffer_destroy(script);
    ptr Sh39CDNode native_document = cd_project_document(context, fixture, native_source);
    ptr Sh39CDNode script_document = cd_script_document(context, native_document, original_source, native_source, script_source);
    text native_project = cd_path(context, directory, "native.project.json"); text script_project = cd_path(context, directory, "openc.project.json");
    fresh = sh39_gate_write(native_project, cd_json(context, native_document)) && fresh;
    text script_document_text = cd_json(context, script_document);
    cd_puts(context, row, "native_project_profile", cd_s(native_document, "profile")); cd_puts(context, row, "script_project_profile", cd_s(script_document, "profile"));
    cd_puts(context, row, "adapter_mode", "module-source");
    bool project = cd_len(sources) != 1 || cd_s(fixture, "profile") != "standard"; text mode = "file-cli"; if project { mode = "project"; }
    cd_puts(context, row, "native_build_mode", mode);
    return Sh39CDPrepared{directory = directory, native_directory = native_directory, script_directory = script_directory, native_source = native_source,
        original_source = original_source, native_project = native_project, script_source = script_source, script_project = script_project, script_document = script_document_text,
        binary = cd_path(context, directory, "native.exe"),
        marker = marker, project_build = project, frontend_only = frontend, trailer = trailer, okay = fresh && context.ok};
}

unsafe void cd_compiler_command(ref DBuffer command, text compiler, text operation, text argument) {
    command.length = 0; command.ok = true; native_put_quoted(command, compiler); d_put_byte(command, 32); d_put(command, operation);
    if argument != "" { sh39_gate_arg(command, argument); }
}

unsafe void cd_case_build_command(ref DBuffer command, text compiler, Sh39CDPrepared prepared, bool project) {
    cd_compiler_command(command, compiler, "build", "");
    if project { sh39_gate_named(command, "--project=", prepared.native_project); } else { sh39_gate_arg(command, prepared.native_source); }
    sh39_gate_named(command, "--output=", prepared.binary); d_put(command, " --no-cache");
}

unsafe void cd_case_arguments(ref DBuffer command, ptr Sh39CDNode fixture) {
    ptr Sh39CDNode arguments = cd_get(fixture, "args"); usize index = 0;
    while index < cd_len(arguments) { sh39_gate_arg(command, cd_text(cd_at(arguments, index))); index = index + 1; }
}

unsafe void cd_ir_observation(ref Sh39CD context, ptr Sh39CDNode row, ref Sh39Capture captured) {
    cd_puts(context, row, "native_ir_observer", "--semantic-ir-native"); ptr Sh39CDNode opcodes = cd_arr(context); ptr Sh39CDNode calls = cd_arr(context);
    ptr Sh39CDNode entry = cd_obj(context); cd_set(context, entry, "functions", cd_arr(context)); cd_set(context, entry, "calls", cd_arr(context)); cd_set(context, entry, "opcodes", cd_arr(context));
    if captured.exit_code == 0 && !captured.timed_out && captured.output.ok {
        text source = d_buffer_text(captured.output); usize newline = cd_find(source, "\n", 0);
        if newline == ~cast(usize, 0) || cd_line(context, source, 0) != "OPENC-SEMANTIC-IR-OBSERVATION 1" { context.ok = false; }
        else {
            ptr Sh39CDNode ir = cd_parse(context, cd_slice(context, source, newline + 1, text.byte_length(source) - newline - 1));
            ptr Sh39CDNode modules = cd_get(ir, "modules"); usize module_index = 0;
            while module_index < cd_len(modules) {
                ptr Sh39CDNode functions = cd_get(cd_at(modules, module_index), "functions"); module_index = module_index + 1; usize function_index = 0;
                while function_index < cd_len(functions) {
                    ptr Sh39CDNode blocks = cd_get(cd_at(functions, function_index), "blocks"); function_index = function_index + 1; usize block_index = 0;
                    while block_index < cd_len(blocks) {
                        ptr Sh39CDNode instructions = cd_get(cd_at(blocks, block_index), "instructions"); block_index = block_index + 1; usize instruction_index = 0;
                        while instruction_index < cd_len(instructions) {
                            ptr Sh39CDNode instruction = cd_at(instructions, instruction_index); instruction_index = instruction_index + 1;
                            text opcode = cd_s(instruction, "opcode"); cd_setadd(context, opcodes, opcode);
                            if opcode == "call" || opcode == "scope.register" { cd_setadd(context, calls, cd_s(instruction, "text")); }
                        }
                    }
                }
            }
            entry = cd_ir_entry_evidence(context, ir);
        }
    }
    cd_set(context, row, "native_ir_opcodes", cd_sorted(context, opcodes)); cd_set(context, row, "native_ir_calls", cd_sorted(context, calls)); cd_set(context, row, "native_ir_entry_candidates", entry);
}
