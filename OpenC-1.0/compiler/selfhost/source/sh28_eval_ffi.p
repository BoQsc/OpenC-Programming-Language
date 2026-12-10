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

