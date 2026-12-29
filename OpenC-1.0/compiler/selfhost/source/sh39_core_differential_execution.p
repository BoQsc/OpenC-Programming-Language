import system.io;
import system.memory;
import system.path;
import system.text;

unsafe void cd_capture_metadata(ref DBuffer report, ref Sh39Capture captured) {
    d_put(report, "{\"launched\":"); native_put_bool(report, captured.launched);
    d_put(report, ",\"supervision_complete\":"); native_put_bool(report, captured.complete);
    d_put(report, ",\"guarded_before_execution\":"); native_put_bool(report, captured.guarded_before_execution);
    d_put(report, ",\"exit_observed\":"); native_put_bool(report, captured.exit_observed);
    d_put(report, ",\"exit_code\":"); if captured.exit_observed { sh39_workflow_put_i32(report, captured.exit_code); } else { d_put(report, "null"); }
    d_put(report, ",\"private_limit_bytes\":"); d_put_usize(report, captured.private_limit);
    d_put(report, ",\"job_private_limit_bytes\":"); d_put_usize(report, captured.job_private_limit);
    d_put(report, ",\"working_set_limit_bytes\":"); d_put_usize(report, captured.working_set_limit);
    d_put(report, ",\"sample_interval_ms\":"); d_put_usize(report, captured.sample_interval_ms);
    d_put(report, ",\"root_only_process_limit\":"); native_put_bool(report, captured.root_only_process_limit);
    d_put(report, ",\"timed_out\":"); native_put_bool(report, captured.timed_out);
    d_put(report, ",\"memory_limit_exceeded\":"); native_put_bool(report, captured.memory_exceeded);
    d_put(report, ",\"output_limit_exceeded\":"); native_put_bool(report, captured.output_exceeded);
    d_put(report, ",\"launch_error\":"); d_put_usize(report, captured.launch_error);
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, captured.elapsed_ms);
    d_put(report, ",\"sampled_peak_private_bytes\":"); d_put_usize(report, captured.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, captured.peak_job_private);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, captured.peak_working_set); d_put_byte(report, 125);
}

unsafe bool cd_observe(ref Sh39ReferenceGate gate, text id, ref DBuffer command, text directory, text input, usize timeout, bool budget, ref Sh39Capture captured) {
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), directory, input, timeout, captured);
    bool terminated_budget = budget && captured.timed_out && captured.exit_observed && captured.elapsed_ms >= timeout && captured.output.length == 0 && captured.errors.length == 0;
    bool guarded = captured.launched && captured.guarded_before_execution && (captured.complete || terminated_budget) && captured.exit_observed &&
        !captured.memory_exceeded && !captured.output_exceeded && captured.output.ok && captured.errors.ok && captured.output.length + captured.errors.length <= 4194304 &&
        captured.private_limit == 268435456 && captured.job_private_limit == 268435456 && captured.working_set_limit == 67108864 && !captured.root_only_process_limit &&
        captured.peak_private <= 268435456 && captured.peak_job_private <= 268435456 && captured.peak_working_set <= 67108864;
    bool passed = guarded && (budget || ran && !captured.timed_out);
    gate.commands = gate.commands + 1; bool recorded = sh39_gate_row_begin(gate, id, passed);
    d_put(gate.rows, ",\"command\":"); sh39_json_text(gate.rows, d_buffer_text(command)); d_put(gate.rows, ",\"cwd\":"); sh39_json_text(gate.rows, directory);
    d_put(gate.rows, ",\"explicit_native_budget_probe\":"); native_put_bool(gate.rows, budget); d_put(gate.rows, ",\"measurement\":"); cd_capture_metadata(gate.rows, captured);
    d_put(gate.rows, ",\"expected_timeout_observed\":"); native_put_bool(gate.rows, terminated_budget);
    d_put(gate.rows, ",\"stdout\":"); bool stdout_saved = sh39_gate_stream_record(gate, "stdout", captured.output);
    d_put(gate.rows, ",\"stderr\":"); bool stderr_saved = sh39_gate_stream_record(gate, "stderr", captured.errors); d_put_byte(gate.rows, 125);
    if !stdout_saved || !stderr_saved { gate.ok = false; } return recorded && stdout_saved && stderr_saved;
}

unsafe text cd_case_directory(ref Sh39CD context, text name) {
    DBuffer encoded = d_buffer_create(text.byte_length(name) * 2 + 1); usize offset = 0;
    while offset < text.byte_length(name) {
        u8 character = byte_at_or_zero(name, offset); offset = offset + 1;
        if character == 47 { d_put(encoded, "__"); }
        else if cd_word(character) || character == 45 || character == 46 { d_put_byte(encoded, character); }
        else { context.ok = false; }
    }
    text result = cd_path(context, context.output, d_buffer_text(encoded)); d_buffer_destroy(encoded); return result;
}

unsafe usize cd_main_kind(text source) {
    Sh39MetadataUnit unit = sh39_unit_create(source); usize index = 0; usize result = 0;
    while index + 4 < unit.tokens.length {
        if (sh39_commands_token(unit, index, "i32") || sh39_commands_token(unit, index, "void")) && sh39_commands_token(unit, index + 1, "main") &&
            sh39_commands_token(unit, index + 2, "(") && sh39_commands_token(unit, index + 3, ")") && sh39_commands_token(unit, index + 4, "{") {
            result = 1; if sh39_commands_token(unit, index, "void") { result = 2; } break;
        }
        index = index + 1;
    }
    sh39_unit_destroy(unit); return result;
}

unsafe ptr Sh39CDNode cd_project_document(ref Sh39CD context, ptr Sh39CDNode fixture, text native_source) {
    ptr Sh39CDNode document = cd_obj(context); text authored = cd_s(fixture, "project");
    if authored != "" {
        document = cd_parse(context, cd_read(context, authored)); ptr Sh39CDNode modules = cd_get(document, "modules");
        ptr Sh39CDNode module = null; if modules != null { module = (*modules).child; } else { context.ok = false; }
        while module != null {
            ptr Sh39CDNode sources = cd_arr(context); usize index = 0;
            while index < cd_len(module) {
                text value = cd_text(cd_at(module, index)); index = index + 1;
                if starts_with_ascii(value, 0, "@openc/") { cd_push(context, sources, value); }
                else { cd_push(context, sources, cd_path(context, path.directory(authored), value)); }
            }
            (*module).child = (*sources).child; module = (*module).next;
        }
    } else {
        cd_puts(context, document, "name", "sh28-differential"); cd_puts(context, document, "edition", "OpenC 1.0"); cd_puts(context, document, "target", "windows-x86_64");
        cd_puts(context, document, "profile", cd_s(fixture, "profile")); cd_set(context, document, "modules", cd_obj(context));
    }
    if authored == "" || cd_len(cd_get(fixture, "sources")) == 1 {
        ptr Sh39CDNode sources = cd_arr(context); cd_push(context, sources, native_source); ptr Sh39CDNode modules = cd_obj(context); cd_set(context, modules, "fixture.main", sources); cd_set(context, document, "modules", modules);
    }
    if cd_truth(cd_get(fixture, "required_libraries")) {
        usize index = 0;
        while index < 6 {
            text module = sh39_hosted_module(index); index = index + 1; ptr Sh39CDNode sources = cd_arr(context);
            cd_push(context, sources, cd_join(context, cd_join(context, "@openc/standard_library/system.", module), cd_join(context, cd_join(context, "/source/", module), ".p")));
            cd_set(context, cd_get(document, "modules"), cd_join(context, "system.", module), sources);
        }
    }
    return document;
}

unsafe ptr Sh39CDNode cd_script_document(ref Sh39CD context, ptr Sh39CDNode native_document, text original_entry, text native_source, text script_source) {
    ptr Sh39CDNode document = cd_copy(context, native_document); ptr Sh39CDNode modules = cd_get(document, "modules"); ptr Sh39CDNode module = null;
    if modules != null { module = (*modules).child; } bool replaced = false;
    while module != null {
        ptr Sh39CDNode sources = cd_arr(context); usize index = 0;
        while index < cd_len(module) {
            text value = cd_text(cd_at(module, index)); index = index + 1;
            if !replaced && (value == original_entry || value == native_source) { cd_push(context, sources, script_source); replaced = true; }
            cd_push(context, sources, value);
        }
        (*module).child = (*sources).child; module = (*module).next;
    }
    if !replaced { ptr Sh39CDNode sources = cd_arr(context); cd_push(context, sources, script_source); cd_set(context, modules, "fixture.main", sources); }
    return document;
}

unsafe ptr Sh39CDNode cd_effects(ref Sh39CD context, text directory) {
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0}; Sh39ReferenceGateNames files = sh39_gate_names_create();
    bool valid = sh39_directory_api(api) && sh39_hosted_walk(directory, "", 0, api, files); ptr Sh39CDNode result = cd_obj(context); usize index = 0;
    while valid && index < files.records.length {
        text relative = sh39_gate_name(files, index); index = index + 1; text contents = cd_read(context, cd_path(context, directory, relative)); ptr Sh39CDNode item = cd_obj(context);
        cd_putn(context, item, "bytes", text.byte_length(contents)); cd_puts(context, item, "sha256", cd_hash(context, contents)); cd_set(context, result, relative, item);
    }
    context.ok = context.ok && valid; sh39_gate_names_destroy(files); if api.library != 0 { sh28_platform_library_close(api.library); } return result;
}

unsafe bool cd_return_bits(text source, ref usize result) {
    bool negative = byte_at_or_zero(source, 0) == 45; usize offset = 0; if negative { offset = 1; }
    if offset == text.byte_length(source) { return false; } usize value = 0;
    while offset < text.byte_length(source) {
        u8 character = byte_at_or_zero(source, offset); if character < 48 || character > 57 { return false; }
        value = (value * 10 + cast(usize, character - 48)) & 4294967295; offset = offset + 1;
    }
    if negative { value = (4294967296 - value) & 4294967295; } result = value; return true;
}

unsafe ptr Sh39CDNode cd_main_result(ref Sh39CD context, text stdout, text marker, bool trailer, bool terminated, text phase, i32 exit_code) {
    ptr Sh39CDNode result = cd_obj(context); text output = stdout; usize value = ~cast(usize, 0);
    if trailer {
        usize first = cd_find(stdout, marker, 0);
        if first != ~cast(usize, 0) && cd_find(stdout, marker, first + text.byte_length(marker)) == ~cast(usize, 0) {
            usize end = cd_find(stdout, "_END", first + text.byte_length(marker));
            if end != ~cast(usize, 0) && cd_return_bits(cd_slice(context, stdout, first + text.byte_length(marker), end - first - text.byte_length(marker)), value) {
                output = cd_join(context, cd_slice(context, stdout, 0, first), cd_slice(context, stdout, end + 4, text.byte_length(stdout) - end - 4));
            }
        } else if terminated && phase == "completed" { value = cast(usize, reinterpret(u32, exit_code)); }
    } else if phase == "completed" { value = 0; }
    cd_puts(context, result, "stdout", output); if value != ~cast(usize, 0) { cd_putn(context, result, "return", value); } return result;
}
