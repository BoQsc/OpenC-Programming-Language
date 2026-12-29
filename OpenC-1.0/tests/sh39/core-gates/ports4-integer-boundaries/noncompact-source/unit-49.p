import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe text sh39_resources_join(text root, text relative) {
    DBuffer result = d_buffer_create(text.byte_length(root) + text.byte_length(relative) + 2);
    if result.data == null { return ""; }
    d_put(result, root); d_put(result, "/"); d_put(result, relative);
    return d_buffer_text(result);
}

unsafe bool sh39_resources_options(ref text root, ref bool check) {
    text selected = "."; bool checking = false; bool rooted = false;
    usize index = 2;
    while index < process.argument_count() {
        text argument = process.argument(index);
        if argument == "--check" && !checking { checking = true; }
        else if starts_with_ascii(argument, 0, "--root=") && !rooted && text.byte_length(argument) > 7 {
            selected = project_slice(argument, 7, text.byte_length(argument) - 7); rooted = true;
        } else { return false; }
        index = index + 1;
    }
    root = selected; check = checking; return true;
}

bool sh39_resources_relative(text relative) {
    usize length = text.byte_length(relative);
    if length == 0 || length > 1024 { return false; }
    usize start = 0; usize index = 0;
    while index <= length {
        u8 value = byte_at_or_zero(relative, index);
        if index == length || value == 47 {
            usize count = index - start;
            if count == 0 || (count == 1 && byte_at_or_zero(relative, start) == 46) ||
                (count == 2 && byte_at_or_zero(relative, start) == 46 && byte_at_or_zero(relative, start + 1) == 46) { return false; }
            start = index + 1;
        } else if !((value >= 65 && value <= 90) || (value >= 97 && value <= 122) ||
            (value >= 48 && value <= 57) || value == 46 || value == 95 || value == 45) { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_resources_safe(text root, text relative, bool output) {
    if !sh39_resources_relative(relative) { return false; }
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize attributes;
    status found = sh28_platform_symbol(kernel, "GetFileAttributesW", out attributes);
    if !found.ok { return false; }
    text full = sh39_resources_join(root, relative);
    if text.byte_length(full) == 0 { return false; }
    DBuffer prefix = d_buffer_create(text.byte_length(full) + 1);
    ptr byte prefix_owner = reinterpret(ptr byte, &prefix); scope d_buffer_destroy_owner(prefix_owner);
    usize index = 0;
    while index <= text.byte_length(full) {
        u8 value = byte_at_or_zero(full, index);
        if index == text.byte_length(full) || value == 47 || value == 92 {
            if prefix.length != 0 && d_buffer_text(prefix) != "." &&
                !(prefix.length == 2 && byte_at_or_zero(d_buffer_text(prefix), 1) == 58) {
                ptr byte wide = sh28_platform_utf16(d_buffer_text(prefix));
                if wide == null { return false; }
                usize[1] arguments = {sh28_platform_word(wide)};
                usize bits = sh28_platform_call(attributes, reinterpret(ptr byte, &arguments), 1) & 4294967295;
                memory.free(wide);
                if bits == 4294967295 {
                    if !output { return false; }
                } else if (bits & 1024) != 0 { return false; }
            }
        }
        if index < text.byte_length(full) { d_put_byte(prefix, value); }
        index = index + 1;
    }
    return prefix.ok;
}

unsafe bool sh39_resources_read(text root, text relative, usize limit, ref DBuffer output) {
    if !sh39_resources_safe(root, relative, false) { io.error("unsafe/missing input: "); io.error(relative); io.error("\n"); return false; }
    ptr byte data; usize length;
    status loaded = cli_coff_read_bounded_object(sh39_resources_join(root, relative), limit, out data, out length);
    if !loaded.ok { io.error("cannot read input: "); io.error(relative); io.error("\n"); return false; }
    scope memory.free(data);
    d_put_raw(output, data, length);
    return output.ok;
}

unsafe bool sh39_resources_normalize(ref DBuffer input, ref DBuffer output) {
    usize at = 0;
    if input.length >= 3 && *input.data == cast(byte, 239) &&
        *(input.data + 1) == cast(byte, 187) && *(input.data + 2) == cast(byte, 191) { at = 3; }
    while at < input.length {
        u8 value = cast(u8, *(input.data + at));
        if value == 0 { return false; }
        if value == 13 {
            d_put_byte(output, 10);
            if at + 1 < input.length && *(input.data + at + 1) == cast(byte, 10) { at = at + 1; }
        } else { d_put_byte(output, value); }
        at = at + 1;
    }
    if !output.ok { return false; }
    ptr byte wide = sh28_platform_utf16(d_buffer_text(output));
    if wide == null { return false; }
    memory.free(wide); return true;
}

unsafe bool sh39_resources_publish(text root, text relative, ref DBuffer output, bool check) {
    if !output.ok || output.data == null || !sh39_resources_safe(root, relative, true) { return false; }
    if check {
        ptr byte saved; usize length;
        status loaded = cli_coff_read_bounded_object(sh39_resources_join(root, relative), output.capacity, out saved, out length);
        if loaded.ok {
            bool equal = length == output.length;
            usize index = 0;
            while equal && index < length {
                if *(saved + index) != *(output.data + index) { equal = false; }
                index = index + 1;
            }
            memory.free(saved);
            if equal { return true; }
        }
        io.error("stale generated output: "); io.error(relative); io.error("\n"); return false;
    }
    text target = sh39_resources_join(root, relative);
    cli_release_ensure_directory(path.directory(target));
    status written = file.write_bytes(target, output.data, output.length);
    if !written.ok { io.error("cannot write generated output: "); io.error(relative); io.error("\n"); }
    return written.ok;
}

unsafe TextSpan sh39_resources_field(text object, text field) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(object, state, 123) { return TextSpan{start = 0, length = 0}; }
    while !state.failed {
        project_json_skip_space(object, state);
        if byte_at_or_zero(object, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(object, state);
        if !project_json_take(object, state, 58) { break; }
        project_json_skip_space(object, state);
        usize start = state.cursor;
        project_json_skip_value(object, state);
        if state.failed { break; }
        if project_slice(object, key.start, key.length) == field {
            return TextSpan{start = start, length = state.cursor - start};
        }
        project_json_skip_space(object, state);
        if byte_at_or_zero(object, state.cursor) != 44 { break; }
        state.cursor = state.cursor + 1;
    }
    return TextSpan{start = 0, length = 0};
}

unsafe bool sh39_resources_string(text object, text field, ref DBuffer output) {
    TextSpan span = sh39_resources_field(object, field);
    return span.length != 0 && lsp_decode_json_string(object, span, output);
}

unsafe void sh39_resources_indent(ref DBuffer output, usize depth) {
    usize index = 0;
    while index < depth * 2 { d_put(output, " "); index = index + 1; }
}

unsafe void sh39_resources_pretty(text compact, ref DBuffer output) {
    usize depth = 0; usize index = 0; bool quoted = false; bool escaped = false;
    while index < text.byte_length(compact) {
        u8 value = byte_at_or_zero(compact, index);
        if quoted {
            d_put_byte(output, value);
            if escaped { escaped = false; }
            else if value == 92 { escaped = true; }
            else if value == 34 { quoted = false; }
        } else if value == 34 { quoted = true; d_put_byte(output, value); }
        else if value == 123 || value == 91 {
            d_put_byte(output, value); depth = depth + 1;
            if byte_at_or_zero(compact, index + 1) != 125 && byte_at_or_zero(compact, index + 1) != 93 {
                d_put(output, "\n"); sh39_resources_indent(output, depth);
            }
        } else if value == 125 || value == 93 {
            depth = depth - 1;
            if byte_at_or_zero(compact, index - 1) != 123 && byte_at_or_zero(compact, index - 1) != 91 {
                d_put(output, "\n"); sh39_resources_indent(output, depth);
            }
            d_put_byte(output, value);
        } else if value == 44 { d_put(output, ",\n"); sh39_resources_indent(output, depth); }
        else if value == 58 { d_put(output, ": "); }
        else { d_put_byte(output, value); }
        index = index + 1;
    }
    d_put(output, "\n");
}
