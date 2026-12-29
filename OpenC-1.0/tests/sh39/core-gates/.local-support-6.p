import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
unsafe bool sh39_platform_equal_files(text first, text second, usize limit) {
    DBuffer left = sh39_library_read(first, limit); DBuffer right = sh39_library_read(second, limit);
    bool same = sh39_library_same(left, right); d_buffer_destroy(left); d_buffer_destroy(right); return same;
}

unsafe void sh39_library_replace(ref DBuffer target, text source, text pattern, text replacement) {
    usize cursor = 0; usize size = text.byte_length(pattern);
    if size == 0 { target.ok = false; return; }
    while cursor < text.byte_length(source) {
        if starts_with_ascii(source, cursor, pattern) { d_put(target, replacement); cursor = cursor + size; }
        else { d_put_byte(target, byte_at_or_zero(source, cursor)); cursor = cursor + 1; }
    }
}

unsafe void d_put_slice(
    ref DBuffer buffer,
    text value,
    usize start,
    usize length
) {
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_slice_unchecked(
        buffer.data + buffer.length, value, start, length
    );
    buffer.length = buffer.length + length;
}

unsafe bool sh39_process_capture_budget(text command, text directory, text input, usize timeout,
    usize private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_scoped(command, directory, input, timeout, private_limit, private_limit, working_set_limit, result);
}

unsafe bool sh39_platform_unchanged(ref DBuffer bindings) {
    usize cursor = 0; bool okay = bindings.ok;
    while cursor < bindings.length {
        usize start = cursor; while cursor < bindings.length && *(bindings.data + cursor) != cast(byte, 0) { cursor = cursor + 1; }
        if cursor == bindings.length || bindings.length - cursor < 66 { return false; }
        text filename = text.from_utf8(bindings.data + start, cursor - start);
        okay = sh39_library_hash(filename, text.from_utf8(bindings.data + cursor + 1, 64)) && okay;
        cursor = cursor + 66;
    }
    return okay;
}

unsafe void sh39_library_bindings_json(ref DBuffer report, ref DBuffer bindings) {
    d_put_byte(report, 91); usize cursor = 0; usize count = 0;
    while cursor < bindings.length {
        usize first = cursor; while cursor < bindings.length && *(bindings.data + cursor) != cast(byte, 0) { cursor = cursor + 1; }
        if cursor == bindings.length || bindings.length - cursor < 66 { report.ok = false; break; }
        if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"path\":"); sh39_library_json(report, text.from_utf8(bindings.data + first, cursor - first));
        d_put(report, ",\"sha256\":"); sh39_library_json(report, text.from_utf8(bindings.data + cursor + 1, 64)); d_put_byte(report, 125);
        cursor = cursor + 66; count = count + 1;
    }
    d_put_byte(report, 93);
}

unsafe void sh39_put_status(ref DBuffer output, bool passed) {
    if passed { d_put(output, "\"PASS\""); } else { d_put(output, "\"FAIL\""); }
}

unsafe bool sh39_process_capture_scoped(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_internal(command, directory, input, timeout, private_limit, job_private_limit, working_set_limit, false, result);
}

