import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Win64 first-party bridge inventory v1: integer, enum, bool and raw-pointer
// results/parameters, plus scalar ref/out arguments. A rejected signature is
// diagnosed before loading a library. Floating/aggregate ABI is not advertised.
unsafe bool sh28_ffi_scalar(ref IrContext context, usize type_id) {
    if type_id >= context.types.length { return false; }
    usize kind = read_record_field(context.type_data, type_id, 0);
    if kind == 1 || kind == 2 || kind == 3 || kind == 5 || kind == 6 || kind == 13 { return true; }
    if kind == 9 {
        usize symbol = c_named_type_symbol(context, type_id);
        return symbol < context.symbols.length && read_record_field(context.symbol_data, symbol, 0) == resolution_symbol_enum();
    }
    return false;
}
text sh28_ffi_library(usize index) {
    if index == 0 { return "kernel32.dll"; }
    if index == 1 { return "user32.dll"; }
    if index == 2 { return "gdi32.dll"; }
    if index == 3 { return "advapi32.dll"; }
    if index == 4 { return "shell32.dll"; }
    if index == 5 { return "ole32.dll"; }
    if index == 6 { return "combase.dll"; }
    if index == 7 { return "ntdll.dll"; }
    return "ucrtbase.dll";
}

usize sh28_external_hosted_arity(text name) {
    if name == "oc_process_argument_count" || name == "oc_process_current_directory" || name == "oc_process_executable_directory" || name == "oc_process_executable_path" { return 0; }
    if name == "oc_io_print_text" || name == "oc_io_println_text" || name == "oc_io_print_i64" || name == "oc_io_print_u64" || name == "oc_io_print_bool" || name == "oc_io_error_text" || name == "oc_memory_release" || name == "oc_text_trim" || name == "oc_text_byte_length" || name == "oc_path_is_absolute" || name == "oc_file_flush" || name == "oc_file_close" { return 1; }
    if name == "oc_memory_allocate" || name == "oc_memory_clear" || name == "oc_text_concat" || name == "oc_text_scalar_length" || name == "oc_text_copy_utf8_unchecked" || name == "oc_text_equal" || name == "oc_text_compare" || name == "oc_text_from_utf8_view" || name == "oc_process_argument" || name == "oc_text_to_utf8" || name == "oc_text_from_owned_bytes" || name == "oc_file_read_bytes" || name == "oc_file_open_read" || name == "oc_file_read_all" || name == "oc_file_write_all" { return 2; }
    if name == "oc_memory_copy" || name == "oc_memory_move" || name == "oc_text_scalar_at" || name == "oc_text_byte_at" || name == "oc_process_run" || name == "oc_file_write_bytes" || name == "oc_path_join" || name == "oc_file_read_bytes_raw" || name == "oc_file_open_write" { return 3; }
    if name == "oc_text_slice" || name == "oc_text_copy_utf8_slice_unchecked" { return 4; }
    return 255;
}

usize sh28_external_windows_arity(text name) {
    usize kind = sh28_eval_windows_kind(name);
    if kind == 4 { return 0; }
    if kind == 3 || kind == 7 || kind == 8 { return 1; }
    if kind == 6 { return 2; }
    if kind == 1 || kind == 5 || kind == 9 { return 3; }
    if kind == 2 { return 4; }
    if kind == 10 { return 5; }
    return 255;
}

unsafe bool sh28_external_bridge_type(ref IrContext context, usize type_id, bool hosted) {
    if type_id >= context.types.length { return false; }
    type_id = native_representation_type(context, type_id);
    if read_record_field(context.type_data, type_id, 0) == 12 { type_id = native_representation_type(context, read_record_field(context.type_data, type_id, 1)); }
    if sh28_ffi_scalar(context, type_id) || type_id == semantic_type_status() { return true; }
    if read_record_field(context.type_data, type_id, 0) == 7 { return true; }
    if !hosted { return false; }
    usize symbol = c_named_type_symbol(context, type_id);
    if symbol >= context.symbols.length { return false; }
    usize module = read_record_field(context.detail_data, symbol, 0);
    return (project_module_is(context.project_source, context.module_data, module, "system.memory") && d_symbol_name_is(context, symbol, "Bytes")) ||
        (project_module_is(context.project_source, context.module_data, module, "system.file") && d_symbol_name_is(context, symbol, "File"));
}

unsafe bool sh28_external_capability_error(ref Sh28Session session, text name, text reason) {
    sh28_error(session, "error[OPENC-CAPABILITY-ABI-001]: external '"); d_put(session.diagnostic, name);
    d_put(session.diagnostic, "' cannot execute in this mode: "); d_put(session.diagnostic, reason);
    return false;
}

unsafe bool sh28_external_preflight(ref Sh28Session session, ref IrContext context, usize target, usize count) {
    if target >= context.symbols.length { return sh28_external_capability_error(session, "<invalid target>", "the resolved declaration is missing"); }
    CExternalLinkSpan link = c_external_link_span(context, target);
    if !link.found { return true; }
    text source = d_symbol_source(context, target); text name = project_slice(source, link.start, link.length);
    if count != ir_parameter_count(context, target) { return sh28_external_capability_error(session, name, "argument count does not match the declaration"); }
    if name == "ExitProcess" && !session.stream_output { return sh28_external_capability_error(session, name, "process exit is available only in CLI or native execution, not a captured interactive session"); }
    bool hosted = sh28_hosted_external_name(name); bool windows = sh28_eval_windows_name(name);
    usize expected = 255;
    if hosted { expected = sh28_external_hosted_arity(name); }
    else if windows { expected = sh28_external_windows_arity(name); }
    else {
        usize signature_id = sh38_system_id(name);
        if signature_id < sh38_system_count() { Sh38SystemApi api = sh38_system_api(signature_id); expected = api.arity; }
        else { expected = native_kernel32_arity(name); }
    }
    if expected != 255 && expected != count { return sh28_external_capability_error(session, name, "the declaration has the wrong argument count for the supported system ABI; use the documented library signature"); }
    if (hosted || windows) && expected == 255 { return sh28_external_capability_error(session, name, "this runtime alias has no implemented bridge"); }
    usize result_type = read_record_field(context.symbol_data, target, 4);
    bool result_supported = sh28_ffi_scalar(context, result_type);
    if hosted || windows { result_supported = sh28_external_bridge_type(context, result_type, hosted); }
    if !result_supported { return sh28_external_capability_error(session, name, "floating-point or aggregate returns are not supported by this execution mode; match the documented scalar ABI or use a supported library API"); }
    if count > 16 { return sh28_external_capability_error(session, name, "at most 16 scalar ABI arguments are supported"); }
    usize index = 0;
    while index < count {
        usize parameter = ir_parameter_at(context, target, index);
        if parameter >= context.symbols.length { return sh28_external_capability_error(session, name, "a parameter declaration is missing"); }
        usize type_id = read_record_field(context.symbol_data, parameter, 4);
        if read_record_field(context.type_data, type_id, 0) == 12 { type_id = read_record_field(context.type_data, type_id, 1); }
        bool supported = sh28_ffi_scalar(context, type_id);
        if hosted || windows { supported = sh28_external_bridge_type(context, type_id, hosted); }
        if !supported { return sh28_external_capability_error(session, name, "floating-point, managed-array or aggregate arguments need a dedicated bridge; use a supported library operation or a scalar ABI that explicitly accepts owned native buffers"); }
        index = index + 1;
    }
    if hosted || windows { return true; }
    if session.windows_get_last_error == 0 || session.windows_set_last_error == 0 { return sh28_external_capability_error(session, name, "the Windows execution bridge is not initialized"); }
    usize approved = sh38_system_id(name); usize address = 0;
    if approved < sh38_system_count() { address = sh38_system_resolve(session, approved); }
    else { address = sh38_system_resolve_legacy(session, name); }
    if address == 0 { return sh28_external_capability_error(session, name, "no matching export exists in the supported System32 libraries; check the external name or use a supported library API"); }
    return true;
}

unsafe bool sh28_external_instruction_preflight(ref Sh28Session session, ref IrContext context, usize instruction) {
    if instruction >= context.instructions.length { return false; }
    if read_record_field(context.instruction_data, instruction, 2) != ir_op_call() || read_record_field(context.instruction_detail, instruction, 0) != 3 { return true; }
    usize target = read_record_field(context.instruction_detail, instruction, 1);
    return sh28_external_preflight(session, context, target, d_operand_count(context, instruction));
}

unsafe bool sh28_eval_external(ref Sh28Session session, ref IrContext context, usize target,
    ptr byte arguments, usize count, ptr byte destination) {
    CExternalLinkSpan link = c_external_link_span(context, target);
    if !link.found { sh28_error(session, "error[SH28-ABI]: missing external link name"); return false; }
    text source = d_symbol_source(context, target);
    text name = project_slice(source, link.start, link.length);
    if name == "ExitProcess" && !session.stream_output && project_module_is(context.project_source, context.module_data, read_record_field(context.detail_data, target, 0), "system.process") {
        sh28_error(session, "error[SH37-MODE]: process.exit requires a native program or CLI session"); return false;
    }
    if sh28_hosted_external_name(name) { return sh28_hosted_external(session, context, name, arguments, count, destination); }
    if sh28_eval_windows_name(name) { return sh28_eval_windows(session, name, arguments, count, destination); }
    usize result_type = read_record_field(context.symbol_data, target, 4);
    if !link.found || count > 16 || !sh28_ffi_scalar(context, result_type) {
        sh28_error(session, "error[SH28-ABI]: external signature requires a floating/aggregate ABI bridge"); return false;
    }
    usize index = 0;
    while index < count {
        usize parameter = ir_parameter_at(context, target, index);
        usize expected = read_record_field(context.symbol_data, parameter, 4);
        if read_record_field(context.type_data, expected, 0) == 12 { expected = read_record_field(context.type_data, expected, 1); }
        if !sh28_ffi_scalar(context, expected) { sh28_error(session, "error[SH28-ABI]: external parameter requires an aggregate ABI bridge"); return false; }
        index = index + 1;
    }
    usize approved = sh38_system_id(name);
    if name == "GetLastError" && count == 0 { write_record_field(destination, 0, 0, sh28_eval_windows_error(session)); return true; }
    if name == "SetLastError" && count == 1 { sh28_eval_windows_set_error(session, sh28_word(arguments)); write_record_field(destination, 0, 0, 0); return true; }
    if approved < sh38_system_count() {
        Sh38SystemApi api = sh38_system_api(approved);
        if api.arity != count { sh28_error(session, "error[OPENC-SYSTEM-ABI-001]: approved system function has the wrong argument count"); return false; }
        usize address = sh38_system_resolve(session, approved);
        if address == 0 { d_put(session.diagnostic, "error[OPENC-SYSTEM-API-001]: approved System32 export unavailable: "); d_put(session.diagnostic, name); return false; }
        return sh38_system_invoke(session, context, target, address, arguments, count, destination);
    }
    usize library_index = 0;
    while library_index < 9 {
        usize library;
        status opened = sh28_platform_library_open(sh28_ffi_library(library_index), out library);
        if opened.ok {
            usize address; status resolved = sh28_platform_symbol(library, name, out address);
            if resolved.ok {
                ptr byte packed = memory.alloc(16 * size_of(usize));
                ptr byte references = memory.alloc(16 * size_of(usize));
                ptr byte native_storage = memory.alloc(16 * size_of(usize));
                if packed == null || references == null || native_storage == null {
                    memory.free(packed); memory.free(references); memory.free(native_storage); sh28_platform_library_close(library); return false;
                }
                index = 0;
                while index < count {
                    ptr byte value = arguments + index * record_stride();
                    usize parameter = ir_parameter_at(context, target, index);
                    usize expected = read_record_field(context.symbol_data, parameter, 4);
                    bool reference = read_record_field(context.type_data, expected, 0) == 12 || read_record_field(context.detail_data, parameter, 3) == 1 || read_record_field(value, 0, 3) != 0;
                    usize word = sh28_word(value);
                    write_usize(references, index * size_of(usize), 0);
                    if reference {
                        ptr byte scalar = sh28_deref(value);
                        write_usize(references, index * size_of(usize), resolution_pointer_encode(scalar));
                        write_usize(native_storage, index * size_of(usize), word);
                        word = resolution_pointer_encode(native_storage + index * size_of(usize));
                    }
                    write_usize(packed, index * size_of(usize), word);
                    index = index + 1;
                }
                usize returned = sh28_platform_call(address, packed, count);
                usize last_error = sh28_eval_windows_error(session);
                index = 0;
                while index < count {
                    usize pointer = read_usize(references, index * size_of(usize));
                    if pointer != 0 { write_record_field(resolution_pointer_decode(pointer), 0, 0, read_usize(native_storage, index * size_of(usize))); }
                    index = index + 1;
                }
                memory.free(packed); memory.free(references); memory.free(native_storage);
                sh28_platform_library_close(library);
                usize width = read_record_field(context.type_data, result_type, 3);
                usize kind = read_record_field(context.type_data, result_type, 0);
                if kind == 5 { returned = returned & 255; }
                if width != 0 && width < 64 {
                    usize mask = (cast(usize, 1) << width) - 1; returned = returned & mask;
                    if kind == 2 && returned >= (cast(usize, 1) << (width - 1)) { returned = returned | ~mask; }
                }
                write_record_field(destination, 0, 0, returned);
                sh28_eval_windows_set_error(session, last_error); return true;
            }
            sh28_platform_library_close(library);
        }
        library_index = library_index + 1;
    }
    d_put(session.diagnostic, "error[SH28-ABI]: system DLL export not found: "); d_put(session.diagnostic, name); return false;
}

