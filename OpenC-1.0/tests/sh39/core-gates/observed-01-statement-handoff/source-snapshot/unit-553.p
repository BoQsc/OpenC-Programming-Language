import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Script entry grammar: (import | module-declaration | block-statement)*,
// followed optionally by one unterminated expression for interactive cells.
// Declaration and expression productions are the Core parser's productions.
unsafe bool sh28_script_parse(ref Sh28Session session, text cell, bool expression) {
    session.needs_more = false;
    session.pending_prelude_required = false;
    session.cell_source.length = 0; session.cell_source.ok = true; session.cell_fragment_count = 0;
    if text.byte_length(cell) > 65536 { sh28_error(session, "error[SH28-LIMIT]: cell exceeds 64 KiB"); return false; }
    d_put(session.cell_source, cell);
    usize bom = 0;
    if byte_at_or_zero(cell, 0) == 239 && byte_at_or_zero(cell, 1) == 187 && byte_at_or_zero(cell, 2) == 191 { bom = 3; }
    cell = source_without_initial_bom(cell);
    usize length = text.byte_length(cell);
    if length > 65536 { sh28_error(session, "error[SH28-LIMIT]: cell exceeds 64 KiB"); return false; }
    PackedBuffer tokens = PackedBuffer{ length = 0, capacity = length + 2 };
    PackedBuffer diagnostics = PackedBuffer{ length = 0, capacity = length * 4 + 8 };
    PackedBuffer syntax = PackedBuffer{ length = 0, capacity = (length + 2) * 6 + 8 };
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride()); scope memory.free(token_data);
    ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride()); scope memory.free(diagnostic_data);
    ptr byte syntax_data = memory.alloc(syntax.capacity * record_stride()); scope memory.free(syntax_data);
    if token_data == null || diagnostic_data == null || syntax_data == null { sh28_error(session, "error[SH28-MEMORY]: parser allocation failed"); return false; }
    lex_source(cell, token_data, tokens, diagnostic_data, diagnostics);
    session.pending_prelude_required = sh38_prelude_referenced(cell, token_data, tokens);
    ParserContext parser = ParserContext{
        source = cell, token_data = ir_pointer_alias(token_data), token_count = tokens.length,
        syntax_data = ir_pointer_alias(syntax_data), syntax_length = 0, syntax_capacity = syntax.capacity,
        diagnostic_data = ir_pointer_alias(diagnostic_data), diagnostic_length = diagnostics.length,
        diagnostic_capacity = diagnostics.capacity, cursor = 0, function_depth = 1,
        loop_depth = 0, unsafe_depth = 0, allow_aggregate_initializer = true
    };
    session.pending_declarations.length = 0; session.pending_statements.length = 0;
    session.pending_declarations.ok = true; session.pending_statements.ok = true;
    session.expression_start = 0;
    while !parser_at_end(parser) && parser.diagnostic_length == 0 {
        usize before = parser.cursor;
        usize start = token_start(parser, before);
        bool declaration = parser_check(parser, "struct") || parser_check(parser, "resource") ||
            parser_check(parser, "enum") || parser_check(parser, "export") || parser_check(parser, "external") ||
            (parser_check(parser, "const") && parser_looks_like_module_const(parser));
        bool parsed_declaration = false;
        if parser_check(parser, "when") {
            // Resolve the declaration/statement ambiguity using the shared
            // declaration production, rolling back only parser arena lengths.
            ParserContext trial = parser;
            parse_top_declaration(trial);
            if trial.diagnostic_length == parser.diagnostic_length && trial.cursor > parser.cursor {
                parser = trial; declaration = true; parsed_declaration = true;
            }
        }
        usize saved = parser.cursor;
        bool function = false;
        if !parsed_declaration {
            parser_match(parser, "unsafe");
            function = parser_looks_like_local(parser) && parser_looks_like_function(parser);
            parser.cursor = saved;
        }
        declaration = declaration || function;
        if parsed_declaration { }
        else if parser_match(parser, "import") {
            parse_import(parser, before); declaration = true;
        } else if declaration { parse_top_declaration(parser); }
        else if parser_looks_like_local(parser) { parse_local_declaration(parser); }
        else if parser_check(parser, "if") || parser_check(parser, "while") ||
            parser_check(parser, "for") || parser_check(parser, "switch") || parser_check(parser, "scope") ||
            parser_check(parser, "unsafe") || parser_check(parser, "{") || parser_check(parser, "return") ||
            parser_check(parser, "break") || parser_check(parser, "continue") || parser_check(parser, "when") {
            parse_statement(parser);
        } else {
            parse_expression(parser);
            if !parser_match(parser, ";") {
                if expression && parser_at_end(parser) {
                    session.expression_start = session.pending_statements.length + 1;
                    usize end_expression = token_start(parser, current_token(parser));
                    if !sh28_script_fragment(session, 1, session.pending_statements.length, start + bom, end_expression - start) { return false; }
                    d_put(session.pending_statements, project_slice(cell, start, end_expression - start));
                    d_put(session.pending_statements, ";\n");
                    break;
                }
                parser_error(parser, 25, current_token(parser));
            }
        }
        usize end = token_start(parser, previous_token(parser)) + token_length(parser, previous_token(parser));
        if declaration {
            if !sh28_script_fragment(session, 0, session.pending_declarations.length, start + bom, end - start) { return false; }
            d_put(session.pending_declarations, project_slice(cell, start, end - start)); d_put(session.pending_declarations, "\n"); }
        else {
            if !sh28_script_fragment(session, 1, session.pending_statements.length, start + bom, end - start) { return false; }
            d_put(session.pending_statements, project_slice(cell, start, end - start)); d_put(session.pending_statements, "\n"); }
        parser_ensure_progress(parser, before);
    }
    if parser.diagnostic_length != 0 {
        session.needs_more = true; usize diagnostic = 0;
        while diagnostic < parser.diagnostic_length {
            if read_record_field(diagnostic_data, diagnostic, 1) < length { session.needs_more = false; }
            diagnostic = diagnostic + 1;
        }
        sh28_error(session, "error[SH28-SYNTAX]: shared script grammar rejected cell");
        usize emitted = 0;
        while emitted < parser.diagnostic_length && emitted < 16 {
            usize original = read_record_field(diagnostic_data, emitted, 1) + bom;
            SourcePosition position = position_at(d_buffer_text(session.cell_source), original);
            d_put(session.diagnostic, "\nerror["); d_put(session.diagnostic, diagnostic_rule(read_record_field(diagnostic_data, emitted, 0)));
            d_put(session.diagnostic, "] source=0 byte="); d_put_usize(session.diagnostic, original);
            d_put(session.diagnostic, " length="); d_put_usize(session.diagnostic, read_record_field(diagnostic_data, emitted, 2));
            d_put(session.diagnostic, " line="); d_put_usize(session.diagnostic, position.line);
            d_put(session.diagnostic, " column="); d_put_usize(session.diagnostic, position.column);
            emitted = emitted + 1;
        }
        if emitted < parser.diagnostic_length { d_put(session.diagnostic, "\nadditional syntax diagnostics omitted"); }
        return false;
    }
    return session.pending_declarations.ok && session.pending_statements.ok;
}

unsafe bool sh28_session_compile(ref Sh28Session session, text cell, bool expression) {
    usize last_error = 0;
    if session.windows_get_last_error != 0 { last_error = sh28_eval_windows_error(session); }
    if !session.valid { sh28_error(session, "error[SH28-SESSION]: reset required after runtime fault"); sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return false; }
    session.ready = false; session.output.length = 0; session.error_output.length = 0; session.diagnostic.length = 0; session.diagnostic.ok = true;
    session.streamed_output_bytes = 0; session.streamed_error_bytes = 0;
    if !sh28_script_parse(session, cell, expression) { sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return false; }
    if session.declarations.length + session.pending_declarations.length > session.declarations.capacity ||
        session.statements.length + session.pending_statements.length > session.statements.capacity {
        sh28_error(session, "error[SH28-LIMIT]: session source exceeds 128 KiB"); sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return false;
    }
    IrContext previous = sh28_context_clone(session.context);
    bool previous_context = session.has_context;
    ptr byte previous_modules = session.modules_state;
    ptr byte previous_cache = session.function_cache;
    usize previous_end = session.committed_end;
    DBuffer previous_source = d_buffer_create(session.source.length + 1);
    if previous_source.data == null { sh28_error(session, "error[SH28-MEMORY]: source allocation failed"); sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return false; }
    d_put(previous_source, d_buffer_text(session.source));
    session.has_context = false; session.modules_state = null; session.function_cache = null;
    session.source.length = 0;
    bool prelude_available = sh38_script_prelude_available(session);
    bool friendly_prelude = prelude_available && (session.prelude_required || session.pending_prelude_required);
    sh38_script_header(session.source, friendly_prelude);
    usize pending_declaration_start = session.source.length + session.declarations.length;
    d_put(session.source, d_buffer_text(session.declarations));
    d_put(session.source, d_buffer_text(session.pending_declarations));
    d_put(session.source, "void __sh28_cell() {\n");
    d_put(session.source, d_buffer_text(session.statements));
    session.cell_start = session.source.length;
    if session.expression_start != 0 { session.expression_start = session.expression_start - 1 + session.cell_start; }
    d_put(session.source, d_buffer_text(session.pending_statements));
    d_put(session.source, "}\n");
    usize fragment = 0;
    while fragment < session.cell_fragment_count {
        usize base = pending_declaration_start;
        if read_record_field(session.cell_fragments, fragment, 0) == 1 { base = session.cell_start; }
        write_record_field(session.cell_fragments, fragment, 0, 0);
        write_record_field(session.cell_fragments, fragment, 1, base + read_record_field(session.cell_fragments, fragment, 1));
        fragment = fragment + 1;
    }
    if !session.source.ok || !sh28_compile_source(session) {
        if !prelude_available { d_put(session.diagnostic, sh38_script_prelude_unavailable()); }
        sh28_session_release_context(session);
        session.source.length = 0; session.source.ok = true; d_put(session.source, d_buffer_text(previous_source)); d_buffer_destroy(previous_source);
        session.context = previous; session.has_context = previous_context; session.modules_state = previous_modules; session.function_cache = previous_cache; session.committed_end = previous_end;
        sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return false;
    }
    IrContext compiled = sh28_context_clone(session.context);
    ptr byte compiled_modules = session.modules_state;
    ptr byte compiled_cache = session.function_cache;
    if previous_context && !sh28_session_remap(session, previous, compiled) {
        // Metadata remap is bounded by the owned value graph. A failed walk
        // invalidates execution rather than interpreting partial type IDs.
        session.valid = false; sh28_error(session, "error[SH28-MEMORY]: retained metadata remap failed");
    }
    session.context = previous; session.has_context = previous_context; session.modules_state = previous_modules; session.function_cache = previous_cache;
    sh28_session_release_context(session); d_buffer_destroy(previous_source);
    session.context = compiled; session.has_context = true; session.modules_state = compiled_modules; session.function_cache = compiled_cache;
    session.prelude_required = session.prelude_required || session.pending_prelude_required;
    session.committed_end = session.cell_start;
    session.ready = session.valid; sh28_session_restore_windows_error(session.windows_set_last_error, last_error); return session.valid;
}

unsafe i32 sh28_script_command() {
    usize count = process.argument_count();
    if count < 2 { io.error("usage: openc script FILE [-- ARGS...]\n"); return 2; }
    bool expression = process.argument(0) == "--sh28-run-snippet";
    if count > 2 && process.argument(2) != "--" { io.error("error[SH28-ARGS]: expected -- before script arguments\n"); return 2; }
    text source; status loaded = file.read_text(process.argument(1), out source);
    if !loaded.ok { io.error("error[SH28-SOURCE]: cannot read script\n"); return 1; }
    Sh28Session session = sh28_session_create();
    session.stream_output = true;
    session.argument_first = count; if count > 2 { session.argument_first = 3; }
    if !sh28_session_configure_file(session, process.argument(1)) { io.error(sh28_session_diagnostic(session)); sh28_session_destroy(session); return 1; }
    if !sh28_session_compile(session, source, expression) || !sh28_session_execute(session) {
        io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session)); io.error(sh28_session_diagnostic(session)); io.error("\n"); sh28_session_destroy(session); return 1;
    }
    sh28_session_cleanup(session, 0);
    io.print(sh28_session_output(session)); io.error(sh28_session_error_output(session));
    i32 code = 0;
    if text.byte_length(sh28_session_diagnostic(session)) != 0 { io.error(sh28_session_diagnostic(session)); io.error("\n"); }
    if !session.valid { code = 1; }
    sh28_session_destroy(session); return code;
}

unsafe bool sh28_script_fragment(ref Sh28Session session, usize section, usize generated, usize original, usize length) {
    if session.cell_fragment_count >= 16384 { sh28_error(session, "error[SH28-LIMIT]: cell exceeds 16384 source fragments"); return false; }
    usize fragment = session.cell_fragment_count;
    write_record_field(session.cell_fragments, fragment, 0, section);
    write_record_field(session.cell_fragments, fragment, 1, generated);
    write_record_field(session.cell_fragments, fragment, 2, length);
    write_record_field(session.cell_fragments, fragment, 3, original);
    write_record_field(session.cell_fragments, fragment, 4, length);
    session.cell_fragment_count = fragment + 1; return true;
}

// Classification only: no semantic compilation, session or user-code execution.
// Only the node returned by the top-level declaration production may be an
// entry; nested declarations, strings, comments and calls cannot supply it.
unsafe bool sh28_source_has_entry(text source) {
    usize length = text.byte_length(source);
    if length > 1048576 { return false; }
    source = source_without_initial_bom(source);
    length = text.byte_length(source);
    PackedBuffer tokens = PackedBuffer{length = 0, capacity = length + 2};
    PackedBuffer diagnostics = PackedBuffer{length = 0, capacity = length * 4 + 8};
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride());
    scope memory.free(token_data);
    ptr byte diagnostic_data = memory.alloc(diagnostics.capacity * record_stride());
    scope memory.free(diagnostic_data);
    if token_data == null || diagnostic_data == null { return false; }
    lex_source(source, token_data, tokens, diagnostic_data, diagnostics);
    if diagnostics.length != 0 { return false; }
    PackedBuffer syntax = PackedBuffer{length = 0, capacity = tokens.length * 6 + 8};
    ptr byte syntax_data = memory.alloc(syntax.capacity * record_stride());
    scope memory.free(syntax_data);
    if syntax_data == null { return false; }
    ParserContext parser = ParserContext{
        source = source, token_data = ir_pointer_alias(token_data), token_count = tokens.length,
        syntax_data = ir_pointer_alias(syntax_data), syntax_length = 0, syntax_capacity = syntax.capacity,
        diagnostic_data = ir_pointer_alias(diagnostic_data), diagnostic_length = 0,
        diagnostic_capacity = diagnostics.capacity, cursor = 0, function_depth = 0,
        loop_depth = 0, unsafe_depth = 0, allow_aggregate_initializer = true
    };
    while !parser_at_end(parser) {
        usize before = parser.cursor;
        if parser_match(parser, "import") { parse_import(parser, before); }
        else {
            NodeResult declaration = parse_top_declaration(parser);
            if parser.diagnostic_length != 0 { return false; }
            if declaration.kind == 2 && span_equals_ascii(source,
                read_record_field(syntax_data, declaration.record, 3),
                read_record_field(syntax_data, declaration.record, 4), "main") {
                return true;
            }
        }
        if parser.diagnostic_length != 0 || parser.cursor <= before { return false; }
    }
    return false;
}
