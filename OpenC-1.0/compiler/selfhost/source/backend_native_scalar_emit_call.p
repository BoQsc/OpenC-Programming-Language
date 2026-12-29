import system.io;
import system.memory;
import system.text;

unsafe bool backend_native_scalar_emit_call(
    ref IrContext context, ref NativeFunction function, usize instruction,
    usize opcode, usize result, usize type_id, NativeLayout result_layout
) {
    if opcode == ir_op_call() {
        if sh38_native_call(context, function, instruction) { return true; }
        if native_compiler_intrinsic(
            context, function, instruction, result
        ) { return true; }
        if native_saturating_call(context, function, instruction) { return true; }
        if native_runtime_call(context, function, instruction) { return true; }
        if c_builtin_is(context, instruction, "text.byte_length", "system.text.byte_length") {
            usize value = d_operand_value(context, instruction, 0);
            native_text_length(context, function, value, 0);
            native_store(function, result, 0); return true;
        }
        bool hidden = result != 0 && native_indirect_aggregate(context, type_id);
        usize kind = read_record_field(context.instruction_detail, instruction, 0);
        usize target = read_record_field(context.instruction_detail, instruction, 1);
        usize count = d_operand_count(context, instruction);
        if kind != 3 || target >= context.symbols.length || count > 30 {
            function.code.ok = false; return true;
        }
        CExternalLinkSpan external_link = c_external_link_span(context, target);
        text external_name = "";
        bool kernel_call = false;
        usize system_id = sh38_system_count();
        usize kernel_import = pe32_import_count();
        if external_link.found {
            text external_source = d_symbol_source(context, target);
            external_name = project_slice(external_source, external_link.start, external_link.length);
            usize arity = native_kernel32_arity(external_name);
            system_id = sh38_system_id(external_name);
            if system_id < sh38_system_count() { Sh38SystemApi api = sh38_system_api(system_id); arity = api.arity; }
            kernel_call = arity != 255 || system_id < sh38_system_count();
            if kernel_call {
                if arity != count || hidden || native_float_type(context, type_id) || (!native_scalar_type(context, type_id) && type_id != semantic_type_void()) { function.code.ok = false; return true; }
                usize parameter_index = 0;
                while parameter_index < count {
                    usize parameter = c_call_parameter(context, instruction, parameter_index);
                    if parameter >= context.symbols.length || native_float_type(context, read_record_field(context.symbol_data, parameter, 4)) || !native_scalar_type(context, read_record_field(context.symbol_data, parameter, 4)) { function.code.ok = false; return true; }
                    parameter_index = parameter_index + 1;
                }
                usize imported = 0;
                while imported < pe32_import_count() { if pe32_import_name(imported) == external_name { kernel_import = imported; break; } imported = imported + 1; }
                if kernel_import == pe32_import_count() && system_id < sh38_system_count() { sh38_native_system_prepare(function, system_id); }
                else if kernel_import == pe32_import_count() {
                    native_import(function, 6); x64_mov_memory_r64(function.code, 4, 624, 0);
                    native_windows_dynamic_prepare(function, "kernel32.dll", external_name);
                    x64_mov_r64_memory(function.code, 0, 4, 608); native_runtime_nonzero(function);
                    x64_mov_r64_memory(function.code, 1, 4, 600); native_constant_ascii(function, "SetLastError", false, 2);
                    native_import(function, 20); native_runtime_nonzero(function); x64_mov_memory_r64(function.code, 4, 616, 0);
                    x64_mov_r64_memory(function.code, 1, 4, 624); x64_call_r64(function.code, 0);
                }
            }
        }
        usize argument = 0;
        bool direct_arguments = !function.script_trace;
        if hidden {
            if direct_arguments { native_address(function, result, 1); }
            else { native_address(function, result, 0); x64_mov_memory_r64(function.code, 4, 0, 0); }
        }
        while argument < count {
            usize position = argument; if hidden { position = position + 1; }
            usize register_code = 1; if position == 1 { register_code = 2; } if position == 2 { register_code = 8; } if position == 3 { register_code = 9; }
            bool loaded_direct = false;
            usize value = d_operand_value(context, instruction, argument);
            usize parameter = c_call_parameter(context, instruction, argument);
            bool address = false;
            bool reference_address = false;
            bool slice_conversion = false;
            usize expected_type = semantic_type_error();
            usize parameter_mode = 0;
            if parameter < context.symbols.length {
                usize mode = read_record_field(context.detail_data, parameter, 3);
                usize actual = native_value_read(function, function.value_types, value);
                usize expected = read_record_field(context.symbol_data, parameter, 4);
                expected_type = native_representation_type(context, expected);
                parameter_mode = mode;
                reference_address = c_type_is_reference(context, expected) && !c_type_is_pointer_like(context, actual);
                slice_conversion = read_record_field(context.type_data, actual, 0) == 10 &&
                    read_record_field(context.type_data, expected, 0) == 11;
                address = mode == 1 && !c_type_is_reference(context, expected) &&
                    !c_type_is_reference(context, actual);
                if d_parameter_owned(context, parameter) &&
                    !c_type_is_pointer_like(context, expected) { address = true; }
            }
            if slice_conversion {
                usize actual = native_value_read(function, function.value_types, value);
                usize origin = native_value_read(function, function.value_origins, value);
                if origin == 0 { origin = value; }
                native_address(function, origin, 0);
                x64_mov_memory_r64(function.code, 4, 256 + argument * 16, 0);
                native_sequence_length(context, function, value, actual, 0);
                x64_mov_memory_r64(function.code, 4, 264 + argument * 16, 0);
                x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 141);
                x64_emit_memory_modrm(function.code, 0, 4, 256 + argument * 16);
            } else if reference_address {
                native_value_address(context, function, value, 0);
            } else if address {
                if native_value_read(function, function.address_values, value) != 0 {
                    native_load(function, value, 0);
                } else { native_address(function, value, 0); }
            }
            else {
                usize actual = native_value_read(function, function.value_types, value);
                bool reference_value = parameter_mode != 1 && c_type_is_reference(context, actual) &&
                    native_representation_type(context, read_record_field(context.type_data, actual, 1)) == expected_type &&
                    !native_scalar_type(context, expected_type) && !semantic_type_resource(context.type_data, expected_type);
                if reference_value && !native_indirect_aggregate(context, expected_type) {
                    NativeLayout layout = native_layout(context, expected_type, 0);
                    native_value_address(context, function, value, 11);
                    native_small_aggregate_bits(context, function, layout.size);
                } else if native_indirect_aggregate(context, actual) {
                    if native_value_read(function,
                        function.address_values, value) != 0 {
                        native_load(function, value, 0);
                    } else { native_address(function, value, 0); }
                } else if direct_arguments && position < 4 {
                    native_load_abi_scalar(function, value, register_code); loaded_direct = true;
                } else { native_load(function, value, 0); }
            }
            if direct_arguments && position < 4 {
                if !loaded_direct { x64_mov_r64_r64(function.code, register_code, 0); }
                usize actual = native_value_read(function, function.value_types, value);
                bool reference_parameter = parameter < context.symbols.length && c_type_is_reference(context, read_record_field(context.symbol_data, parameter, 4));
                if !reference_parameter && native_float_type(context, actual) { usize floating_source = 0; if loaded_direct { floating_source = register_code; } x64_movq_xmm_r64(function.code, position, floating_source); }
            } else { x64_mov_memory_r64(function.code, 4, position * 8, 0); }
            argument = argument + 1;
        }
        sh38_native_trace_call(context, function, instruction);
        // Marshal all arguments before loading volatile ABI registers.
        if !direct_arguments {
            usize positions = count; if hidden { positions = positions + 1; }
            if positions > 0 { x64_mov_r64_memory(function.code, 1, 4, 0); }
            if positions > 1 { x64_mov_r64_memory(function.code, 2, 4, 8); }
            if positions > 2 { x64_mov_r64_memory(function.code, 8, 4, 16); }
            if positions > 3 { x64_mov_r64_memory(function.code, 9, 4, 24); }
        }
        argument = 0;
        while !direct_arguments && argument < count && argument < 4 {
            usize position = argument; if hidden { position = position + 1; }
            usize value = d_operand_value(context, instruction, argument);
            usize actual = native_value_read(function, function.value_types, value);
            usize parameter = c_call_parameter(context, instruction, argument);
            bool reference_parameter = parameter < context.symbols.length && c_type_is_reference(context, read_record_field(context.symbol_data, parameter, 4));
            if position < 4 && !reference_parameter && native_float_type(context, actual) {
                x64_mov_r64_memory(function.code, 0, 4, position * 8);
                x64_movq_xmm_r64(function.code, position, 0);
            }
            argument = argument + 1;
        }
        if kernel_call {
            if kernel_import < pe32_import_count() { native_import(function, kernel_import); }
            else if system_id < sh38_system_count() {
                x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
            } else {
                x64_mov_r64_memory(function.code, 0, 4, 608); x64_call_r64(function.code, 0);
                x64_mov_memory_r64(function.code, 4, 624, 0); native_import(function, 6); x64_mov_memory_r64(function.code, 4, 632, 0);
                native_windows_dynamic_close(function);
                x64_mov_r64_memory(function.code, 1, 4, 632); x64_mov_r64_memory(function.code, 0, 4, 616); x64_call_r64(function.code, 0);
                x64_mov_r64_memory(function.code, 0, 4, 624);
            }
        } else { x64_call_symbol(function.code, target, 0); }
        sh38_native_trace_return(function);
        if result != 0 && !hidden {
            if native_float_type(context, type_id) { x64_movq_r64_xmm(function.code, 0, 0); }
            native_store(function, result, 0);
        }
        return true;
    }
    if opcode == ir_op_scope_register() {
        if native_scope_transition(context, function, instruction) { return true; }
        usize ordinal = native_scope_ordinal(context, instruction);
        if ordinal >= function.scope_count { function.code.ok = false; return true; }
        x64_mov_r64_imm64(function.code, 0, cast(u64, 1));
        x64_mov_memory_r64(function.code, 4, 1024 + ordinal * 8, 0);
        return true;
    }
    if opcode == ir_op_branch() || opcode == ir_op_branch_conditional() {
        usize first = d_operand_first(context, instruction);
        usize next_block = read_record_field(context.instruction_data, instruction, 0) + 1;
        bool final_branch = read_usize(function.blocks, (context.blocks.length + next_block) * size_of(usize)) == instruction;
        if opcode == ir_op_branch() {
            usize target_block = read_record_field(context.operand_data, first, 2);
            if !final_branch || target_block != next_block { native_branch(function, target_block, 16); }
        } else {
            native_load(function, d_operand_value(context, instruction, 0), 0);
            x64_emit_u8(function.code, 72); x64_emit_u8(function.code, 133);
            x64_emit_u8(function.code, 192);
            usize true_block = read_record_field(context.operand_data, first + 1, 2);
            usize false_block = read_record_field(context.operand_data, first + 2, 2);
            if final_branch && true_block == next_block { native_branch(function, false_block, 4); }
            else {
                native_branch(function, true_block, 5);
                if !final_branch || false_block != next_block { native_branch(function, false_block, 16); }
            }
        }
        return true;
    }
    if opcode == ir_op_return() || opcode == ir_op_return_void() {
        if opcode == ir_op_return() {
            usize returned_type = native_value_read(function, function.value_types,
                d_operand_value(context, instruction, 0));
            usize declared_return = native_representation_type(context,
                read_record_field(context.symbol_data, context.function_symbol, 4));
            bool reference_value = c_type_is_reference(context, returned_type) &&
                native_representation_type(context, read_record_field(context.type_data, returned_type, 1)) == declared_return &&
                !native_scalar_type(context, declared_return) && !semantic_type_resource(context.type_data, declared_return);
            if function.indirect_return {
                usize copied_type = returned_type;
                if reference_value { copied_type = declared_return; }
                NativeLayout layout = native_layout(context, copied_type, 0);
                if reference_value { native_value_address(context, function, d_operand_value(context, instruction, 0), 11); }
                else { native_address(function, d_operand_value(context, instruction, 0), 11); }
                x64_mov_r64_memory(function.code, 10, 4, 240);
                native_copy_value(function, layout.size);
                x64_mov_r64_memory(function.code, 0, 4, 240);
            } else {
                if reference_value {
                    // This return operand is a final SSA reference load. Its
                    // one-word slot can hold the small by-value return until
                    // cleanup finishes, without re-reading a mutated referent.
                    usize returned = d_operand_value(context, instruction, 0);
                    NativeLayout layout = native_layout(context, declared_return, 0);
                    if !layout.valid || layout.size > 8 { function.code.ok = false; return true; }
                    native_value_address(context, function, returned, 11);
                    native_small_aggregate_bits(context, function, layout.size);
                    native_store(function, returned, 0);
                }
                native_load_abi_scalar(function, d_operand_value(context, instruction, 0), 0);
                if native_float_type(context, returned_type) {
                    x64_movq_xmm_r64(function.code, 0, 0);
                }
            }
        }
        if function.shared_cleanup {
            if opcode == ir_op_return() { x64_mov_memory_r64(function.code, 4, function.cleanup_result_offset, 0); }
            x64_mov_r64_imm64(function.code, 0, cast(u64, 0));
            x64_mov_memory_r64(function.code, 4, function.cleanup_mode_offset, 0);
            native_branch(function, context.blocks.length, 16); return true;
        }
        if function.shared_return { native_branch(function, context.blocks.length, 16); return true; }
        native_scope_cleanup(context, function, instruction);
        // Cleanup calls may clobber a scalar return, so reload it afterward.
        if opcode == ir_op_return() && !function.indirect_return && function.scope_count != 0 {
            native_load_abi_scalar(function, d_operand_value(context, instruction, 0), 0);
            usize returned_type = native_value_read(function, function.value_types,
                d_operand_value(context, instruction, 0));
            if native_float_type(context, returned_type) {
                x64_movq_xmm_r64(function.code, 0, 0);
            }
        }
        if function.based_frame { x64_mov_r64_memory(function.code, 5, 4, function.saved_base_offset); }
        x64_add_rsp(function.code, function.frame_size); x64_ret(function.code); return true;
    }
    return false;
}

usize native_kernel32_arity(text name) {
    if name == "CreateFileW" { return 7; }
    if name == "FlushFileBuffers" || name == "GetSystemTimeAsFileTime" || name == "Sleep" { return 1; }
    if name == "GetCurrentProcessId" { return 0; }
    if name == "CreateIoCompletionPort" { return 4; }
    if name == "GetQueuedCompletionStatus" { return 5; }
    if name == "CompareStringOrdinal" { return 5; }
    if name == "GetStdHandle" || name == "FindClose" || name == "GetFileAttributesW" || name == "DeleteFileW" || name == "RemoveDirectoryW" || name == "SetLastError" || name == "CloseHandle" || name == "ResumeThread" || name == "ExitProcess" { return 1; }
    if name == "GetConsoleMode" || name == "FindFirstFileW" || name == "FindNextFileW" || name == "CreateDirectoryW" || name == "CreateJobObjectW" || name == "AssignProcessToJobObject" || name == "TerminateJobObject" || name == "TerminateProcess" || name == "WaitForSingleObject" || name == "GetExitCodeProcess" { return 2; }
    if name == "MoveFileExW" || name == "GetEnvironmentVariableW" || name == "SetHandleInformation" { return 3; }
    if name == "CreatePipe" || name == "SetInformationJobObject" || name == "SetFilePointerEx" { return 4; }
    if name == "ReadFile" || name == "ReadConsoleW" || name == "WriteFile" { return 5; }
    if name == "MultiByteToWideChar" || name == "PeekNamedPipe" { return 6; }
    if name == "WideCharToMultiByte" { return 8; }
    if name == "CreateProcessW" { return 10; }
    if name == "GetLastError" || name == "GetTickCount64" { return 0; }
    return 255;
}
