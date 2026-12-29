import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// SH-28 evaluator API v1. The session owns all source, value and arena memory.
// compile is effect-free; execute is permitted exactly once per successful compile.
struct Sh28Session {
    bool stream_output;
    bool canonical_hosted_validated;
    bool prelude_required;
    bool pending_prelude_required;
    usize streamed_output_bytes;
    usize streamed_error_bytes;
    DBuffer cell_source;
    ptr byte cell_fragments;
    usize cell_fragment_count;
    DBuffer module_configuration;
    text module_project_path;
    text module_source_path;
    DBuffer declarations;
    DBuffer statements;
    DBuffer pending_declarations;
    DBuffer pending_statements;
    DBuffer source;
    DBuffer output;
    DBuffer diagnostic;
    DBuffer error_output;
    DBuffer result;
    DBuffer exported_source;
    ptr byte values;
    ptr byte origins;
    usize value_capacity;
    usize value_high_water;
    ptr byte allocations;
    ptr byte allocation_views;
    ptr byte allocation_sizes;
    usize allocation_count;
    usize allocation_bytes;
    usize argument_first;
    ptr byte hosted_files;
    usize hosted_file_count;
    ptr byte modules_state;
    ptr byte function_cache;
    usize windows_get_last_error;
    usize windows_set_last_error;
    usize cell_start;
    usize committed_end;
    usize expression_start;
    usize result_value;
    usize result_type;
    usize steps;
    usize depth;
    ptr byte cleanups;
    ptr byte cleanup_scopes;
    usize cleanup_count;
    bool ready;
    bool needs_more;
    bool valid;
    bool has_context;
    IrContext context;
}

unsafe ptr byte sh28_allocate(ref Sh28Session session, usize count) {
    if count > 16777216 || session.allocation_bytes > 33554432 - count ||
        session.allocation_count >= 8192 { session.valid = false; return null; }
    ptr byte result = memory.alloc(count + 1);
    if result == null { session.valid = false; return null; }
    write_usize(session.allocations, session.allocation_count * size_of(usize), resolution_pointer_encode(result));
    write_usize(session.allocation_views, session.allocation_count * size_of(usize), resolution_pointer_encode(result));
    write_usize(session.allocation_sizes, session.allocation_count * size_of(usize), count);
    session.allocation_count = session.allocation_count + 1;
    session.allocation_bytes = session.allocation_bytes + count;
    return result;
}

unsafe void sh28_session_release_context(ref Sh28Session session) {
    if !session.has_context {
        sh28_eval_modules_release(session.modules_state); session.modules_state = null; return;
    }
    if sh38_vm_cache_matches(session.function_cache, session.context) { sh38_vm_cache_reset(session); }
    memory.free(session.context.native_layout_size_cache);
    memory.free(session.context.native_layout_alignment_cache);
    memory.free(session.context.native_layout_state_cache);
    memory.free(session.context.type_data);
    memory.free(session.context.symbol_data);
    memory.free(session.context.detail_data);
    memory.free(session.context.module_data);
    memory.free(session.context.source_data);
    memory.free(session.context.function_bucket_heads);
    memory.free(session.context.function_bucket_next);
    memory.free(session.context.function_parameter_first);
    memory.free(session.context.function_parameter_count);
    memory.free(session.context.parameter_next);
    memory.free(session.context.function_local_range_first);
    memory.free(session.context.function_local_range_end);
    memory.free(session.context.type_aggregate_symbols);
    memory.free(session.context.aggregate_field_first);
    memory.free(session.context.field_next);
    memory.free(session.context.enum_item_value);
    memory.free(session.context.symbol_export_cache);
    c_release_source_context(session.context, null);
    session.has_context = false;
    sh28_eval_modules_release(session.modules_state); session.modules_state = null;
}

unsafe Sh28Session sh28_session_create() {
    PackedBuffer empty = PackedBuffer{ length = 0, capacity = 0 };
    Sh28Session session = Sh28Session{
        stream_output = false, canonical_hosted_validated = false, prelude_required = false, pending_prelude_required = false,
        streamed_output_bytes = 0, streamed_error_bytes = 0,
        cell_source = d_buffer_create(65537), cell_fragments = memory.alloc(16384 * record_stride()), cell_fragment_count = 0,
        module_configuration = d_buffer_create(65536), module_project_path = "", module_source_path = "",
        declarations = d_buffer_create(65536), statements = d_buffer_create(65536),
        pending_declarations = d_buffer_create(65536), pending_statements = d_buffer_create(65536),
        source = d_buffer_create(131584), output = d_buffer_create(1048576),
        diagnostic = d_buffer_create(4096), error_output = d_buffer_create(1048576), result = d_buffer_create(4096), exported_source = d_buffer_create(131584),
        values = memory.alloc(65536 * record_stride()), origins = memory.alloc(65536 * size_of(usize)), value_capacity = 65536, value_high_water = 1,
        allocations = memory.alloc(8192 * size_of(usize)), allocation_views = memory.alloc(8192 * size_of(usize)), allocation_sizes = memory.alloc(8192 * size_of(usize)), allocation_count = 0,
        allocation_bytes = 0, hosted_files = memory.alloc(256 * size_of(usize)), hosted_file_count = 0, modules_state = null, function_cache = null, windows_get_last_error = 0, windows_set_last_error = 0, argument_first = process.argument_count(),
        cell_start = 0, committed_end = 0, expression_start = 0, result_value = 0, result_type = 0,
        steps = 0, depth = 0, cleanups = memory.alloc(1024 * record_stride()), cleanup_scopes = memory.alloc(1024 * record_stride()), cleanup_count = 0, ready = false, needs_more = false, valid = true, has_context = false,
        context = backend_base_context("sh28.session", "", null, empty, null, null, empty, null, null, empty, 1)
    };
    session.valid = session.cell_source.data != null && session.cell_fragments != null && session.module_configuration.data != null && session.declarations.data != null && session.statements.data != null &&
        session.pending_declarations.data != null && session.pending_statements.data != null &&
        session.source.data != null && session.output.data != null && session.diagnostic.data != null &&
        session.allocations != null && session.allocation_views != null && session.allocation_sizes != null && session.values != null && session.hosted_files != null && session.origins != null && session.cleanups != null && session.cleanup_scopes != null && session.result.data != null && session.exported_source.data != null && session.error_output.data != null;
    if session.valid && !sh28_eval_windows_prepare(session) { session.valid = false; }
    return session;
}

unsafe void sh28_session_destroy(ref Sh28Session session) {
    if session.has_context { sh28_session_cleanup(session, 0); }
    sh38_vm_cache_reset(session);
    sh28_session_release_context(session);
    sh28_hosted_close_all(session); memory.free(session.hosted_files);
    memory.free(session.cleanups); memory.free(session.cleanup_scopes); memory.free(session.cell_fragments); d_buffer_destroy(session.cell_source);
    usize index = session.allocation_count;
    while index != 0 {
        index = index - 1;
        memory.free(resolution_pointer_decode(read_usize(session.allocations, index * size_of(usize))));
    }
    memory.free(session.allocations); memory.free(session.allocation_views); memory.free(session.allocation_sizes);
    memory.free(session.values); memory.free(session.origins);
    d_buffer_destroy(session.error_output); d_buffer_destroy(session.exported_source); d_buffer_destroy(session.result); d_buffer_destroy(session.diagnostic); d_buffer_destroy(session.output);
    d_buffer_destroy(session.source); d_buffer_destroy(session.pending_statements);
    d_buffer_destroy(session.pending_declarations); d_buffer_destroy(session.statements);
    d_buffer_destroy(session.declarations); d_buffer_destroy(session.module_configuration);
    session.valid = false; session.ready = false; session.allocation_count = 0; session.allocation_bytes = 0;
}

unsafe void sh28_error(ref Sh28Session session, text message) {
    session.diagnostic.length = 0;
    d_put(session.diagnostic, message);
    session.ready = false;
}

unsafe text sh28_session_output(ref Sh28Session session) { return d_buffer_text(session.output); }
unsafe text sh28_session_diagnostic(ref Sh28Session session) { return d_buffer_text(session.diagnostic); }

// Text views returned by these accessors are borrowed until the next session
// operation. A UI retaining output/history must copy them to its document.
unsafe text sh28_session_type(ref Sh28Session session) {
    session.result.length = 0; session.result.ok = true;
    usize type_id = semantic_type_void();
    if session.has_context && session.expression_start != 0 {
        usize index = 0;
        while index < session.context.instructions.length {
            usize span = read_record_field(session.context.instruction_data, index, 4);
            usize result = read_record_field(session.context.instruction_data, index, 1);
            usize opcode = read_record_field(session.context.instruction_data,index,2);
            if (result != 0 || opcode == ir_op_call()) && resolution_span_start(span) >= session.expression_start {
                type_id = read_record_field(session.context.instruction_data, index, 3);
            }
            index = index + 1;
        }
    }
    if session.has_context { sh28_put_type(session.context, session.result, type_id); }
    return d_buffer_text(session.result);
}
unsafe text sh28_session_variables(ref Sh28Session session) {
    session.result.length = 0; session.result.ok = true;
    if !session.has_context { return d_buffer_text(session.result); }
    usize instruction = 0;
    while instruction < session.context.instructions.length {
        usize opcode = read_record_field(session.context.instruction_data, instruction, 2);
        usize span = read_record_field(session.context.instruction_data, instruction, 4);
        bool committed = resolution_span_start(span) < session.committed_end;
        if opcode == ir_op_local_alloc() && committed {
            usize value = read_record_field(session.context.instruction_data, instruction, 1);
            d_put_instruction_text(session.context, session.result, instruction);
            d_put(session.result, " : ");
            sh28_put_type(session.context, session.result, read_record_field(session.context.instruction_data, instruction, 3));
            d_put(session.result, " = "); sh28_format(session, sh28_value(session, value), session.result);
            d_put(session.result, "\n");
        }
        instruction = instruction + 1;
    }
    return d_buffer_text(session.result);
}
unsafe text sh28_session_export(ref Sh28Session session) {
    session.exported_source.length = 0;
    d_put(session.exported_source, d_buffer_text(session.declarations));
    d_put(session.exported_source, d_buffer_text(session.statements));
    return d_buffer_text(session.exported_source);
}
unsafe void sh28_session_finish(ref Sh28Session session) {
    session.output.length = 0; session.error_output.length = 0;
    if session.has_context { sh28_session_cleanup(session, 0); }
}
unsafe void sh28_session_reset(ref Sh28Session session) {
    sh28_session_finish(session);
    DBuffer output = d_buffer_create(session.output.length + 1);
    d_put(output, d_buffer_text(session.output));
    DBuffer errors = d_buffer_create(session.error_output.length + 1);
    d_put(errors, d_buffer_text(session.error_output));
    usize argument_first = session.argument_first;
    bool stream_output = session.stream_output;
    bool canonical_hosted_validated = session.canonical_hosted_validated;
    DBuffer configuration = d_buffer_create(session.module_configuration.length + 1);
    d_put(configuration, d_buffer_text(session.module_configuration));
    usize project_length = text.byte_length(session.module_project_path);
    sh28_session_destroy(session);
    session = sh28_session_create(); session.argument_first = argument_first; session.stream_output = stream_output;
    session.canonical_hosted_validated = canonical_hosted_validated;
    text saved_configuration = d_buffer_text(configuration);
    sh28_session_configure(session, project_slice(saved_configuration, 0, project_length), project_slice(saved_configuration, project_length, configuration.length - project_length));
    d_buffer_destroy(configuration);
    d_put(session.output, d_buffer_text(output)); d_put(session.error_output, d_buffer_text(errors));
    d_buffer_destroy(output); d_buffer_destroy(errors);
}

// Shared plain-prompt/worker submission API. :quit belongs to the transport.
// A false return leaves valid=true after compile/command errors; runtime faults
// make valid=false. Commands never execute the expression passed to :type.
unsafe bool sh28_session_submit(ref Sh28Session session, text input) {
    session.output.length = 0; session.error_output.length = 0; session.diagnostic.length = 0; session.diagnostic.ok = true; session.needs_more = false; session.result_value = 0; session.result_type = 0;
    if input == ":reset" { sh28_session_reset(session); return session.valid; }
    if input == ":help" {
        d_put(session.output, ":help :type EXPRESSION :vars :reset :load FILE :save FILE :export FILE :quit\n"); return true;
    }
    if input == ":vars" { d_put(session.output, sh28_session_variables(session)); return true; }
    if starts_with_ascii(input, 0, ":type ") {
        bool ok = sh28_session_compile(session, project_slice(input, 6, text.byte_length(input) - 6), true);
        if ok { d_put(session.output, sh28_session_type(session)); d_put(session.output, "\n"); session.ready = false; }
        return ok;
    }
    if starts_with_ascii(input, 0, ":save ") || starts_with_ascii(input, 0, ":export ") {
        usize start = 6; if starts_with_ascii(input, 0, ":export ") { start = 8; }
        status saved = file.write_text(project_slice(input, start, text.byte_length(input) - start), sh28_session_export(session));
        if !saved.ok { sh28_error(session, "error[SH28-SAVE]: cannot save script"); return false; } return true;
    }
    if starts_with_ascii(input, 0, ":load ") {
        text source_path = path.join(process.current_directory(), project_slice(input, 6, text.byte_length(input) - 6));
        bool fresh = session.declarations.length == 0 && session.statements.length == 0;
        if !fresh && !text.equal(source_path, session.module_source_path) {
            sh28_error(session, "error[SH28-LOAD-CONTEXT]: reset before loading a different source"); return false;
        }
        text source; status loaded = file.read_text(source_path, out source);
        if !loaded.ok { sh28_error(session, "error[SH28-LOAD]: cannot read script"); return false; }
        if fresh && !sh28_session_configure_file(session, source_path) { return false; }
        return sh28_session_compile(session, source, true) && sh28_session_execute(session);
    }
    if starts_with_ascii(input, 0, ":") { sh28_error(session, "error[SH28-COMMAND]: unknown session command; use :help"); return false; }
    return sh28_eval_text(session, input);
}

unsafe void sh28_put_type(ref IrContext context, ref DBuffer buffer, usize type_id) {
    text name = semantic_builtin_name(type_id);
    if text.byte_length(name) != 0 { d_put(buffer, name); return; }
    // Derived/named types retain the shared compiler's complete renderer.
    d_put_type(context, buffer, type_id);
}

unsafe text sh28_session_error_output(ref Sh28Session session) { return d_buffer_text(session.error_output); }

// Core scope snapshots argument values. A stable owner address ensures scope
// cleanup sees the latest session-owned pointers and counts.
unsafe void sh28_session_destroy_owner(ptr byte owner) {
    if owner != null { sh28_session_destroy(*reinterpret(ptr Sh28Session, owner)); }
}

unsafe void sh28_session_restore_windows_error(usize setter, usize code) {
    if setter != 0 { sh28_platform_call(setter, reinterpret(ptr byte, &code), 1); }
}

// Configure module lookup before the first cell. Views remain session-owned.
unsafe bool sh28_session_configure(ref Sh28Session session, text project_path, text source_path) {
    if session.declarations.length != 0 || session.statements.length != 0 ||
        text.byte_length(project_path) + text.byte_length(source_path) > session.module_configuration.capacity {
        sh28_error(session, "error[SH28-MODULE-CONFIG]: configure a fresh session with bounded paths"); return false;
    }
    session.module_configuration.length = 0;
    d_put(session.module_configuration, project_path); usize length = session.module_configuration.length;
    d_put(session.module_configuration, source_path);
    text configuration = d_buffer_text(session.module_configuration);
    session.module_project_path = project_slice(configuration, 0, length);
    session.module_source_path = project_slice(configuration, length, session.module_configuration.length - length);
    return session.module_configuration.ok;
}

unsafe bool sh28_session_configure_file(ref Sh28Session session, text file_path) {
    text source_path = path.join(process.current_directory(), file_path);
    text project_path = path.join(path.directory(source_path), "openc.project.json");
    text manifest; status found = file.read_text(project_path, out manifest);
    if !found.ok { project_path = ""; }
    return sh28_session_configure(session, project_path, source_path);
}
