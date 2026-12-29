import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
external(c, "WaitForSingleObject") unsafe u32 sh39_capture_wait(usize handle, u32 milliseconds);

external(c, "ResumeThread") unsafe u32 sh39_capture_resume(usize thread);

external(c, "TerminateJobObject") unsafe i32 sh39_capture_kill(usize job, u32 code);

unsafe bool sh39_capture_drain(usize handle, ptr byte buffer, ref DBuffer output, ref bool closed, ref bool progressed) {
    if closed { return true; }
    u32 available = 0;
    if sh39_capture_peek(handle, null, 0, null, &available, null) == 0 {
        u32 error = sh39_capture_error();
        if error == 109 { closed = true; return true; }
        return false;
    }
    if available == 0 { return true; }
    u32 count = available;
    if count > 65536 { count = 65536; }
    u32 received = 0;
    if sh39_capture_read(handle, buffer, count, &received, null) == 0 || received > count { return false; }
    if received == 0 { closed = true; return true; }
    progressed = true;
    usize index = 0;
    while index < received {
        d_put_byte(output, cast(u8, *(buffer + index))); index = index + 1;
    }
    return output.ok;
}

external(c, "GetExitCodeProcess") unsafe i32 sh39_capture_exit(usize handle, ptr u32 code);

external(c, "PeekNamedPipe") unsafe i32 sh39_capture_peek(usize handle, ptr byte buffer, u32 count, ptr u32 received, ptr u32 available, ptr u32 remaining);

external(c, "GetLastError") unsafe u32 sh39_capture_error();

external(c, "ReadFile") unsafe i32 sh39_capture_read(usize handle, ptr byte data, u32 count, ptr u32 received, ptr byte overlapped);

external(c, "CloseHandle") unsafe i32 sh39_capture_close(usize handle);

unsafe usize sh28_platform_call(usize address, ptr byte arguments, usize count) { return 0; }

external(c, "ocw_library_symbol") status win_resources_symbol_runtime(
    usize module, ptr const byte name, out usize address
);

external(c, "ocw_library_close") void win_resources_close_runtime(usize module);

external(c, "ocw_library_load_system") status win_resources_load_runtime(
    ptr const byte name, out usize module
);

unsafe bool sh39_library_mkdir(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[2] arguments = {sh28_platform_word(wide), 0};
    status called = sh39_host_call("CreateDirectoryW", reinterpret(ptr byte, &arguments), 2, returned); return called.ok && returned != 0;
}

unsafe DBuffer sh39_library_read(text filename, usize limit) {
    ptr byte data; usize length;
    status read = cli_coff_read_bounded_object(filename, limit, out data, out length);
    if !read.ok { DBuffer absent = d_buffer_create(1); absent.ok = false; return absent; }
    return DBuffer{data = data, length = length, capacity = length, ok = true};
}

unsafe void d_put_raw(
    ref DBuffer buffer,
    ptr byte source,
    usize length
) {
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_unchecked(
        buffer.data + buffer.length,
        text.from_utf8(source, length)
    );
    buffer.length = buffer.length + length;
}

unsafe usize sh39_library_attributes(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return 4294967295; } scope memory.free(wide);
    usize returned = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status called = sh39_host_call("GetFileAttributesW", reinterpret(ptr byte, &arguments), 1, returned);
    if !called.ok { return 4294967295; } return returned & 4294967295;
}

unsafe bool cli_workflow_sha256(
    text input_path,
    ref DBuffer output
) {
    usize start = output.length;
    DBuffer accelerated = d_buffer_create(65);
    bool hashed = module_cache_compiler_file_hash(input_path, accelerated);
    if hashed {
        d_put(output, d_buffer_text(accelerated));
        d_buffer_destroy(accelerated);
        return output.ok && output.length - start == 64;
    }
    d_buffer_destroy(accelerated);
    ptr byte data;
    usize length;
    status loaded = file.read_bytes_raw(input_path, out data, out length);
    if !loaded.ok { return false; }
    module_cache_digest(data, length, output);
    memory.free(data);
    return output.ok;
}

unsafe text sh39_library_slice(text source, usize start, usize length) {
    return text.from_utf8(sh28_platform_pointer(memory.load_usize(reinterpret(ptr byte, &source))) + start, length);
}

bool starts_with_ascii(text source, usize start, text expected) {
    usize expected_length = text.byte_length(expected);
    usize source_length = text.byte_length(source);
    if start > source_length || expected_length > source_length - start {
        return false;
    }
    usize index = 0;
    while index < expected_length {
        // Both slices are proven in range above. Avoid two checked helper calls
        // per byte in the compiler's hottest identifier/keyword comparison.
        if text.byte_at_unchecked(source, start + index) !=
            text.byte_at_unchecked(expected, index) {
            return false;
        }
        index = index + 1;
    }
    return true;
}

unsafe text sh39_library_raw(text source, text name) {
    JsonState state = JsonState{cursor = 0, failed = false}; if !project_json_take(source, state, 123) { return ""; }
    text result = ""; bool found = false;
    while !state.failed {
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; }
        TextSpan key = project_json_string(source, state); if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state); usize start = state.cursor; if !sh39_json_value(source, state, 1) { return ""; }
        if span_equals_ascii(source, key.start, key.length, name) { if found { return ""; } found = true; result = sh39_library_slice(source, start, state.cursor - start); }
        project_json_skip_space(source, state); if byte_at_or_zero(source, state.cursor) == 125 { break; } if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; } project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; } return result;
}

text sh39_platform_bool(bool value) { if value { return "true"; } return "false"; }

unsafe bool sh39_library_same(ref DBuffer first, ref DBuffer second) {
    if !first.ok || !second.ok || first.length != second.length { return false; }
    usize index = 0; while index < first.length { if *(first.data + index) != *(second.data + index) { return false; } index = index + 1; } return true;
}

unsafe void sh39_platform_check(ref Sh39PlatformChecks checks, text name, bool passed) {
    if checks.total != 0 { d_put_byte(checks.values, 44); }
    sh39_library_json(checks.values, name); d_put_byte(checks.values, 58); native_put_bool(checks.values, passed);
    checks.total = checks.total + 1; if passed { checks.passed = checks.passed + 1; }
}

