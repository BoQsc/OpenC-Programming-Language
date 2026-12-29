import system.text;

bool cd_hosted_name(text name, bool qualified) {
    text value = name;
    if qualified {
        if !starts_with_ascii(value, 0, "system.") { return false; }
        value = project_slice(value, 7, text.byte_length(value) - 7);
    }
    text[6] modules = {"io.", "text.", "memory.", "path.", "file.", "process."};
    usize index = 0;
    while index < 6 {
        text prefix = modules[index]; index = index + 1;
        if starts_with_ascii(value, 0, prefix) {
            usize cursor = text.byte_length(prefix);
            if cursor == text.byte_length(value) { return false; }
            while cursor < text.byte_length(value) { if !cd_word(byte_at_or_zero(value, cursor)) { return false; } cursor = cursor + 1; }
            return true;
        }
    }
    return false;
}

unsafe text cd_token_text(ref Sh39CD context, ref Sh39MetadataUnit unit, usize first, usize end) {
    DBuffer result = d_buffer_create(65536);
    while first < end {
        if result.length != 0 { d_put_byte(result, 32); }
        d_put(result, sh39_hosted_token(unit, first)); first = first + 1;
    }
    text value = cd_slice(context, d_buffer_text(result), 0, result.length);
    context.ok = context.ok && result.ok; d_buffer_destroy(result); return value;
}

unsafe ptr Sh39CDNode cd_support_inventory(ref Sh39ReferenceGate gate, ref Sh39CD context) {
    ptr Sh39CDNode result = cd_obj(context); ptr Sh39CDNode definitions = cd_arr(context); ptr Sh39CDNode references = cd_arr(context);
    ptr Sh39CDNode builtin_names = cd_arr(context); ptr Sh39CDNode executor_names = cd_arr(context); ptr Sh39CDNode executor_literals = cd_arr(context);
    ptr Sh39CDNode opcodes = cd_arr(context); ptr Sh39CDNode hashes = cd_arr(context);
    Sh39DirectoryApi api = Sh39DirectoryApi{library = 0, first = 0, next = 0, close = 0, error = 0}; DBuffer filenames = d_buffer_create(1048576);
    text source_root = cd_path(context, context.root, "compiler/selfhost/source");
    bool walked = sh39_directory_api(api) && sh39_register_walk(source_root, "", 0, api, filenames);
    if api.library != 0 { sh28_platform_library_close(api.library); }
    NativeCursor cursor = NativeCursor{value = 0}; usize files = 0;
    while walked && context.ok && cursor.value < filenames.length {
        TextSpan line = native_next_line(d_buffer_text(filenames), cursor); text filename = text.from_utf8(filenames.data + line.start, line.length);
        if text.byte_length(filename) < 2 || !starts_with_ascii(filename, text.byte_length(filename) - 2, ".p") { continue; }
        text relative = cd_join(context, "compiler/selfhost/source/", filename);
        context.ok = sh39_gate_bind(gate, relative) && context.ok;
        bool executor = starts_with_ascii(filename, 0, "sh28_eval") && filename != "sh28_eval_compile.p";
        bool native_source = !starts_with_ascii(filename, 0, "sh28_");
        if !executor && !native_source { continue; }
        files = files + 1;
        text full_path = cd_path(context, source_root, filename); DBuffer raw = sh39_gate_read(full_path, 4194304);
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(raw)); context.ok = context.ok && raw.ok && unit.ok; d_buffer_destroy(raw);
        if executor { cd_add(context, hashes, cd_artifact(context, full_path)); }
        usize token = 0;
        while context.ok && token < unit.tokens.length {
            text value = sh39_hosted_token(unit, token);
            if native_source && token + 4 < unit.tokens.length && value == "usize" && starts_with_ascii(sh39_hosted_token(unit, token + 1), 0, "ir_op_") &&
                sh39_commands_token(unit, token + 2, "(") && sh39_commands_token(unit, token + 3, ")") && sh39_commands_token(unit, token + 4, "{") {
                cd_setadd(context, definitions, sh39_hosted_token(unit, token + 1));
            }
            if executor && starts_with_ascii(value, 0, "ir_op_") && sh39_commands_token(unit, token + 1, "(") { cd_setadd(context, references, value); }
            if byte_at_or_zero(value, 0) == 34 {
                DBuffer decoded = d_buffer_create(65536); bool parsed = sh39_json_string(value, decoded);
                if parsed {
                    text literal = d_buffer_text(decoded);
                    if native_source && cd_hosted_name(literal, true) { cd_setadd(context, builtin_names, literal); }
                    if executor {
                        cd_setadd(context, executor_literals, literal);
                        if cd_hosted_name(literal, false) { cd_setadd(context, executor_names, cd_join(context, "system.", literal)); }
                    }
                    if filename == "ir_part1d.p" && token >= 8 && sh39_commands_token(unit, token - 1, "return") &&
                        sh39_commands_token(unit, token - 2, "{") && starts_with_ascii(sh39_hosted_token(unit, token - 5), 0, "ir_op_") {
                        cd_setadd(context, opcodes, literal);
                    }
                }
                d_buffer_destroy(decoded);
            }
            token = token + 1;
        }
        sh39_unit_destroy(unit);
    }
    d_buffer_destroy(filenames); cd_setadd(context, opcodes, "target.fault");
    context.ok = context.ok && walked && files > 0 && cd_len(definitions) >= 34 && cd_len(opcodes) >= 34 && cd_len(hashes) != 0;
    ptr Sh39CDNode missing_references = cd_arr(context); usize index = 0;
    while index < cd_len(definitions) {
        text name = cd_text(cd_at(definitions, index)); index = index + 1;
        if !cd_has(references, name) { cd_push(context, missing_references, name); }
    }
    cd_set(context, result, "core_ir_definitions", cd_sorted(context, definitions)); cd_set(context, result, "executor_static_references", cd_sorted(context, references));
    cd_set(context, result, "without_direct_executor_reference", cd_sorted(context, missing_references)); cd_set(context, result, "opcode_names", cd_sorted(context, opcodes));
    cd_set(context, result, "native_source_builtin_name_candidates", cd_sorted(context, builtin_names)); cd_set(context, result, "evaluator_source_dispatch_name_candidates", cd_sorted(context, executor_names));
    cd_set(context, result, "source_inventory_hashes", hashes); cd_puts(context, result, "compiler_source_directory", source_root);
    ptr Sh39CDNode exports = cd_obj(context); ptr Sh39CDNode signatures = cd_obj(context); ptr Sh39CDNode aliases = cd_obj(context); usize module_index = 0;
    while context.ok && module_index < 6 {
        text module = sh39_hosted_module(module_index); module_index = module_index + 1;
        text relative = cd_join(context, cd_join(context, "standard_library/system.", module), cd_join(context, cd_join(context, "/source/", module), ".p"));
        context.ok = sh39_gate_bind(gate, relative) && context.ok;
        DBuffer raw = sh39_gate_read(cd_path(context, context.root, relative), 4194304);
        Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(raw)); context.ok = context.ok && raw.ok; d_buffer_destroy(raw);
        ptr Sh39CDNode names = cd_arr(context); ptr Sh39CDNode declarations = cd_arr(context); ptr Sh39CDNode runtime_aliases = cd_arr(context); usize token = 0;
        while unit.ok && context.ok && token < unit.tokens.length {
            if sh39_commands_token(unit, token, "export") {
                usize name = token + 2; if sh39_commands_token(unit, token + 1, "unsafe") { name = name + 1; }
                if sh39_commands_token(unit, name + 1, "(") {
                    usize end = name + 2; usize depth = 1;
                    while end < unit.tokens.length && depth != 0 {
                        if sh39_commands_token(unit, end, "(") { depth = depth + 1; }
                        if sh39_commands_token(unit, end, ")") { depth = depth - 1; }
                        end = end + 1;
                    }
                    context.ok = depth == 0 && context.ok;
                    cd_setadd(context, names, sh39_hosted_token(unit, name)); cd_setadd(context, declarations, cd_token_text(context, unit, token, end));
                }
            }
            if sh39_commands_token(unit, token, "external") && sh39_commands_token(unit, token + 2, "c") && sh39_commands_token(unit, token + 3, ",") {
                DBuffer decoded = d_buffer_create(65536); bool parsed = sh39_json_string(sh39_hosted_token(unit, token + 4), decoded);
                usize end = token + 6; while end < unit.tokens.length && !sh39_commands_token(unit, end, ";") { end = end + 1; }
                context.ok = context.ok && parsed && end < unit.tokens.length;
                ptr Sh39CDNode alias = cd_obj(context); cd_puts(context, alias, "alias", d_buffer_text(decoded));
                cd_puts(context, alias, "declaration", cd_token_text(context, unit, token + 6, end));
                cd_putb(context, alias, "evaluator_source_dispatch_candidate", cd_has(executor_literals, d_buffer_text(decoded)));
                cd_add(context, runtime_aliases, alias); d_buffer_destroy(decoded);
            }
            token = token + 1;
        }
        context.ok = context.ok && unit.ok && cd_len(names) > 0;
        cd_set(context, exports, module, cd_sorted(context, names)); cd_set(context, signatures, module, cd_sorted(context, declarations)); cd_set(context, aliases, module, runtime_aliases);
        sh39_unit_destroy(unit);
    }
    cd_set(context, result, "hosted_public_exports", exports); cd_set(context, result, "hosted_public_signatures", signatures); cd_set(context, result, "hosted_runtime_aliases", aliases);
    cd_puts(context, result, "warning", "Hashed source inventory is advisory, not a decoded-binary implementation claim. Static references and reachable candidates do not prove dynamic opcode, branch or overload coverage.");
    return result;
}
