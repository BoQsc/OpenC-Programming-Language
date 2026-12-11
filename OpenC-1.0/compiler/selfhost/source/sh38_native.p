import system.memory;
import system.text;

unsafe void sh38_native_location(ref IrContext context, ref NativeFunction function, usize instruction) {
    DBuffer original_path = d_buffer_create(32768);
    ptr byte path_owner = reinterpret(ptr byte, &original_path); scope d_buffer_destroy_owner(path_owner);
    DBuffer original_source = d_buffer_create(65536);
    ptr byte source_owner = reinterpret(ptr byte, &original_source); scope d_buffer_destroy_owner(source_owner);
    Sh38SourceLocation location = sh38_instruction_location(context, instruction, original_path, original_source);
    if !location.valid { return; }
    DBuffer message = d_buffer_create(40960);
    ptr byte message_owner = reinterpret(ptr byte, &message); scope d_buffer_destroy_owner(message_owner);
    d_put(message, "  at "); sh38_source_location_label(message, location);
    sh38_diagnostic_excerpt(message, location.source, location.start, location.length);
    d_put(message, "\n");
    if !message.ok { function.code.ok = false; return; }
    native_constant_ascii(function, d_buffer_text(message), false, 2);
    x64_mov_r64_imm64(function.code, 8, cast(u64, message.length));
    native_write_console(function, true);
}

unsafe void sh38_native_failure(ref IrContext context, ref NativeFunction function, usize instruction, text message) {
    native_constant_ascii(function, message, false, 2);
    x64_mov_r64_imm64(function.code, 8, cast(u64, text.byte_length(message)));
    native_write_console(function, true);
    sh38_native_location(context, function, instruction);
    x64_call_symbol(function.code, cast(usize, 4294967295), 0);
}

unsafe bool sh38_native_trace_enabled(ref IrContext context) {
    return semantic_syntax_import(context.source, context.syntax_data, context.syntax, "system.script") &&
        !sh28_content_is_virtual(project_source_record_path(context.project_source, context.project_root, context.source_data, context.source_record));
}

unsafe usize sh38_native_constant_budget(ref IrContext context, bool script_trace) {
    usize sites = 0;
    usize first = context.instructions.length;
    usize index = 0;
    while index < context.instructions.length {
        if read_record_field(context.instruction_data, index, 2) == ir_op_call() &&
            (read_record_field(context.instruction_detail, index, 0) == 9 ||
            (script_trace && read_record_field(context.instruction_detail, index, 0) == 3)) {
            sites = sites + 1;
            if first == context.instructions.length { first = index; }
        }
        index = index + 1;
    }
    if sites == 0 { return 0; }
    DBuffer original_path = d_buffer_create(32768);
    ptr byte path_owner = reinterpret(ptr byte, &original_path); scope d_buffer_destroy_owner(path_owner);
    DBuffer original_source = d_buffer_create(65536);
    ptr byte source_owner = reinterpret(ptr byte, &original_source); scope d_buffer_destroy_owner(source_owner);
    Sh38SourceLocation location = sh38_instruction_location(context, first, original_path, original_source);
    usize path_length = 32768;
    if location.valid { path_length = text.byte_length(location.path); }
    return sites * (path_length + 1024);
}

unsafe void sh38_native_trace_initialize(ref NativeFunction function) {
    if !function.script_trace { return; }
    x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 1280, 0);
    x64_mov_memory_r64(function.code, 4, 1288, 0);
}

unsafe void sh38_native_trace_call(ref IrContext context, ref NativeFunction function, usize instruction) {
    if !function.script_trace { return; }
    DBuffer original_path = d_buffer_create(32768);
    ptr byte path_owner = reinterpret(ptr byte, &original_path); scope d_buffer_destroy_owner(path_owner);
    DBuffer original_source = d_buffer_create(65536);
    ptr byte source_owner = reinterpret(ptr byte, &original_source); scope d_buffer_destroy_owner(source_owner);
    Sh38SourceLocation location = sh38_instruction_location(context, instruction, original_path, original_source);
    if !location.valid { return; }
    DBuffer message = d_buffer_create(text.byte_length(location.path) + 1024);
    ptr byte message_owner = reinterpret(ptr byte, &message); scope d_buffer_destroy_owner(message_owner);
    d_put(message, "called from "); sh38_source_location_label(message, location);
    sh38_diagnostic_excerpt(message, location.source, location.start, location.length); d_put(message, "\n");
    if !message.ok { function.code.ok = false; return; }
    native_constant_ascii(function, d_buffer_text(message), false, 0);
    x64_mov_memory_r64(function.code, 4, 1280, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, message.length));
    x64_mov_memory_r64(function.code, 4, 1288, 0);
}

unsafe void sh38_native_trace_return(ref NativeFunction function) {
    if !function.script_trace { return; }
    x64_mov_r64_imm64(function.code, 11, cast(u64, 0));
    x64_mov_memory_r64(function.code, 4, 1280, 11);
}

unsafe void sh38_native_trace_cleanup(ref NativeFunction function) {
    if !function.script_trace { return; }
    x64_mov_r64_memory(function.code, 2, 4, 1280);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 210);
    usize absent = native_skip(function.code, 4);
    x64_mov_r64_memory(function.code, 8, 4, 1288);
    native_write_console(function, true);
    native_skip_end(function.code, absent);
}

unsafe void sh38_native_repeat(ref X64Code code, usize offset, usize target) {
    x64_patch_u32(code, offset, cast(u32, cast(u64, 4294967296) - cast(u64, offset + 4 - target)));
}

unsafe void sh38_native_float_byte(ref NativeFunction function, usize character) {
    x64_mov_r64_imm64(function.code, 0, cast(u64, character));
    native_runtime_store_byte(function, 10, 0);
    x64_add_r64_imm8(function.code, 10, 1);
}

unsafe void sh38_native_float(ref NativeFunction function, usize bits) {
    x64_movq_xmm_r64(function.code, 0, 0);
    if bits == 32 { x64_cvtss2sd_xmm_xmm(function.code, 0, 0); }
    x64_movq_r64_xmm(function.code, 0, 0);
    x64_mov_r64_r64(function.code, 2, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 9223372036854775807));
    x64_binary_r64_r64(function.code, 33, 0, 11);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 9218868437227405312));
    x64_cmp_r64_r64(function.code, 0, 11);
    usize finite = native_skip(function.code, 2);
    usize not_a_number = native_skip(function.code, 7);
    native_constant_ascii(function, "inf", false, 11);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 3));
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 210);
    usize positive_infinity = native_skip(function.code, 9);
    native_constant_ascii(function, "-inf", false, 11);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 4));
    native_skip_end(function.code, positive_infinity);
    usize infinity_ready = native_jump(function.code);
    native_skip_end(function.code, not_a_number);
    native_constant_ascii(function, "nan", false, 11);
    x64_mov_r64_imm64(function.code, 9, cast(u64, 3));
    usize nan_ready = native_jump(function.code);
    native_skip_end(function.code, finite);
    x64_movq_xmm_r64(function.code, 0, 0);
    native_stack_address(function, 384, 10);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 210);
    usize nonnegative = native_skip(function.code, 9);
    sh38_native_float_byte(function, 45);
    native_skip_end(function.code, nonnegative);
    x64_movq_r64_xmm(function.code, 0, 0);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize nonzero = native_skip(function.code, 5);
    sh38_native_float_byte(function, 48); sh38_native_float_byte(function, 46); sh38_native_float_byte(function, 48);
    usize zero_ready = native_jump(function.code);
    native_skip_end(function.code, nonzero);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 4607182418800017408)); x64_movq_xmm_r64(function.code, 1, 0);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 4621819117588971520)); x64_movq_xmm_r64(function.code, 2, 0);
    x64_xor_r64_r64(function.code, 0, 0); x64_movq_xmm_r64(function.code, 3, 0);
    x64_xor_r64_r64(function.code, 8, 8); x64_xor_r64_r64(function.code, 9, 9);
    usize scale_down = function.code.bytes.length;
    x64_ucomi_xmm_xmm(function.code, 64, 0, 2);
    usize scaled_down = native_skip(function.code, 2);
    x64_scalar_float_xmm_xmm(function.code, 64, 94, 0, 2);
    x64_add_r64_imm8(function.code, 8, 1);
    sh38_native_repeat(function.code, native_jump(function.code), scale_down);
    native_skip_end(function.code, scaled_down);
    usize scale_up = function.code.bytes.length;
    x64_ucomi_xmm_xmm(function.code, 64, 0, 1);
    usize scaled_up = native_skip(function.code, 3);
    x64_scalar_float_xmm_xmm(function.code, 64, 89, 0, 2);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); x64_binary_r64_r64(function.code, 41, 8, 0);
    sh38_native_repeat(function.code, native_jump(function.code), scale_up);
    native_skip_end(function.code, scaled_up);
    usize digit_loop = function.code.bytes.length;
    x64_xor_r64_r64(function.code, 2, 2);
    usize subtract_one = function.code.bytes.length;
    x64_ucomi_xmm_xmm(function.code, 64, 0, 1);
    usize fraction = native_skip(function.code, 2);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 9)); x64_cmp_r64_r64(function.code, 2, 0);
    usize last_digit = native_skip(function.code, 3);
    x64_scalar_float_xmm_xmm(function.code, 64, 92, 0, 1);
    x64_add_r64_imm8(function.code, 2, 1);
    sh38_native_repeat(function.code, native_jump(function.code), subtract_one);
    native_skip_end(function.code, fraction); native_skip_end(function.code, last_digit);
    x64_add_r64_imm8(function.code, 2, 48); native_runtime_store_byte(function, 10, 2);
    x64_add_r64_imm8(function.code, 10, 1);
    x64_scalar_float_xmm_xmm(function.code, 64, 89, 0, 2);
    x64_add_r64_imm8(function.code, 9, 1);
    x64_ucomi_xmm_xmm(function.code, 64, 0, 3);
    usize remainder = native_skip(function.code, 5);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); x64_cmp_r64_r64(function.code, 9, 0);
    usize fraction_complete = native_skip(function.code, 5);
    sh38_native_float_byte(function, 46); sh38_native_float_byte(function, 48);
    usize whole_complete = native_jump(function.code);
    native_skip_end(function.code, remainder);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 1)); x64_cmp_r64_r64(function.code, 9, 0);
    usize separator_present = native_skip(function.code, 5);
    sh38_native_float_byte(function, 46);
    native_skip_end(function.code, separator_present);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 17)); x64_cmp_r64_r64(function.code, 9, 0);
    sh38_native_repeat(function.code, native_skip(function.code, 2), digit_loop);
    native_skip_end(function.code, fraction_complete); native_skip_end(function.code, whole_complete);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize no_exponent = native_skip(function.code, 4);
    sh38_native_float_byte(function, 101);
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    usize positive_exponent = native_skip(function.code, 9);
    sh38_native_float_byte(function, 45);
    x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 247); x64_emit_u8(function.code, 216);
    native_skip_end(function.code, positive_exponent);
    x64_mov_memory_r64(function.code, 4, 816, 10);
    x64_mov_r64_r64(function.code, 0, 8); sh38_native_integer(function, false);
    x64_mov_r64_memory(function.code, 10, 4, 816); native_copy_bytes(function);
    native_skip_end(function.code, no_exponent); native_skip_end(function.code, zero_ready);
    native_stack_address(function, 384, 11);
    x64_mov_r64_r64(function.code, 9, 10); x64_binary_r64_r64(function.code, 41, 9, 11);
    native_skip_end(function.code, infinity_ready); native_skip_end(function.code, nan_ready);
}

unsafe void sh38_native_integer(ref NativeFunction function, bool signed_value) {
    x64_mov_r64_imm64(function.code, 9, cast(u64, 0));
    if signed_value {
        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
        usize nonnegative = native_skip(function.code, 9);
        x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 247); x64_emit_u8(function.code, 216);
        x64_mov_r64_imm64(function.code, 9, cast(u64, 1));
        native_skip_end(function.code, nonnegative);
    }
    native_stack_address(function, 352, 10);
    usize loop_start = function.code.bytes.length;
    x64_xor_r64_r64(function.code, 2, 2);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 10));
    x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 247); x64_emit_u8(function.code, 243);
    x64_add_r64_imm8(function.code, 2, 48);
    x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 255); x64_emit_u8(function.code, 202);
    native_runtime_store_byte(function, 10, 2);
    x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
    x64_emit_u8(function.code, 15); x64_emit_u8(function.code, 133);
    usize repeat = function.code.bytes.length; x64_emit_u32(function.code, 0);
    x64_patch_u32(function.code, repeat, cast(u32, cast(u64, 4294967296) - cast(u64, repeat + 4 - loop_start)));
    x64_emit_u8(function.code, 77); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 201);
    usize positive = native_skip(function.code, 4);
    x64_emit_u8(function.code, 73); x64_emit_u8(function.code, 255); x64_emit_u8(function.code, 202);
    x64_mov_r64_imm64(function.code, 0, cast(u64, 45)); native_runtime_store_byte(function, 10, 0);
    native_skip_end(function.code, positive);
    native_stack_address(function, 352, 9);
    x64_binary_r64_r64(function.code, 41, 9, 10);
    x64_mov_r64_r64(function.code, 11, 10);
}

unsafe bool sh38_native_call(ref IrContext context, ref NativeFunction function, usize instruction) {
    if read_record_field(context.instruction_detail, instruction, 0) != 9 { return false; }
    usize operation = read_record_field(context.instruction_detail, instruction, 1);
    usize count = d_operand_count(context, instruction);
    usize result = read_record_field(context.instruction_data, instruction, 1);
    if operation == 6 {
        native_constant_ascii(function, "error[OPENC-SCRIPT-FAILURE-001]: ", false, 2);
        x64_mov_r64_imm64(function.code, 8, cast(u64, text.byte_length("error[OPENC-SCRIPT-FAILURE-001]: "))); native_write_console(function, true);
        usize message = d_operand_value(context, instruction, 0);
        native_load(function, message, 2);
        x64_mov_r64_memory(function.code, 8, 4, native_slot(function, message) + 8);
        native_write_console(function, true);
        native_constant_ascii(function, "\n", false, 2);
        x64_mov_r64_imm64(function.code, 8, cast(u64, 1)); native_write_console(function, true);
        sh38_native_location(context, function, instruction);
        x64_call_symbol(function.code, cast(usize, 4294967295), 0);
        return true;
    }
    if count > 256 || operation < 1 || operation > 3 { function.code.ok = false; return true; }
    ptr byte limit_branches = memory.alloc((count + 1) * size_of(usize));
    if limit_branches == null { function.code.ok = false; return true; }
    scope memory.free(limit_branches);
    x64_mov_r64_imm64(function.code, 8, cast(u64, 1));
    usize index = 0;
    while index < count {
        usize value = d_operand_value(context, instruction, index);
        usize type_id = native_representation_type(context, native_value_read(function, function.value_types, value));
        if c_type_is_text(context, type_id) {
            x64_mov_r64_memory(function.code, 0, 4, native_slot(function, value) + 8);
        } else { x64_mov_r64_imm64(function.code, 0, cast(u64, 32)); }
        x64_mov_r64_imm64(function.code, 11, cast(u64, 1056769));
        x64_binary_r64_r64(function.code, 41, 11, 8);
        x64_cmp_r64_r64(function.code, 0, 11);
        write_usize(limit_branches, index * size_of(usize), native_skip(function.code, 7));
        x64_add_r64_r64(function.code, 8, 0);
        index = index + 1;
    }
    usize measured = native_jump(function.code);
    usize limit_failure = function.code.bytes.length;
    sh38_native_failure(context, function, instruction, "error[OPENC-TEXT-LIMIT-001]: constructed text exceeds 1 MiB\n");
    native_skip_end(function.code, measured);
    index = 0;
    while index < count {
        usize offset = read_usize(limit_branches, index * size_of(usize));
        x64_patch_u32(function.code, offset, cast(u32, limit_failure - offset - 4));
        index = index + 1;
    }
    native_heap_allocate_r8(function);
    x64_mov_memory_r64(function.code, 4, 800, 0);
    x64_mov_memory_r64(function.code, 4, 808, 0);
    index = 0;
    while index < count {
        usize value = d_operand_value(context, instruction, index);
        usize type_id = native_representation_type(context, native_value_read(function, function.value_types, value));
        usize kind = read_record_field(context.type_data, type_id, 0);
        if kind == 7 {
            native_load(function, value, 11);
            x64_mov_r64_memory(function.code, 9, 4, native_slot(function, value) + 8);
        } else if kind == 4 {
            native_load(function, value, 0);
            sh38_native_float(function, read_record_field(context.type_data, type_id, 3));
        } else if kind == 5 {
            native_load(function, value, 0);
            x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133); x64_emit_u8(function.code, 192);
            usize false_value = native_skip(function.code, 4);
            native_constant_ascii(function, "true", false, 11);
            x64_mov_r64_imm64(function.code, 9, cast(u64, 4));
            usize ready = native_jump(function.code);
            native_skip_end(function.code, false_value);
            native_constant_ascii(function, "false", false, 11);
            x64_mov_r64_imm64(function.code, 9, cast(u64, 5));
            native_skip_end(function.code, ready);
        } else {
            native_load(function, value, 0);
            sh38_native_integer(function, kind == 2);
        }
        x64_mov_r64_memory(function.code, 10, 4, 808);
        native_copy_bytes(function);
        x64_mov_memory_r64(function.code, 4, 808, 10);
        index = index + 1;
    }
    x64_mov_r64_memory(function.code, 0, 4, 800);
    x64_mov_r64_memory(function.code, 8, 4, 808);
    x64_binary_r64_r64(function.code, 41, 8, 0);
    x64_mov_r64_imm64(function.code, 11, cast(u64, 1048576));
    x64_cmp_r64_r64(function.code, 8, 11);
    usize result_within_limit = native_skip(function.code, 6);
    x64_mov_r64_memory(function.code, 8, 4, 800); native_heap_free_r8(function);
    sh38_native_repeat(function.code, native_jump(function.code), limit_failure);
    native_skip_end(function.code, result_within_limit);
    if operation == 1 {
        native_store(function, result, 0);
        x64_mov_memory_r64(function.code, 4, native_slot(function, result) + 8, 8);
    } else {
        x64_mov_r64_r64(function.code, 2, 0);
        native_write_console(function, false);
        x64_mov_r64_memory(function.code, 8, 4, 800);
        native_heap_free_r8(function);
        if operation == 3 {
            native_constant_ascii(function, "\n", false, 2);
            x64_mov_r64_imm64(function.code, 8, cast(u64, 1)); native_write_console(function, false);
        }
    }
    return true;
}
