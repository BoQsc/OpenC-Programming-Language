import system.file;
import system.memory;
import system.path;
import system.text;

// First-party Hosted runtime C aliases. Public library wrapper bodies are
// still parsed, checked and executed as Core IR; only these runtime leaves
// bridge to the same Hosted operations used by native programs.
text sh28_hosted_alias(text name) {
    if name == "oc_text_trim" { return "text.trim"; }
    if name == "oc_text_concat" { return "text.concat"; }
    if name == "oc_text_slice" { return "text.slice"; }
    if name == "oc_io_print_text" || name == "oc_io_print_i64" || name == "oc_io_print_u64" || name == "oc_io_print_bool" { return "io.print"; }
    if name == "oc_io_println_text" { return "io.println"; }
    if name == "oc_io_error_text" { return "io.error"; }
    if name == "oc_memory_release" { return "memory.free"; }
    if name == "oc_text_scalar_length" { return "text.length"; }
    if name == "oc_text_scalar_at" { return "text.scalar_at"; }
    if name == "oc_text_byte_length" { return "text.byte_length"; }
    if name == "oc_text_byte_at" { return "text.byte_at"; }
    if name == "oc_text_copy_utf8_unchecked" { return "text.copy_utf8_unchecked"; }
    if name == "oc_text_copy_utf8_slice_unchecked" { return "text.copy_utf8_slice_unchecked"; }
    if name == "oc_text_equal" { return "text.equal"; }
    if name == "oc_text_compare" { return "text.compare"; }
    if name == "oc_text_from_utf8_view" { return "text.from_utf8"; }
    if name == "oc_path_is_absolute" { return "path.absolute"; }
    if name == "oc_process_argument_count" { return "process.argument_count"; }
    if name == "oc_process_argument" { return "process.argument"; }
    if name == "oc_process_current_directory" { return "process.current_directory"; }
    if name == "oc_process_executable_directory" { return "process.executable_directory"; }
    if name == "oc_process_executable_path" { return "process.executable_path"; }
    if name == "oc_process_run" { return "process.run"; }
    if name == "oc_file_write_bytes" { return "file.write_bytes"; }
    return "";
}
bool sh28_hosted_external_name(text name) {
    return text.byte_length(sh28_hosted_alias(name)) != 0 || name == "oc_memory_allocate" || name == "oc_memory_copy" || name == "oc_memory_move" ||
        name == "oc_memory_clear" || name == "oc_path_join" || name == "oc_text_to_utf8" || name == "oc_text_from_owned_bytes" ||
        name == "oc_file_read_bytes" || name == "oc_file_read_bytes_raw" || name == "oc_file_open_read" || name == "oc_file_open_write" || name == "oc_file_read_all" ||
        name == "oc_file_write_all" || name == "oc_file_flush" || name == "oc_file_close";
}
unsafe bool sh28_hosted_alias_call(ref Sh28Session session, ref IrContext context, text name,
    ptr byte arguments, usize count, ptr byte destination) {
    IrContext call = sh28_context_clone(context);
    ptr byte instruction = memory.alloc(record_stride()); ptr byte detail = memory.alloc(record_stride());
    ptr byte operands = memory.alloc((count + 1) * record_stride()); ptr byte origins = memory.alloc((count + 1) * size_of(usize));
    if instruction == null || detail == null || operands == null || origins == null {
        memory.free(instruction); memory.free(detail); memory.free(operands); memory.free(origins); return false;
    }
    usize field = 0;
    while field < 5 { write_record_field(instruction, 0, field, 0); write_record_field(detail, 0, field, 0); field = field + 1; }
    write_record_field(instruction, 0, 3, read_record_field(destination, 0, 2));
    write_record_field(detail, 0, 0, 1); write_record_field(detail, 0, 2, text.byte_length(name)); write_record_field(detail, 0, 4, count);
    usize index = 0;
    while index <= count {
        write_usize(origins, index * size_of(usize), 0);
        write_record_field(operands, index, 0, index); index = index + 1;
    }
    call.source = name; call.instruction_data = ir_pointer_alias(instruction); call.instruction_detail = ir_pointer_alias(detail); call.operand_data = ir_pointer_alias(operands);
    ptr byte saved_values = session.values; ptr byte saved_origins = session.origins; usize saved_capacity = session.value_capacity;
    session.values = arguments; session.origins = origins; session.value_capacity = count + 1;
    bool ok = sh28_hosted_call(session, call, 0, destination);
    session.values = saved_values; session.origins = saved_origins; session.value_capacity = saved_capacity;
    memory.free(instruction); memory.free(detail); memory.free(operands); memory.free(origins); return ok;
}
unsafe bool sh28_hosted_resource(ref Sh28Session session, ref IrContext context, ptr byte value) {
    value = sh28_deref(value); usize type_id = read_record_field(value, 0, 2);
    if read_record_field(value, 0, 0) != 0 { return true; }
    usize owner = c_named_type_symbol(context, type_id); usize field = ir_first_aggregate_field(context, owner); usize count = 0;
    while field < context.symbols.length { count = count + 1; field = ir_next_aggregate_field(context, field); }
    if count == 0 { return false; }
    ptr byte fields = sh28_allocate(session, count * record_stride()); if fields == null { return false; }
    field = ir_first_aggregate_field(context, owner); usize index = 0;
    while field < context.symbols.length {
        sh28_zero(fields + index * record_stride(), read_record_field(context.symbol_data, field, 4));
        write_record_field(fields + index * record_stride(), 0, 4, field + 1);
        index = index + 1; field = ir_next_aggregate_field(context, field);
    }
    write_record_field(value, 0, 0, resolution_pointer_encode(fields)); write_record_field(value, 0, 1, count); return true;
}
unsafe bool sh28_hosted_bytes(ref Sh28Session session, ref IrContext context, ptr byte value, ptr byte data, usize length) {
    if !sh28_hosted_resource(session, context, value) { return false; }
    ptr byte data_field = sh28_find_field(context, sh28_deref(value), "data", 0);
    ptr byte length_field = sh28_find_field(context, sh28_deref(value), "length", 0);
    if data_field == null || length_field == null { return false; }
    write_record_field(data_field, 0, 0, resolution_pointer_encode(data)); write_record_field(length_field, 0, 0, length); return true;
}
unsafe bool sh28_hosted_external(ref Sh28Session session, ref IrContext context, text name,
    ptr byte arguments, usize count, ptr byte destination) {
    if name == "oc_memory_allocate" {
        if count != 2 { return false; }
        usize size = sh28_word(arguments); usize alignment = sh28_word(arguments + record_stride());
        if alignment == 0 || (alignment & (alignment - 1)) != 0 {
            sh28_error(session, "error[OPENC-MEM-ALIGNMENT-001]: allocation alignment must be a nonzero power of two"); return false;
        }
        if size == 0 { size = 1; }
        if alignment > 16777216 || size > 16777216 - (alignment - 1) {
            sh28_error(session, "error[SH28-LIMIT]: aligned allocation exceeds 16 MiB"); return false;
        }
        ptr byte allocation = sh28_allocate(session, size + alignment - 1);
        if allocation == null { return false; }
        usize address = resolution_pointer_encode(allocation);
        usize aligned = address + ((alignment - (address & (alignment - 1))) & (alignment - 1));
        write_usize(session.allocation_views, (session.allocation_count - 1) * size_of(usize), aligned);
        write_record_field(destination, 0, 0, aligned); return true;
    }
    text alias = sh28_hosted_alias(name);
    if text.byte_length(alias) != 0 {
        if name == "oc_file_write_bytes" && count == 3 && sh28_word(arguments + record_stride()) == 0 && sh28_word(arguments + 2 * record_stride()) != 0 {
            sh28_hosted_status(destination, -10); return true;
        }
        bool ok = sh28_hosted_alias_call(session, context, alias, arguments, count, destination);
        if ok && sh28_word(destination) == 1 {
            if name == "oc_file_write_bytes" || name == "oc_process_run" { sh28_hosted_status(destination, -8); }
            if name == "oc_text_scalar_at" || name == "oc_text_byte_at" { sh28_hosted_status(destination, -4); }
        }
        return ok;
    }
    ptr byte a = arguments; ptr byte b = arguments + record_stride(); ptr byte c = arguments + 2 * record_stride();
    if name == "oc_memory_copy" || name == "oc_memory_move" || name == "oc_memory_clear" {
        if count < 2 { return false; }
        ptr byte output = resolution_pointer_decode(sh28_word(a)); usize length = sh28_word(b); ptr byte input = null;
        if name != "oc_memory_clear" { if count != 3 { return false; } input = resolution_pointer_decode(sh28_word(b)); length = sh28_word(c); }
        if length > 16777216 || (output == null && length != 0) || (input == null && length != 0 && name != "oc_memory_clear") { return false; }
        usize index = 0;
        if name == "oc_memory_move" && resolution_pointer_encode(output) > resolution_pointer_encode(input) {
            index = length; while index != 0 { index = index - 1; *(output + index) = *(input + index); }
        } else {
            while index < length { if name == "oc_memory_clear" { *(output + index) = cast(byte, 0); } else { *(output + index) = *(input + index); } index = index + 1; }
        } return true;
    }
    if name == "oc_path_join" || name == "oc_text_to_utf8" {
        text string = sh28_text(a); ptr byte output = b;
        if name == "oc_path_join" {
            if count != 3 { return false; }
            text right = sh28_text(b);
            // A rooted right operand replaces the base. Preserve its spelling
            // before publishing the independent owned Bytes allocation below.
            if byte_at_or_zero(right, 0) == 47 || byte_at_or_zero(right, 0) == 92 { string = right; }
            else { string = path.join(string, right); }
            output = c;
        }
        else if count != 2 { return false; }
        usize length = text.byte_length(string); ptr byte data = sh28_allocate(session, length); if data == null { return false; }
        text.copy_utf8_unchecked(data, string); return sh28_hosted_bytes(session, context, output, data, length);
    }
    if name == "oc_text_from_owned_bytes" {
        if count != 2 { return false; }
        ptr byte data_field = sh28_find_field(context, sh28_deref(a), "data", 0);
        ptr byte length_field = sh28_find_field(context, sh28_deref(a), "length", 0);
        if data_field == null || length_field == null { return false; }
        text string = text.from_utf8(resolution_pointer_decode(sh28_word(data_field)), sh28_word(length_field));
        // Strict UTF-8 is validated with the same Windows conversion used by
        // the first-party Windows bridge; decoded text is an owned copy.
        Sh28EvalWindowsText checked = sh28_eval_windows_convert(session, sh28_word(data_field), sh28_word(length_field), true);
        if checked.error != 0 { sh28_hosted_status(destination, -3); return true; }
        sh28_release_allocation(session, resolution_pointer_encode(checked.data));
        sh28_set_text(session, sh28_deref(b), string); return session.valid;
    }
    if name == "oc_file_read_bytes" || name == "oc_file_read_bytes_raw" {
        usize expected = 2; if name == "oc_file_read_bytes_raw" { expected = 3; }
        if count != expected { return false; }
        ptr byte data; usize length;
        status read = sh28_hosted_read_path(session, sh28_text(a), out data, out length);
        sh28_hosted_status(destination, read.code);
        if !read.ok { return session.valid; }
        if name == "oc_file_read_bytes" { return sh28_hosted_bytes(session, context, b, data, length); }
        write_record_field(sh28_deref(b), 0, 0, resolution_pointer_encode(data));
        write_record_field(sh28_deref(c), 0, 0, length); return true;
    }
    return sh28_hosted_file_call(session, context, name, arguments, count, destination);
}
