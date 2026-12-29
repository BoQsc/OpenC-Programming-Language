import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh28_hosted_call(ref Sh28Session session, ref IrContext context,
    usize instruction, ptr byte destination) {
    DCompilerCallSpan call = native_runtime_call_span(context,
        read_record_field(context.instruction_detail, instruction, 0),
        read_record_field(context.instruction_detail, instruction, 1),
        read_record_field(context.instruction_detail, instruction, 2));
    text name = project_slice(call.source, call.start, call.length);
    if starts_with_ascii(name, 0, "system.") { name = project_slice(name, 7, text.byte_length(name) - 7); }
    usize count = d_operand_count(context, instruction);
    ptr byte a = sh28_value(session, 0); ptr byte b = sh28_value(session, 0); ptr byte c = sh28_value(session, 0);
    if count > 0 { a = sh28_value(session, d_operand_value(context, instruction, 0)); }
    if count > 1 { b = sh28_value(session, d_operand_value(context, instruction, 1)); }
    if count > 2 { c = sh28_value(session, d_operand_value(context, instruction, 2)); }
    if name == "io.print" || name == "io.println" {
        sh28_format(session, a, session.output); if name == "io.println" { d_put(session.output, "\n"); }
        if session.stream_output && session.output.ok {
            if session.output.length > 1048576 - session.streamed_output_bytes { session.output.ok = false; return false; }
            io.print(d_buffer_text(session.output)); session.streamed_output_bytes = session.streamed_output_bytes + session.output.length; session.output.length = 0;
        }
        return session.output.ok;
    }
    if name == "io.error" {
        d_put(session.error_output, sh28_text(a));
        if session.stream_output && session.error_output.ok {
            if session.error_output.length > 1048576 - session.streamed_error_bytes { session.error_output.ok = false; return false; }
            io.error(d_buffer_text(session.error_output)); session.streamed_error_bytes = session.streamed_error_bytes + session.error_output.length; session.error_output.length = 0;
        }
        return session.error_output.ok;
    }
    if name == "text.length" { write_record_field(destination, 0, 0, text.length(sh28_text(a))); return true; }
    if name == "text.byte_at_unchecked" {
        text string = sh28_text(a); usize index = sh28_word(b);
        if index >= text.byte_length(string) { return false; }
        write_record_field(destination, 0, 0, cast(usize, text.byte_at_unchecked(string, index))); return true;
    }
    if name == "text.byte_at" {
        text string = sh28_text(a); usize index = sh28_word(b);
        if index >= text.byte_length(string) { sh28_hosted_status(destination, -4); }
        else { write_record_field(sh28_deref(c), 0, 0, cast(usize, text.byte_at_unchecked(string, index))); } return true;
    }
    if name == "text.slice" {
        text sliced; status result = text.slice(sh28_text(a), sh28_word(b), sh28_word(c), out sliced);
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, result.code)));
        if result.ok { sh28_set_text(session, sh28_deref(sh28_value(session, d_operand_value(context, instruction, 3))), sliced); }
        return true;
    }
    if name == "text.trim" { sh28_set_text(session, destination, text.trim(sh28_text(a))); return true; }
    if name == "text.concat" {
        DBuffer buffer = d_buffer_create(text.byte_length(sh28_text(a)) + text.byte_length(sh28_text(b)) + 1);
        ptr byte buffer_cleanup_owner = reinterpret(ptr byte, &buffer); scope d_buffer_destroy_owner(buffer_cleanup_owner); d_put(buffer, sh28_text(a)); d_put(buffer, sh28_text(b));
        sh28_set_text(session, destination, d_buffer_text(buffer)); return buffer.ok;
    }
    if name == "text.copy_utf8_unchecked" {
        text.copy_utf8_unchecked(resolution_pointer_decode(sh28_word(a)), sh28_text(b)); return true;
    }
    if name == "text.copy_utf8_slice_unchecked" {
        usize length = sh28_word(sh28_value(session, d_operand_value(context, instruction, 3)));
        text.copy_utf8_slice_unchecked(resolution_pointer_decode(sh28_word(a)), sh28_text(b), sh28_word(c), length); return true;
    }
    if name == "path.absolute" {
        text value = sh28_text(a);
        usize first = cast(usize, byte_at_or_zero(value, 0));
        bool letter = (first >= 65 && first <= 90) || (first >= 97 && first <= 122);
        usize separator = cast(usize, byte_at_or_zero(value, 2));
        if first == 47 || first == 92 || (letter && text.byte_length(value) > 2 &&
            byte_at_or_zero(value, 1) == 58 && (separator == 47 || separator == 92)) {
            write_record_field(destination, 0, 0, 1);
        } return true;
    }
    if name == "path.normalize" { sh28_set_text(session, destination, path.join("", sh28_text(a))); return true; }
    if name == "process.run" {
        i32 exit_code; text output; status result = process.run(sh28_text(a), out exit_code, out output);
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, result.code)));
        if result.ok {
            write_record_field(sh28_deref(b), 0, 0, sh28_bits(cast(i64, exit_code)));
            sh28_set_text(session, sh28_deref(c), output);
        } return true;
    }
    if name == "file.write_bytes" {
        status result = file.write_bytes(sh28_text(a), resolution_pointer_decode(sh28_word(b)), sh28_word(c));
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, result.code))); return true;
    }
    if name == "file.read_bytes_raw" {
        ptr byte data; usize length;
        status result = file.read_bytes_raw(sh28_text(a), out data, out length);
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, result.code)));
        if result.ok {
            ptr byte owned = sh28_allocate(session, length);
            if owned != null { text.copy_utf8_unchecked(owned, text.from_utf8(data, length)); }
            memory.free(data); if owned == null { return false; }
            write_record_field(sh28_deref(b), 0, 0, resolution_pointer_encode(owned));
            write_record_field(sh28_deref(c), 0, 0, length);
        } return true;
    }
    if name == "text.scalar_at" {
        text string = sh28_text(a); usize wanted = sh28_word(b);
        usize byte_index = 0; usize scalar_index = 0;
        usize selected = 0; bool found = false;
        while byte_index < text.byte_length(string) {
            usize first = cast(usize, byte_at_or_zero(string, byte_index));
            usize scalar = first; usize size = 1; usize minimum = 0;
            if first >= 194 && first <= 223 { scalar = first & 31; size = 2; minimum = 128; }
            else if first >= 224 && first <= 239 { scalar = first & 15; size = 3; minimum = 2048; }
            else if first >= 240 && first <= 244 { scalar = first & 7; size = 4; minimum = 65536; }
            else if first >= 128 { sh28_hosted_status(destination, -3); return true; }
            if size > text.byte_length(string) - byte_index { sh28_hosted_status(destination, -3); return true; }
            usize continuation = 1;
            while continuation < size {
                usize octet = cast(usize, byte_at_or_zero(string, byte_index + continuation));
                if octet < 128 || octet > 191 { sh28_hosted_status(destination, -3); return true; }
                scalar = scalar * 64 + (octet & 63); continuation = continuation + 1;
            }
            if scalar < minimum || scalar > 1114111 || (scalar >= 55296 && scalar <= 57343) { sh28_hosted_status(destination, -3); return true; }
            // Validate the entire view before publishing an out value. The
            // native provider also rejects malformed UTF-8 after the selected
            // scalar, and a failure must leave the out record untouched.
            if scalar_index == wanted { selected = scalar; found = true; }
            byte_index = byte_index + size; scalar_index = scalar_index + 1;
        }
        if found { write_record_field(sh28_deref(c), 0, 0, selected); return true; }
        sh28_hosted_status(destination, -4); return true;
    }
    if name == "text.byte_length" { write_record_field(destination, 0, 0, text.byte_length(sh28_text(a))); return true; }
    if name == "text.equal" { if text.equal(sh28_text(a), sh28_text(b)) { write_record_field(destination, 0, 0, 1); } return true; }
    if name == "text.compare" { write_record_field(destination, 0, 0, sh28_bits(cast(i64, sh28_compare_text(sh28_text(a), sh28_text(b))))); return true; }
    if name == "text.from_utf8" { sh28_set_text(session, destination, text.from_utf8(resolution_pointer_decode(sh28_word(a)), sh28_word(b))); return true; }
    if name == "path.join" { sh28_set_text(session, destination, path.join(sh28_text(a), sh28_text(b))); return true; }
    if name == "path.directory" { sh28_set_text(session, destination, path.directory(sh28_text(a))); return true; }
    if name == "process.argument_count" { write_record_field(destination, 0, 0, process.argument_count() - session.argument_first); return true; }
    if name == "process.exit" {
        if count != 1 { sh28_error(session, "error[OPENC-CALL-ARITY]: process.exit requires one i32 exit code"); return false; }
        if !session.stream_output { sh28_error(session, "error[SH37-MODE]: process.exit requires a native program or CLI session"); return false; }
        if !session.output.ok || !session.error_output.ok || session.output.length > 1048576 - session.streamed_output_bytes || session.error_output.length > 1048576 - session.streamed_error_bytes { return false; }
        io.print(d_buffer_text(session.output)); io.error(d_buffer_text(session.error_output));
        usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { sh28_error(session, "error[OPENC-PROCESS-EXIT]: operating-system process termination is unavailable"); return false; }
        usize address; status resolved = sh28_platform_symbol(kernel, "ExitProcess", out address);
        if !resolved.ok { sh28_platform_library_close(kernel); sh28_error(session, "error[OPENC-PROCESS-EXIT]: operating-system process termination is unavailable"); return false; }
        usize[1] arguments = {sh28_word(a) & 4294967295}; sh28_platform_call(address, reinterpret(ptr byte, &arguments), 1); sh28_platform_library_close(kernel);
        sh28_error(session, "error[OPENC-PROCESS-EXIT]: operating-system process termination returned unexpectedly"); return false;
    }
    if name == "process.argument" {
        usize index = sh28_word(a); if index >= process.argument_count() - session.argument_first { return false; }
        sh28_set_text(session, destination, process.argument(session.argument_first + index)); return true;
    }
    if name == "process.current_directory" { sh28_set_text(session, destination, process.current_directory()); return true; }
    if name == "process.executable_path" { sh28_set_text(session, destination, process.executable_path()); return true; }
    if name == "process.executable_directory" { sh28_set_text(session, destination, process.executable_directory()); return true; }
    if name == "process.monotonic_milliseconds" { write_record_field(destination, 0, 0, process.monotonic_milliseconds()); return true; }
    if name == "file.write_text" {
        status written = file.write_text(sh28_text(a), sh28_text(b)); write_record_field(destination, 0, 0, sh28_bits(cast(i64, written.code))); return true;
    }
    if name == "file.read_text" || name == "file.read_text_cached" || name == "file.read_bytes" {
        text loaded; status read = file.read_text(sh28_text(a), out loaded);
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, read.code)));
        if read.ok { sh28_set_text(session, sh28_deref(b), loaded); } return true;
    }
    if name == "memory.alloc" {
        ptr byte data = sh28_allocate(session, sh28_word(a));
        write_record_field(destination, 0, 0, resolution_pointer_encode(data)); return data != null;
    }
    if name == "memory.free" {
        return sh28_release_allocation(session, sh28_word(a));
    }
    if name == "memory.load_usize" {
        usize word = 0;
        if read_record_field(a, 0, 3) != 0 { word = sh28_word(a); }
        else { word = read_usize(resolution_pointer_decode(sh28_word(a)), 0); }
        write_record_field(destination, 0, 0, word); return true;
    }
    if name == "memory.store_usize" {
        if read_record_field(a, 0, 3) != 0 { write_record_field(sh28_deref(a), 0, 0, sh28_word(b)); }
        else { write_usize(resolution_pointer_decode(sh28_word(a)), 0, sh28_word(b)); } return true;
    }
    d_put(session.diagnostic, "error[OPENC-CAPABILITY-UNAVAILABLE-001]: operation is unavailable in this execution context: ");
    d_put(session.diagnostic, name);
    d_put(session.diagnostic, "; check the public API contract, imports and supported execution modes"); return false;
}

// Native text comparison is lexicographic on UTF-8 bytes; valid UTF-8 preserves
// scalar ordering. Keep the Hosted bridge available in the seed compiler too.
i32 sh28_compare_text(text left, text right) {
    usize index = 0;
    usize a = text.byte_length(left); usize b = text.byte_length(right);
    while index < a && index < b {
        u8 x = byte_at_or_zero(left, index); u8 y = byte_at_or_zero(right, index);
        if x < y { return -1; } if x > y { return 1; } index = index + 1;
    }
    if a < b { return -1; } if a > b { return 1; } return 0;
}
