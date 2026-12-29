import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
struct DBuffer {
    ptr byte data;
    usize length;
    usize capacity;
    bool ok;
}

unsafe DBuffer d_buffer_create(usize capacity) {
    return DBuffer{
        data = memory.alloc(capacity),
        length = 0,
        capacity = capacity,
        ok = true
    };
}

unsafe bool sh39_host_quote(ref DBuffer command, text value) {
    d_put_byte(command, 34); usize cursor = 0; usize slashes = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); if character == 0 { return false; } cursor = cursor + 1;
        if character == 92 { slashes = slashes + 1; continue; }
        usize count = slashes; if character == 34 { count = slashes * 2 + 1; }
        while count != 0 { d_put_byte(command, 92); count = count - 1; }
        slashes = 0; d_put_byte(command, character);
    }
    slashes = slashes * 2; while slashes != 0 { d_put_byte(command, 92); slashes = slashes - 1; }
    d_put_byte(command, 34); return command.ok;
}

unsafe void sh39_library_arg(ref DBuffer command, text value) { d_put_byte(command, 32); if !sh39_host_quote(command, value) { command.ok = false; } }

struct Sh39Capture {
    DBuffer output;
    DBuffer errors;
    bool launched;
    bool complete;
    bool timed_out;
    bool memory_exceeded;
    bool output_exceeded;
    bool guarded_before_execution;
    bool exit_observed;
    i32 exit_code;
    usize elapsed_ms;
    usize elapsed_ticks;
    usize ticks_per_second;
    usize peak_private;
    usize peak_job_private;
    usize peak_working_set;
    usize private_limit;
    usize job_private_limit;
    usize working_set_limit;
    usize sample_interval_ms;
    bool root_only_process_limit;
}

unsafe Sh39Capture sh39_capture_create(usize output_limit) {
    usize capacity = output_limit;
    if capacity == 0 || capacity > 8388608 { capacity = 0; }
    return Sh39Capture{output = d_buffer_create(capacity), errors = d_buffer_create(capacity),
        launched = false, complete = false, timed_out = false, memory_exceeded = false,
        output_exceeded = false, guarded_before_execution = false, exit_observed = false, exit_code = 0,
        elapsed_ms = 0, elapsed_ticks = 0, ticks_per_second = 0,
        peak_private = 0, peak_job_private = 0, peak_working_set = 0,
        private_limit = 268435456, job_private_limit = 268435456, working_set_limit = 67108864, sample_interval_ms = 5,
        root_only_process_limit = false};
}

unsafe void sh39_capture_destroy_owner(ptr byte owner) {
    if owner == null { return; }
    ref Sh39Capture value = *reinterpret(ptr Sh39Capture, owner);
    d_buffer_destroy(value.output); d_buffer_destroy(value.errors);
}

unsafe bool sh39_process_capture_orchestrator(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_internal(command, directory, input, timeout, private_limit, job_private_limit, working_set_limit, true, result);
}

unsafe text d_buffer_text(ref DBuffer buffer) {
    return text.from_utf8(buffer.data, buffer.length);
}

unsafe void sh39_capture_report(ref DBuffer report, ref Sh39Capture result) {
    d_put(report, "{\"launched\":"); native_put_bool(report, result.launched);
    d_put(report, ",\"supervision_complete\":"); native_put_bool(report, result.complete);
    d_put(report, ",\"guarded_before_execution\":"); native_put_bool(report, result.guarded_before_execution);
    d_put(report, ",\"private_limit_bytes\":"); d_put_usize(report, result.private_limit);
    d_put(report, ",\"job_private_limit_bytes\":"); d_put_usize(report, result.job_private_limit);
    d_put(report, ",\"working_set_limit_bytes\":"); d_put_usize(report, result.working_set_limit);
    d_put(report, ",\"sample_interval_ms\":"); d_put_usize(report, result.sample_interval_ms);
    d_put(report, ",\"root_only_process_limit\":"); native_put_bool(report, result.root_only_process_limit);
    d_put(report, ",\"private_limit_enforcement\":");
    if result.root_only_process_limit { cli_json_text(report, "sampled-root-only"); }
    else { cli_json_text(report, "hard-inherited-process-before-resume"); }
    d_put(report, ",\"job_limit_enforcement\":\"hard-job-before-resume\"");
    d_put(report, ",\"timed_out\":"); native_put_bool(report, result.timed_out);
    d_put(report, ",\"memory_limit_exceeded\":"); native_put_bool(report, result.memory_exceeded);
    d_put(report, ",\"output_limit_exceeded\":"); native_put_bool(report, result.output_exceeded);
    d_put(report, ",\"exit_code\":");
    if !result.exit_observed { d_put(report, "null"); }
    else if result.exit_code < 0 { d_put(report, "-"); d_put_usize(report, cast(usize, -cast(i64, result.exit_code))); }
    else { d_put_usize(report, cast(usize, result.exit_code)); }
    d_put(report, ",\"elapsed_ticks\":"); d_put_usize(report, result.elapsed_ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, result.ticks_per_second);
    d_put(report, ",\"elapsed_ms\":"); d_put_usize(report, result.elapsed_ms);
    d_put(report, ",\"sampled_peak_private_bytes\":"); d_put_usize(report, result.peak_private);
    d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, result.peak_job_private);
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, result.peak_working_set);
    d_put(report, ",\"stdout_hex\":"); sh39_capture_hex(report, result.output);
    d_put(report, ",\"stderr_hex\":"); sh39_capture_hex(report, result.errors);
    d_put(report, ",\"stdout_utf8\":");
    if result.output.length <= 65536 && sh28_utf8_valid(d_buffer_text(result.output)) { cli_json_text(report, d_buffer_text(result.output)); }
    else { d_put(report, "null"); }
    d_put(report, ",\"stderr_utf8\":");
    if result.errors.length <= 65536 && sh28_utf8_valid(d_buffer_text(result.errors)) { cli_json_text(report, d_buffer_text(result.errors)); }
    else { d_put(report, "null"); }
    d_put(report, "}");
}

unsafe bool sh39_write_new(text filename, text contents) {
    DBuffer bytes = d_buffer_create(text.byte_length(contents) + 1);
    d_put(bytes, contents);
    status written = cli_cache_write_exclusive(filename, bytes.data, bytes.length);
    bool passed = bytes.ok && written.ok;
    d_buffer_destroy(bytes);
    return passed;
}

unsafe void d_buffer_destroy(ref DBuffer buffer) {
    memory.free(buffer.data);
    buffer.length = 0;
    buffer.capacity = 0;
    buffer.ok = false;
}

// Scope captures its arguments at registration. Use a stable owner address
// when a later compilation phase replaces an arena's allocation.
unsafe void d_buffer_destroy_owner(ptr byte owner) {
    ref DBuffer buffer = *(reinterpret(ptr DBuffer, owner));
    d_buffer_destroy(buffer);
}

unsafe text sh39_library_join(text first, text second) { return text.concat(first, text.concat("/", second)); }

unsafe void d_put(ref DBuffer buffer, text value) {
    usize length = text.byte_length(value);
    if !buffer.ok || buffer.length > buffer.capacity ||
        length > buffer.capacity - buffer.length {
        buffer.ok = false;
        return;
    }
    text.copy_utf8_unchecked(buffer.data + buffer.length, value);
    buffer.length = buffer.length + length;
}

unsafe status cli_cache_write_exclusive(text path, ptr byte data, usize length) {
    return status{ code = 1 };
}

unsafe void native_put_bool(ref DBuffer output, bool value) {
    if value { d_put(output, "true"); }
    else { d_put(output, "false"); }
}

unsafe void d_put_usize(ref DBuffer buffer, usize value) {
    if value == 0 {
        d_put_byte(buffer, 48);
        return;
    }
    usize divisor = 1;
    usize remaining = value;
    while remaining >= 10 {
        divisor = divisor * 10;
        remaining = remaining / 10;
    }
    while divisor != 0 {
        d_put_byte(buffer, cast(u8, 48 + (value / divisor) % 10));
        divisor = divisor / 10;
    }
}

unsafe void cli_json_text(ref DBuffer output, text value) {
    d_put(output, "\"");
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet == 34 {
            d_put(output, "\\\"");
        } else if octet == 92 {
            d_put(output, "\\\\");
        } else if octet == 10 {
            d_put(output, "\\n");
        } else if octet == 13 {
            d_put(output, "\\r");
        } else if octet == 9 {
            d_put(output, "\\t");
        } else if octet < 32 {
            d_put(output, "?");
        } else {
            d_put(
                output, project_slice(value, cursor, cast(usize, 1))
            );
        }
        cursor = cursor + 1;
    }
    d_put(output, "\"");
}

unsafe void sh39_capture_hex(ref DBuffer report, ref DBuffer bytes) {
    d_put_byte(report, 34); usize index = 0;
    while index < bytes.length && report.ok {
        u8 value = cast(u8, *(bytes.data + index));
        d_put(report, project_hex_digit(cast(usize, value) / 16));
        d_put(report, project_hex_digit(cast(usize, value) % 16)); index = index + 1;
    }
    d_put_byte(report, 34);
}

unsafe bool sh28_utf8_valid(text value) {
    usize i = 0;
    while i < text.byte_length(value) {
        usize b = cast(usize, sh28_byte(value, i)); usize cp = b; usize count = 0; usize minimum = 0;
        if b >= 194 && b < 224 { cp = b - 192; count = 1; minimum = 128; }
        else if b >= 224 && b < 240 { cp = b - 224; count = 2; minimum = 2048; }
        else if b >= 240 && b < 245 { cp = b - 240; count = 3; minimum = 65536; }
        else if b >= 128 { return false; }
        i = i + 1; if count > text.byte_length(value) - i { return false; }
        while count > 0 {
            usize continuation = cast(usize, sh28_byte(value, i)); if continuation < 128 || continuation >= 192 { return false; }
            cp = cp * 64 + continuation - 128; i = i + 1; count = count - 1;
        }
        if cp < minimum || cp > 1114111 || (cp >= 55296 && cp <= 57343) || cp == 0 { return false; }
    }
    return true;
}

unsafe u8 sh28_byte(text value, usize index) {
    if index >= text.byte_length(value) { return 0; } return text.byte_at_unchecked(value, index);
}

unsafe void d_put_byte(ref DBuffer buffer, u8 value) {
    if !buffer.ok || buffer.length >= buffer.capacity {
        buffer.ok = false;
        return;
    }
    *(buffer.data + buffer.length) = cast(byte, value);
    buffer.length = buffer.length + 1;
}

text project_hex_digit(usize value) {
    if value == 0 { return "0"; }
    if value == 1 { return "1"; }
    if value == 2 { return "2"; }
    if value == 3 { return "3"; }
    if value == 4 { return "4"; }
    if value == 5 { return "5"; }
    if value == 6 { return "6"; }
    if value == 7 { return "7"; }
    if value == 8 { return "8"; }
    if value == 9 { return "9"; }
    if value == 10 { return "a"; }
    if value == 11 { return "b"; }
    if value == 12 { return "c"; }
    if value == 13 { return "d"; }
    if value == 14 { return "e"; }
    return "f";
}

