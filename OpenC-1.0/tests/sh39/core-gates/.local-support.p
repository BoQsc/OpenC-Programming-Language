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

u8 byte_at_or_zero(text source, usize index) {
    if index >= text.byte_length(source) {
        return 0;
    }
    return text.byte_at_unchecked(source, index);
}

text project_slice(text source, usize start, usize length) {
    text value;
    status sliced = text.slice(source, start, start + length, out value);
    if !sliced.ok { return ""; }
    return value;
}

unsafe bool sh39_process_capture_internal(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, bool root_only, ref Sh39Capture result) {
    if timeout == 0 || timeout > 10800000 || !sh39_capture_text_valid(command) ||
        !sh39_capture_text_valid(directory) || text.byte_length(command) == 0 ||
        text.byte_length(input) > 1048576 || result.launched || result.complete ||
        result.output.capacity == 0 || result.errors.capacity == 0 ||
        result.output.length != 0 || result.errors.length != 0 { return false; }
    if private_limit < 8388608 || private_limit > 536870912 || working_set_limit < 8388608 || working_set_limit > 536870912 { return false; }
    if job_private_limit < private_limit || job_private_limit > 1073741824 { return false; }
    if result.sample_interval_ms == 0 || result.sample_interval_ms > 1000 { return false; }
    result.private_limit = private_limit; result.job_private_limit = job_private_limit; result.working_set_limit = working_set_limit;
    result.root_only_process_limit = root_only;
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize temporary_path; usize temporary_name; usize memory_info; usize job_info;
    usize counter_api; usize frequency_api;
    status path_api = sh28_platform_symbol(kernel, "GetTempPathW", out temporary_path);
    if !path_api.ok { return false; }
    status name_api = sh28_platform_symbol(kernel, "GetTempFileNameW", out temporary_name);
    if !name_api.ok { return false; }
    status memory_api = sh28_platform_symbol(kernel, "K32GetProcessMemoryInfo", out memory_info);
    if !memory_api.ok { return false; }
    status job_api = sh28_platform_symbol(kernel, "QueryInformationJobObject", out job_info);
    if !job_api.ok { return false; }
    status counter_found = sh28_platform_symbol(kernel, "QueryPerformanceCounter", out counter_api);
    if !counter_found.ok { return false; }
    status frequency_found = sh28_platform_symbol(kernel, "QueryPerformanceFrequency", out frequency_api);
    if !frequency_found.ok { return false; }
    ptr byte scratch = memory.alloc(65536);
    ptr byte arguments = memory.alloc(48);
    ptr byte native_state = memory.alloc(2048);
    ptr byte wide_command = sh28_platform_utf16(command);
    ptr byte wide_directory = null;
    if text.byte_length(directory) != 0 { wide_directory = sh28_platform_utf16(directory); }
    if scratch == null || arguments == null || native_state == null || wide_command == null ||
        (text.byte_length(directory) != 0 && wide_directory == null) {
        memory.free(scratch); memory.free(arguments); memory.free(native_state);
        memory.free(wide_command); memory.free(wide_directory); return false;
    }
    scope memory.free(scratch); scope memory.free(arguments); scope memory.free(native_state);
    scope memory.free(wide_command); scope memory.free(wide_directory);
    usize zero = 0;
    while zero < 2048 { *(native_state + zero) = cast(byte, 0); zero = zero + 1; }
    ptr byte attributes = native_state;
    sh28_u32(attributes, 0, 24); sh28_u32(attributes, 16, 1);
    ptr byte temporary_directory = native_state + 32;
    ptr byte temporary_file = native_state + 560;
    memory.store_usize(arguments, 260); memory.store_usize(arguments + 8, sh28_address(temporary_directory));
    usize path_length = sh39_capture_call(temporary_path, arguments, 2);
    if path_length == 0 || path_length >= 260 { return false; }
    ptr byte prefix = native_state + 1088;
    sh28_u32(prefix, 0, 6488175); sh28_u32(prefix, 4, 112);
    memory.store_usize(arguments, sh28_address(temporary_directory));
    memory.store_usize(arguments + 8, sh28_address(prefix));
    memory.store_usize(arguments + 16, 0); memory.store_usize(arguments + 24, sh28_address(temporary_file));
    if sh39_capture_call(temporary_name, arguments, 4) == 0 { return false; }
    usize input_handle = sh39_capture_open(temporary_file, cast(u32, 3221225472), 0, attributes, 3, 67109120, 0);
    if input_handle == ~cast(usize, 0) { sh39_capture_delete(temporary_file); return false; }
    scope sh39_capture_close_handle(input_handle);
    usize input_length = text.byte_length(input);
    ptr byte input_data = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &input)));
    u32 written = 0;
    if input_length != 0 &&
        (sh39_capture_write(input_handle, input_data, cast(u32, input_length), &written, null) == 0 || written != input_length) { return false; }
    if sh39_capture_seek(input_handle, 0, null, 0) == 0 { return false; }
    usize output_read = 0; usize output_write = 0;
    if sh39_capture_pipe(&output_read, &output_write, attributes, 16384) == 0 { return false; }
    scope sh39_capture_close_handle(output_read);
    if sh39_capture_inherit(output_read, 1, 0) == 0 { sh39_capture_close_handle(output_write); return false; }
    usize error_read = 0; usize error_write = 0;
    if sh39_capture_pipe(&error_read, &error_write, attributes, 16384) == 0 { sh39_capture_close_handle(output_write); return false; }
    scope sh39_capture_close_handle(error_read);
    if sh39_capture_inherit(error_read, 1, 0) == 0 {
        sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false;
    }
    usize job = sh39_capture_create_job(null, null);
    if job == 0 { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; }
    scope sh39_capture_close_handle(job);
    ptr byte limits = native_state + 1104;
    usize flags = 8960; usize inherited_private_limit = private_limit;
    if root_only { flags = 8704; inherited_private_limit = 0; }
    sh28_u32(limits, 16, flags);
    memory.store_usize(limits + 112, inherited_private_limit); memory.store_usize(limits + 120, job_private_limit);
    if sh39_capture_limits(job, 9, limits, 144) == 0 {
        sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false;
    }
    ptr byte startup = native_state + 1248;
    ptr byte information = native_state + 1360;
    sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, input_handle);
    memory.store_usize(startup + 88, output_write); memory.store_usize(startup + 96, error_write);
    ptr byte clock = native_state + 1616;
    memory.store_usize(arguments, sh28_address(clock));
    if sh39_capture_call(frequency_api, arguments, 1) == 0 { return false; }
    result.ticks_per_second = memory.load_usize(clock);
    if result.ticks_per_second == 0 { return false; }
    if sh39_capture_call(counter_api, arguments, 1) == 0 { return false; }
    usize start_ticks = memory.load_usize(clock);
    usize started = process.monotonic_milliseconds();
    i32 launched = sh39_capture_create_process(null, wide_command, null, null, 1, 134217732, null, wide_directory, startup, information);
    sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write);
    if launched == 0 { return false; }
    result.launched = true;
    usize child = memory.load_usize(information); usize thread = memory.load_usize(information + 8);
    scope sh39_capture_close_handle(child); scope sh39_capture_close_handle(thread);
    if sh39_capture_assign(job, child) == 0 {
        sh39_capture_kill_root(child, 1); sh39_capture_wait(child, 5000); return false;
    }
    result.guarded_before_execution = true;
    if sh39_capture_resume(thread) != 1 { sh39_capture_kill(job, 1); sh39_capture_wait(child, 5000); return false; }
    bool exited = false; bool output_closed = false; bool errors_closed = false;
    bool good = true;
    ptr byte counters = native_state + 1392;
    ptr byte accounting = native_state + 1472;
    while good && !(exited && output_closed && errors_closed) {
        bool progressed = false;
        if !sh39_capture_drain(output_read, scratch, result.output, output_closed, progressed) { good = false; }
        if !sh39_capture_drain(error_read, scratch, result.errors, errors_closed, progressed) { good = false; }
        if !result.output.ok || !result.errors.ok { result.output_exceeded = true; good = false; }
        sh28_u32(counters, 0, 80);
        memory.store_usize(arguments, child); memory.store_usize(arguments + 8, sh28_address(counters));
        memory.store_usize(arguments + 16, 80);
        if sh39_capture_call(memory_info, arguments, 3) == 0 { good = false; }
        else {
            usize private_bytes = memory.load_usize(counters + 72);
            usize peak_working_set = memory.load_usize(counters + 8);
            if private_bytes > result.peak_private { result.peak_private = private_bytes; }
            if peak_working_set > result.peak_working_set { result.peak_working_set = peak_working_set; }
        }
        memory.store_usize(arguments, job); memory.store_usize(arguments + 8, 9);
        memory.store_usize(arguments + 16, sh28_address(accounting));
        memory.store_usize(arguments + 24, 144); memory.store_usize(arguments + 32, 0);
        if sh39_capture_call(job_info, arguments, 5) == 0 { good = false; }
        else {
            usize peak_job = memory.load_usize(accounting + 136);
            if peak_job > result.peak_job_private { result.peak_job_private = peak_job; }
        }
        if result.peak_private > private_limit || result.peak_job_private > job_private_limit || result.peak_working_set > working_set_limit {
            result.memory_exceeded = true; good = false;
        }
        result.elapsed_ms = process.monotonic_milliseconds() - started;
        memory.store_usize(arguments, sh28_address(clock));
        if sh39_capture_call(counter_api, arguments, 1) == 0 { good = false; }
        else {
            usize end_ticks = memory.load_usize(clock);
            if end_ticks < start_ticks { good = false; }
            else { result.elapsed_ticks = end_ticks - start_ticks; }
        }
        if result.elapsed_ms >= timeout { result.timed_out = true; good = false; }
        if !exited && sh39_capture_wait(child, 0) == 0 {
            u32 code = 0;
            if sh39_capture_exit(child, &code) == 0 { good = false; }
            result.exit_code = reinterpret(i32, code); result.exit_observed = true; exited = true;
            sh39_capture_kill(job, code);
        }
        if good && !progressed && !exited { sh39_capture_wait(child, cast(u32, result.sample_interval_ms)); }
    }
    if !good { sh39_capture_kill(job, 1); sh39_capture_wait(child, 5000); }
    if !result.exit_observed && sh39_capture_wait(child, 0) == 0 {
        u32 code = 0;
        if sh39_capture_exit(child, &code) != 0 { result.exit_code = reinterpret(i32, code); result.exit_observed = true; }
    }
    result.complete = good && exited && output_closed && errors_closed;
    return result.complete;
}

bool sh39_capture_text_valid(text value) {
    usize index = 0;
    while index < text.byte_length(value) {
        if byte_at_or_zero(value, index) == 0 { return false; }
        index = index + 1;
    }
    return true;
}

unsafe status sh28_platform_library_open(text name, out usize module) {
    ptr byte wide = sh28_platform_utf16(name);
    if wide == null { return status{ code = 1 }; }
    scope memory.free(wide);
    usize handle;
    status loaded = win_resources_load_runtime(wide, out handle);
    if !loaded.ok { return loaded; }
    module = handle;
    return status{ code = 0 };
}

unsafe void sh28_platform_library_close(usize module) {
    if module != 0 { win_resources_close_runtime(module); }
}

unsafe status sh28_platform_symbol(usize module, text name, out usize address) {
    usize length = text.byte_length(name);
    if length == 0 || length > 255 || module == 0 { return status{ code = 1 }; }
    ptr byte ascii = memory.alloc(length + 1);
    if ascii == null { return status{ code = 1 }; }
    scope memory.free(ascii);
    usize index = 0;
    while index < length {
        u8 value = byte_at_or_zero(name, index);
        if value == 0 || value > 127 { return status{ code = 1 }; }
        *(ascii + index) = cast(byte, value);
        index = index + 1;
    }
    *(ascii + length) = cast(byte, 0);
    usize resolved_address;
    status resolved = win_resources_symbol_runtime(module, ascii, out resolved_address);
    if !resolved.ok { return resolved; }
    address = resolved_address;
    return status{ code = 0 };
}

// Returns owned UTF-16LE storage, including a zero terminator. Decode valid
// UTF-8 explicitly; no narrowing conversion or locale-dependent codepage.
unsafe ptr byte sh28_platform_utf16(text value) {
    usize length = text.byte_length(value);
    if length > 1048576 { return null; }
    ptr byte data = memory.alloc(length * 2 + 10);
    if data == null { return null; }
    usize index = 0;
    usize output = 0;
    bool valid = true;
    while index < length && valid {
        usize first = cast(usize, byte_at_or_zero(value, index));
        usize scalar = first;
        usize count = 1;
        usize minimum = 0;
        if first >= 194 && first <= 223 { scalar = first & 31; count = 2; minimum = 128; }
        else if first >= 224 && first <= 239 { scalar = first & 15; count = 3; minimum = 2048; }
        else if first >= 240 && first <= 244 { scalar = first & 7; count = 4; minimum = 65536; }
        else if first >= 128 { valid = false; }
        if count > length - index { valid = false; }
        usize at = 1;
        while valid && at < count {
            usize continuation = cast(usize, byte_at_or_zero(value, index + at));
            if continuation < 128 || continuation > 191 { valid = false; }
            else { scalar = scalar * 64 + (continuation & 63); }
            at = at + 1;
        }
        if scalar < minimum || scalar > 1114111 ||
            (scalar >= 55296 && scalar <= 57343) || scalar == 0 { valid = false; }
        if valid {
            if scalar > 65535 {
                scalar = scalar - 65536;
                usize high = 55296 + (scalar >> 10);
                *(data + output) = cast(byte, high & 255);
                *(data + output + 1) = cast(byte, high >> 8);
                output = output + 2;
                scalar = 56320 + (scalar & 1023);
            }
            *(data + output) = cast(byte, scalar & 255);
            *(data + output + 1) = cast(byte, scalar >> 8);
            output = output + 2;
            index = index + count;
        }
    }
    if !valid { memory.free(data); return null; }
    *(data + output) = cast(byte, 0);
    *(data + output + 1) = cast(byte, 0);
    return data;
}

unsafe void sh28_u32(ptr byte value, usize offset, usize n) {
    usize i = 0; while i < 4 { *(value + offset + i) = cast(byte, n % 256); n = n / 256; i = i + 1; }
}

unsafe usize sh28_address(ptr byte value) { return memory.load_usize(reinterpret(ptr byte, &value)); }

unsafe usize sh39_capture_call(usize address, ptr byte arguments, usize count) {
    if address == 0 || count > 6 { return 0; }
    return sh28_platform_call(address, arguments, count);
}

external(c, "CreateFileW") unsafe usize sh39_capture_open(ptr const byte path, u32 access, u32 sharing, ptr byte attributes, u32 disposition, u32 flags, usize template_handle);

external(c, "DeleteFileW") unsafe i32 sh39_capture_delete(ptr const byte path);

unsafe void sh39_capture_close_handle(usize handle) {
    if handle != 0 && handle != ~cast(usize, 0) { sh39_capture_close(handle); }
}

unsafe ptr byte sh28_pointer(usize value) { ptr byte result = null; memory.store_usize(reinterpret(ptr byte, &result), value); return result; }

external(c, "WriteFile") unsafe i32 sh39_capture_write(usize handle, ptr const byte data, u32 count, ptr u32 written, ptr byte overlapped);

external(c, "SetFilePointerEx") unsafe i32 sh39_capture_seek(usize handle, i64 offset, ptr u64 position, u32 origin);

external(c, "CreatePipe") unsafe i32 sh39_capture_pipe(ptr usize reader, ptr usize writer, ptr byte attributes, u32 capacity);

external(c, "SetHandleInformation") unsafe i32 sh39_capture_inherit(usize handle, u32 mask, u32 flags);

external(c, "CreateJobObjectW") unsafe usize sh39_capture_create_job(ptr byte attributes, ptr const byte name);

external(c, "SetInformationJobObject") unsafe i32 sh39_capture_limits(usize job, i32 kind, ptr byte information, u32 length);

external(c, "CreateProcessW") unsafe i32 sh39_capture_create_process(ptr const byte application, ptr byte command, ptr byte process_attributes, ptr byte thread_attributes, i32 inherit, u32 flags, ptr byte environment, ptr const byte directory, ptr byte startup, ptr byte information);

external(c, "AssignProcessToJobObject") unsafe i32 sh39_capture_assign(usize job, usize child);

external(c, "TerminateProcess") unsafe i32 sh39_capture_kill_root(usize child, u32 code);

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

unsafe usize sh39_json_integer(text source, text name) {
    text raw = sh39_json_field(source, name);
    usize index = 0;
    usize result = 0;
    if raw == "" { return ~cast(usize, 0); }
    while index < text.byte_length(raw) {
        u8 digit = byte_at_or_zero(raw, index);
        if digit < 48 || digit > 57 || result > (~cast(usize, 0) - 9) / 10 { return ~cast(usize, 0); }
        result = result * 10 + cast(usize, digit - 48);
        index = index + 1;
    }
    return result;
}

bool native_contains(text value, text expected) {
    return native_find(value, expected) <= text.byte_length(value);
}

struct Sh39PlatformPe { usize optional_offset; usize table; usize sections; usize headers; bool valid; }

unsafe usize sh39_platform_section(ref DBuffer bytes, ref Sh39PlatformPe image, text name) {
    usize index = 0; while image.valid && index < image.sections {
        usize at = image.table + index * 40; usize length = 0; while length < 8 && *(bytes.data + at + length) != cast(byte, 0) { length = length + 1; }
        if text.from_utf8(bytes.data + at, length) == name { return at; } index = index + 1;
    }
    return bytes.length;
}

unsafe usize sh39_platform_number(ref DBuffer bytes, usize offset, usize width) {
    if !sh39_platform_span(bytes, offset, width) || width > 8 { return 0; } return sh39_host_number(bytes.data, offset, width);
}

unsafe bool sh39_platform_span(ref DBuffer bytes, usize offset, usize length) { return bytes.ok && offset <= bytes.length && length <= bytes.length - offset; }

unsafe usize sh39_library_find_bytes(ptr byte source, usize length, ref DBuffer wanted) {
    if wanted.length > length || wanted.length == 0 { return length; } usize offset = 0;
    while offset <= length - wanted.length { usize index = 0; while index < wanted.length && *(source + offset + index) == *(wanted.data + index) { index = index + 1; } if index == wanted.length { return offset; } offset = offset + 1; } return length;
}

unsafe bool sh39_library_unhex(text value, ref DBuffer output) {
    if text.byte_length(value) % 2 != 0 { return false; } usize cursor = 0;
    while cursor < text.byte_length(value) {
        usize high = sh39_library_digit(byte_at_or_zero(value, cursor)); usize low = sh39_library_digit(byte_at_or_zero(value, cursor + 1));
        if high > 15 || low > 15 { return false; } d_put_byte(output, cast(u8, high * 16 + low)); cursor = cursor + 2;
    }
    return output.ok;
}

unsafe Sh39PlatformPe sh39_platform_pe(ref DBuffer bytes) {
    Sh39PlatformPe image = Sh39PlatformPe{optional_offset = 0, table = 0, sections = 0, headers = 0, valid = false};
    if !sh39_platform_span(bytes, 0, 64) || sh39_platform_number(bytes, 0, 2) != 23117 { return image; }
    usize signature = sh39_platform_number(bytes, 60, 4);
    if !sh39_platform_span(bytes, signature, 24) || sh39_platform_number(bytes, signature, 4) != 17744 || sh39_platform_number(bytes, signature + 4, 2) != 34404 { return image; }
    image.optional_offset = signature + 24; usize optional_size = sh39_platform_number(bytes, signature + 20, 2);
    if optional_size != 240 || !sh39_platform_span(bytes, image.optional_offset, optional_size) || sh39_platform_number(bytes, image.optional_offset, 2) != 523 || sh39_platform_number(bytes, image.optional_offset + 108, 4) < 16 { return image; }
    image.table = image.optional_offset + optional_size; image.sections = sh39_platform_number(bytes, signature + 6, 2); image.headers = sh39_platform_number(bytes, image.optional_offset + 60, 4);
    if image.sections == 0 || image.sections > 96 || image.headers > bytes.length || !sh39_platform_span(bytes, image.table, image.sections * 40) { return image; }
    usize index = 0; while index < image.sections {
        usize at = image.table + index * 40;
        if !sh39_platform_span(bytes, sh39_platform_number(bytes, at + 20, 4), sh39_platform_number(bytes, at + 16, 4)) { return image; }
        index = index + 1;
    }
    image.valid = true; return image;
}

unsafe bool sh39_platform_bind(text root, text relative, ref DBuffer bindings) {
    return sh39_library_hash_input(sh39_library_join(root, relative), 33554432, bindings);
}

unsafe bool sh39_library_write(text filename, ref DBuffer data) {
    if !data.ok { return false; } status written = file.write_bytes(filename, data.data, data.length); return written.ok;
}

unsafe void sh39_library_json(ref DBuffer report, text value) { sh39_host_json(report, value); }

unsafe bool sh39_library_remove(text filename) {
    ptr byte wide = sh28_platform_utf16(filename); if wide == null { return false; } scope memory.free(wide);
    usize returned = 0; usize[1] arguments = {sh28_platform_word(wide)};
    status called = sh39_host_call("DeleteFileW", reinterpret(ptr byte, &arguments), 1, returned); return called.ok && returned != 0;
}

// Small, private Win64 bridge. The native backend replaces these bodies;
// the portable bodies permit bootstrap continuity with a prior OpenC seed.
unsafe usize sh28_platform_word(ptr byte value) { return 0; }

unsafe status sh39_host_call(text name, ptr byte arguments, usize count, ref usize result) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return resolved; }
    result = sh28_platform_call(address, arguments, count); return status{code = 0};
}

unsafe void sh39_host_json(ref DBuffer report, text value) {
    d_put_byte(report, 34); usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); cursor = cursor + 1;
        if character == 34 || character == 92 { d_put_byte(report, 92); d_put_byte(report, character); }
        else if character < 32 {
            d_put(report, "\\u00");
            u8 high = character >> 4; u8 low = character & 15;
            if high < 10 { d_put_byte(report, high + 48); } else { d_put_byte(report, high + 87); }
            if low < 10 { d_put_byte(report, low + 48); } else { d_put_byte(report, low + 87); }
        } else { d_put_byte(report, character); }
    }
    d_put_byte(report, 34);
}

unsafe bool sh39_library_hash_input(text filename, usize limit, ref DBuffer bindings) {
    DBuffer source = sh39_library_read(filename, limit); DBuffer digest = d_buffer_create(65);
    if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    d_put(bindings, filename); d_put_byte(bindings, 0); d_put(bindings, d_buffer_text(digest)); d_put_byte(bindings, 10);
    bool okay = source.ok && digest.ok && digest.length == 64 && bindings.ok; d_buffer_destroy(source); d_buffer_destroy(digest); return okay;
}

unsafe void winmd_sha256_hex(
    ptr byte data,
    usize length,
    ref DBuffer output
) {
    WinmdSha256 state = WinmdSha256{
        a = 1779033703, b = 3144134277, c = 1013904242,
        d = 2773480762, e = 1359893119, f = 2600822924,
        g = 528734635, h = 1541459225
    };
    ptr byte schedule = memory.alloc(64 * size_of(usize));
    usize blocks = length / 64;
    usize block = 0;
    while block < blocks {
        winmd_sha_process(state, data + block * 64, schedule);
        block = block + 1;
    }
    usize tail_length = length - blocks * 64;
    usize final_length = 64;
    if tail_length >= 56 { final_length = 128; }
    ptr byte final_blocks = memory.alloc(final_length);
    usize cursor = 0;
    while cursor < final_length {
        *(final_blocks + cursor) = cast(byte, 0);
        cursor = cursor + 1;
    }
    cursor = 0;
    while cursor < tail_length {
        *(final_blocks + cursor) = *(data + blocks * 64 + cursor);
        cursor = cursor + 1;
    }
    *(final_blocks + tail_length) = cast_unchecked(byte, cast(u8, 128));
    u64 bit_length = cast(u64, length) * cast(u64, 8);
    cursor = 0;
    while cursor < 8 {
        *(final_blocks + final_length - 1 - cursor) = cast_unchecked(
            byte, cast(u8, (bit_length >> (cursor * 8)) & cast(u64, 255))
        );
        cursor = cursor + 1;
    }
    winmd_sha_process(state, final_blocks, schedule);
    if final_length == 128 {
        winmd_sha_process(state, final_blocks + 64, schedule);
    }
    memory.free(final_blocks);
    memory.free(schedule);
    winmd_sha_put_word(output, state.a); winmd_sha_put_word(output, state.b);
    winmd_sha_put_word(output, state.c); winmd_sha_put_word(output, state.d);
    winmd_sha_put_word(output, state.e); winmd_sha_put_word(output, state.f);
    winmd_sha_put_word(output, state.g); winmd_sha_put_word(output, state.h);
}

struct WinmdSha256 {
    u32 a;
    u32 b;
    u32 c;
    u32 d;
    u32 e;
    u32 f;
    u32 g;
    u32 h;
}

unsafe void winmd_sha_process(
    ref WinmdSha256 state,
    ptr byte block,
    ptr byte schedule
) {
    usize index = 0;
    while index < 16 {
        winmd_sha_schedule_set(
            schedule, index, winmd_sha_block_word(block, index)
        );
        index = index + 1;
    }
    while index < 64 {
        u32 before_two = winmd_sha_schedule_word(schedule, index - 2);
        u32 before_fifteen = winmd_sha_schedule_word(schedule, index - 15);
        u32 s1 = winmd_sha_rotr(before_two, 17) ^
            winmd_sha_rotr(before_two, 19) ^ (before_two >> 10);
        u32 s0 = winmd_sha_rotr(before_fifteen, 7) ^
            winmd_sha_rotr(before_fifteen, 18) ^ (before_fifteen >> 3);
        winmd_sha_schedule_set(
            schedule, index,
            winmd_sha_add4(
                winmd_sha_schedule_word(schedule, index - 16),
                s0,
                winmd_sha_schedule_word(schedule, index - 7),
                s1
            )
        );
        index = index + 1;
    }
    u32 a = state.a; u32 b = state.b; u32 c = state.c; u32 d = state.d;
    u32 e = state.e; u32 f = state.f; u32 g = state.g; u32 h = state.h;
    index = 0;
    while index < 64 {
        u32 big_one = winmd_sha_rotr(e, 6) ^
            winmd_sha_rotr(e, 11) ^ winmd_sha_rotr(e, 25);
        u32 choose = (e & f) ^ ((~e) & g);
        u32 temporary_one = winmd_sha_add5(
            h, big_one, choose, winmd_sha_k(index),
            winmd_sha_schedule_word(schedule, index)
        );
        u32 big_zero = winmd_sha_rotr(a, 2) ^
            winmd_sha_rotr(a, 13) ^ winmd_sha_rotr(a, 22);
        u32 majority = (a & b) ^ (a & c) ^ (b & c);
        u32 temporary_two = winmd_sha_add2(big_zero, majority);
        h = g; g = f; f = e; e = winmd_sha_add2(d, temporary_one);
        d = c; c = b; b = a; a = winmd_sha_add2(temporary_one, temporary_two);
        index = index + 1;
    }
    state.a = winmd_sha_add2(state.a, a);
    state.b = winmd_sha_add2(state.b, b);
    state.c = winmd_sha_add2(state.c, c);
    state.d = winmd_sha_add2(state.d, d);
    state.e = winmd_sha_add2(state.e, e);
    state.f = winmd_sha_add2(state.f, f);
    state.g = winmd_sha_add2(state.g, g);
    state.h = winmd_sha_add2(state.h, h);
}

unsafe void winmd_sha_put_word(ref DBuffer output, u32 value) {
    usize shift = 28;
    while shift <= 28 {
        usize digit = cast(usize, (value >> shift) & cast(u32, 15));
        if digit < 10 { d_put_byte(output, cast(u8, 48 + digit)); }
        else { d_put_byte(output, cast(u8, 87 + digit)); }
        if shift == 0 { return; }
        shift = shift - 4;
    }
}

unsafe void winmd_sha_schedule_set(
    ptr byte schedule,
    usize index,
    u32 value
) {
    write_usize(schedule, index * size_of(usize), cast(usize, value));
}

unsafe u32 winmd_sha_block_word(
    ptr byte block,
    usize index
) {
    usize at = index * 4;
    return winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at))), 24) |
        winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at + 1))), 16) |
        winmd_sha_shl(cast(u32, cast_unchecked(u8, *(block + at + 2))), 8) |
        cast(u32, cast_unchecked(u8, *(block + at + 3)));
}

unsafe u32 winmd_sha_schedule_word(
    ptr byte schedule,
    usize index
) {
    return cast_unchecked(u32, read_usize(
        schedule, index * size_of(usize)
    ));
}

u32 winmd_sha_rotr(u32 value, usize amount) {
    return (value >> amount) | winmd_sha_shl(value, 32 - amount);
}

u32 winmd_sha_add4(u32 a, u32 b, u32 c, u32 d) {
    return cast_unchecked(
        u32,
        (cast(u64, a) + cast(u64, b) + cast(u64, c) + cast(u64, d)) &
            cast(u64, 4294967295)
    );
}

u32 winmd_sha_add5(u32 a, u32 b, u32 c, u32 d, u32 e) {
    return winmd_sha_add2(winmd_sha_add4(a, b, c, d), e);
}

u32 winmd_sha_k(usize index) {
    if index == 0 { return 1116352408; }
    if index == 1 { return 1899447441; }
    if index == 2 { return 3049323471; }
    if index == 3 { return 3921009573; }
    if index == 4 { return 961987163; }
    if index == 5 { return 1508970993; }
    if index == 6 { return 2453635748; }
    if index == 7 { return 2870763221; }
    if index == 8 { return 3624381080; }
    if index == 9 { return 310598401; }
    if index == 10 { return 607225278; }
    if index == 11 { return 1426881987; }
    if index == 12 { return 1925078388; }
    if index == 13 { return 2162078206; }
    if index == 14 { return 2614888103; }
    if index == 15 { return 3248222580; }
    if index == 16 { return 3835390401; }
    if index == 17 { return 4022224774; }
    if index == 18 { return 264347078; }
    if index == 19 { return 604807628; }
    if index == 20 { return 770255983; }
    if index == 21 { return 1249150122; }
    if index == 22 { return 1555081692; }
    if index == 23 { return 1996064986; }
    if index == 24 { return 2554220882; }
    if index == 25 { return 2821834349; }
    if index == 26 { return 2952996808; }
    if index == 27 { return 3210313671; }
    if index == 28 { return 3336571891; }
    if index == 29 { return 3584528711; }
    if index == 30 { return 113926993; }
    if index == 31 { return 338241895; }
    if index == 32 { return 666307205; }
    if index == 33 { return 773529912; }
    if index == 34 { return 1294757372; }
    if index == 35 { return 1396182291; }
    if index == 36 { return 1695183700; }
    if index == 37 { return 1986661051; }
    if index == 38 { return 2177026350; }
    if index == 39 { return 2456956037; }
    if index == 40 { return 2730485921; }
    if index == 41 { return 2820302411; }
    if index == 42 { return 3259730800; }
    if index == 43 { return 3345764771; }
    if index == 44 { return 3516065817; }
    if index == 45 { return 3600352804; }
    if index == 46 { return 4094571909; }
    if index == 47 { return 275423344; }
    if index == 48 { return 430227734; }
    if index == 49 { return 506948616; }
    if index == 50 { return 659060556; }
    if index == 51 { return 883997877; }
    if index == 52 { return 958139571; }
    if index == 53 { return 1322822218; }
    if index == 54 { return 1537002063; }
    if index == 55 { return 1747873779; }
    if index == 56 { return 1955562222; }
    if index == 57 { return 2024104815; }
    if index == 58 { return 2227730452; }
    if index == 59 { return 2361852424; }
    if index == 60 { return 2428436474; }
    if index == 61 { return 2756734187; }
    if index == 62 { return 3204031479; }
    return 3329325298;
}

u32 winmd_sha_add2(u32 left, u32 right) {
    return cast_unchecked(
        u32, (cast(u64, left) + cast(u64, right)) & cast(u64, 4294967295)
    );
}

u32 winmd_sha_shl(u32 value, usize amount) {
    return cast_unchecked(
        u32,
        (cast(u64, value) << amount) & cast(u64, 4294967295)
    );
}

unsafe usize read_usize(ptr byte data, usize offset) {
    return memory.load_usize(data + offset);
}

unsafe void write_usize(ptr byte data, usize offset, usize value) {
    memory.store_usize(data + offset, value);
}

usize sh39_library_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); }
    if value >= 65 && value <= 70 { return cast(usize, value - 55); } return 256;
}

unsafe usize sh39_host_number(ptr byte data, usize offset, usize width) {
    usize value = 0; usize index = 0;
    while index < width { value = value | (cast(usize, cast(u8, *(data + offset + index))) << (index * 8)); index = index + 1; } return value;
}

usize native_find(text value, text expected) {
    usize value_length = text.byte_length(value);
    usize expected_length = text.byte_length(expected);
    if expected_length == 0 { return 0; }
    if expected_length > value_length { return value_length + 1; }
    usize index = 0;
    while index + expected_length <= value_length {
        if starts_with_ascii(value, index, expected) { return index; }
        index = index + 1;
    }
    return value_length + 1;
}

unsafe text sh39_json_field(text source, text name) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(source, state, 123) { return ""; }
    text result = "";
    bool found = false;
    project_json_skip_space(source, state);
    while byte_at_or_zero(source, state.cursor) != 125 && !state.failed {
        TextSpan key = project_json_string(source, state);
        text spelling = project_slice(source, key.start, key.length);
        if cli_contains_byte(spelling, 92) { return ""; }
        if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state);
        usize start = state.cursor;
        if !sh39_json_value(source, state, 1) { return ""; }
        if spelling == name {
            if found { return ""; }
            found = true;
            result = project_slice(source, start, state.cursor - start);
        }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; }
    project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; }
    return result;
}

struct JsonState {
    usize cursor;
    bool failed;
}

bool project_json_take(text source, ref JsonState state, u8 expected) {
    project_json_skip_space(source, state);
    if byte_at_or_zero(source, state.cursor) != expected {
        state.failed = true;
        return false;
    }
    state.cursor = state.cursor + 1;
    return true;
}

void project_json_skip_space(text source, ref JsonState state) {
    usize length = text.byte_length(source);
    while state.cursor < length && project_json_space(byte_at_or_zero(source, state.cursor)) {
        state.cursor = state.cursor + 1;
    }
}

struct TextSpan {
    usize start;
    usize length;
}

TextSpan project_json_string(text source, ref JsonState state) {
    TextSpan result = TextSpan{ start = state.cursor, length = 0 };
    if !project_json_take(source, state, 34) { return result; }
    usize length = text.byte_length(source);
    result.start = state.cursor;
    while state.cursor < length {
        u8 value = byte_at_or_zero(source, state.cursor);
        if value == 34 {
            result.length = state.cursor - result.start;
            state.cursor = state.cursor + 1;
            return result;
        }
        if value < 32 {
            state.failed = true;
            return result;
        }
        if value == 92 {
            state.cursor = state.cursor + 1;
            u8 escaped = byte_at_or_zero(source, state.cursor);
            if escaped == 117 {
                usize digit = 0;
                while digit < 4 {
                    state.cursor = state.cursor + 1;
                    if !is_hex_digit(byte_at_or_zero(source, state.cursor)) {
                        state.failed = true;
                        return result;
                    }
                    digit = digit + 1;
                }
            } else if !project_json_escape(escaped) {
                state.failed = true;
                return result;
            }
        }
        state.cursor = state.cursor + 1;
    }
    state.failed = true;
    return result;
}

bool cli_contains_byte(text value, u8 expected) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        if byte_at_or_zero(value, cursor) == expected { return true; }
        cursor = cursor + 1;
    }
    return false;
}

unsafe bool sh39_json_value(text source, ref JsonState state, usize depth) {
    if depth > 64 { state.failed = true; return false; }
    project_json_skip_space(source, state);
    u8 first = byte_at_or_zero(source, state.cursor);
    if first == 34 {
        project_json_string(source, state);
        return !state.failed;
    }
    if first == 123 || first == 91 {
        state.cursor = state.cursor + 1;
        project_json_skip_space(source, state);
        u8 close = 93;
        if first == 123 { close = 125; }
        if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
        while !state.failed {
            if first == 123 {
                TextSpan key = project_json_string(source, state);
                if state.failed || key.length == 0 { return false; }
                if !project_json_take(source, state, 58) { return false; }
            }
            if !sh39_json_value(source, state, depth + 1) { return false; }
            project_json_skip_space(source, state);
            if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
            if !project_json_take(source, state, 44) { return false; }
            project_json_skip_space(source, state);
        }
        return false;
    }
    text literal = "";
    if first == 116 { literal = "true"; }
    if first == 102 { literal = "false"; }
    if first == 110 { literal = "null"; }
    if literal != "" {
        if !starts_with_ascii(source, state.cursor, literal) { state.failed = true; return false; }
        state.cursor = state.cursor + text.byte_length(literal);
        return true;
    }
    if first == 45 { state.cursor = state.cursor + 1; }
    usize start = state.cursor;
    if byte_at_or_zero(source, state.cursor) == 48 { state.cursor = state.cursor + 1; }
    else {
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
    }
    if state.cursor == start { state.failed = true; return false; }
    if byte_at_or_zero(source, state.cursor) == 46 {
        state.cursor = state.cursor + 1;
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    if byte_at_or_zero(source, state.cursor) == 101 || byte_at_or_zero(source, state.cursor) == 69 {
        state.cursor = state.cursor + 1;
        if byte_at_or_zero(source, state.cursor) == 43 || byte_at_or_zero(source, state.cursor) == 45 { state.cursor = state.cursor + 1; }
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    return true;
}

bool is_hex_digit(u8 value) {
    return is_digit(value) ||
        (value >= 65 && value <= 70) ||
        (value >= 97 && value <= 102);
}

bool project_json_escape(u8 value) {
    return value == 34 || value == 47 || value == 92 || value == 98 ||
        value == 102 || value == 110 || value == 114 || value == 116;
}

bool is_digit(u8 value) {
    return value >= 48 && value <= 57;
}

bool project_json_space(u8 value) {
    return value == 32 || value == 9 || value == 10 || value == 13;
}

struct Sh39PlatformChecks { DBuffer values; usize total; usize passed; }

bool span_equals_ascii(text source, usize start, usize length, text expected) {
    return length == text.byte_length(expected) &&
        starts_with_ascii(source, start, expected);
}

unsafe ptr byte sh28_platform_pointer(usize value) { return null; }

unsafe bool module_cache_compiler_file_hash(text path, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if digest == null { return false; }
    if cli_cache_file_sha256_runtime(path, 33554432, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else {
        ptr byte data;
        usize length;
        status loaded = cli_coff_read_bounded_object(path, 33554432, out data, out length);
        if !loaded.ok { return false; }
        module_cache_compiler_hash(data, length, output);
        memory.free(data);
    }
    return output.ok && output.length == 64;
}

unsafe void module_cache_digest(ptr byte data, usize length, ref DBuffer output) {
    if length >= 4096 { module_cache_compiler_hash(data, length, output); }
    else { winmd_sha256_hex(data, length, output); }
}

// The platform acceleration is optional. The exact OpenC implementation is
// the fallback and remains the oracle for all source and object digests.
unsafe void module_cache_compiler_hash(ptr byte data, usize length, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if cli_cache_sha256_runtime(data, length, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else { winmd_sha256_hex(data, length, output); }
}

unsafe bool cli_cache_sha256_runtime(ptr byte data, usize length, ptr byte digest) {
    return false;
}

unsafe bool cli_cache_file_sha256_runtime(text path, usize limit, ptr byte digest) {
    return false;
}

// Compiler-private native runtime hook. Older bootstrap compilers emit this
// fail-closed body; the next native generation owns the bounded reader.
unsafe status cli_coff_read_bounded_object(
    text object_path,
    usize max_bytes,
    out ptr byte data,
    out usize length
) {
    return status{ code = 1 };
}

bool sh39_platform_word_byte(u8 value) { return (value >= 48 && value <= 57) || (value >= 65 && value <= 90) || (value >= 97 && value <= 122) || value == 95; }

usize native_parse_usize(text value) {
    usize result = 0;
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, cursor);
        if octet < 48 || octet > 57 { return 0; }
        result = result * 10 + cast(usize, octet - 48);
        cursor = cursor + 1;
    }
    return result;
}

unsafe text sh39_library_next(text array, ref JsonState state) {
    project_json_skip_space(array, state);
    if state.cursor == 0 { if !project_json_take(array, state, 91) { return ""; } }
    else if byte_at_or_zero(array, state.cursor) == 44 { state.cursor = state.cursor + 1; }
    project_json_skip_space(array, state); if byte_at_or_zero(array, state.cursor) == 93 { state.cursor = state.cursor + 1; return ""; }
    usize start = state.cursor; if !sh39_json_value(array, state, 1) { state.failed = true; return ""; }
    text value = sh39_library_slice(array, start, state.cursor - start); project_json_skip_space(array, state);
    if byte_at_or_zero(array, state.cursor) != 44 && byte_at_or_zero(array, state.cursor) != 93 { state.failed = true; return ""; } return value;
}

unsafe text sh39_library_decode(text raw) {
    usize length = text.byte_length(raw); if length < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, length - 1) != 34 { return ""; }
    DBuffer decoded = d_buffer_create(length + 1); usize cursor = 1; usize end = length - 1;
    while decoded.ok && cursor < end {
        u8 value = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if value != 92 { if value < 32 || value == 34 { decoded.ok = false; break; } d_put_byte(decoded, value); continue; }
        if cursor == end { decoded.ok = false; break; } u8 escaped = byte_at_or_zero(raw, cursor); cursor = cursor + 1;
        if escaped == 34 || escaped == 92 || escaped == 47 { d_put_byte(decoded, escaped); }
        else if escaped == 98 { d_put_byte(decoded, 8); } else if escaped == 102 { d_put_byte(decoded, 12); }
        else if escaped == 110 { d_put_byte(decoded, 10); } else if escaped == 114 { d_put_byte(decoded, 13); } else if escaped == 116 { d_put_byte(decoded, 9); }
        else if escaped == 117 {
            if end - cursor < 4 { decoded.ok = false; break; } usize scalar = 0; usize count = 0;
            while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } scalar = scalar * 16 + digit; cursor = cursor + 1; count = count + 1; }
            if !decoded.ok { break; }
            if scalar >= 55296 && scalar <= 56319 {
                if end - cursor < 6 || byte_at_or_zero(raw, cursor) != 92 || byte_at_or_zero(raw, cursor + 1) != 117 { decoded.ok = false; break; }
                cursor = cursor + 2; usize low = 0; count = 0;
                while count < 4 { usize digit = sh39_library_digit(byte_at_or_zero(raw, cursor)); if digit > 15 { decoded.ok = false; break; } low = low * 16 + digit; cursor = cursor + 1; count = count + 1; }
                if !decoded.ok || low < 56320 || low > 57343 { decoded.ok = false; break; } scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
            } else if scalar >= 56320 && scalar <= 57343 { decoded.ok = false; break; }
            sh28_platform_put_scalar(decoded, scalar);
        } else { decoded.ok = false; }
    }
    if !decoded.ok { d_buffer_destroy(decoded); return ""; } return d_buffer_text(decoded);
}

unsafe usize sh39_platform_rva(ref DBuffer bytes, ref Sh39PlatformPe image, usize rva, usize length) {
    if !image.valid { return bytes.length; }
    if rva < image.headers && length <= image.headers - rva && sh39_platform_span(bytes, rva, length) { return rva; }
    usize index = 0; usize result = bytes.length;
    while index < image.sections {
        usize at = image.table + index * 40; usize start = sh39_platform_number(bytes, at + 12, 4); usize raw = sh39_platform_number(bytes, at + 16, 4);
        if rva >= start && rva - start < raw && length <= raw - (rva - start) {
            usize offset = sh39_platform_number(bytes, at + 20, 4) + rva - start;
            if result != bytes.length || !sh39_platform_span(bytes, offset, length) { return bytes.length; } result = offset;
        }
        index = index + 1;
    }
    return result;
}

unsafe void sh28_platform_put_scalar(ref DBuffer buffer, usize scalar) {
    if scalar < 128 { d_put_byte(buffer, cast(u8, scalar)); }
    else if scalar < 2048 {
        d_put_byte(buffer, cast(u8, (scalar >> 6) | cast(usize, 192)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else if scalar < 65536 {
        d_put_byte(buffer, cast(u8, (scalar >> 12) | cast(usize, 224)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    } else {
        d_put_byte(buffer, cast(u8, (scalar >> 18) | cast(usize, 240)));
        d_put_byte(buffer, cast(u8, ((scalar >> 12) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, ((scalar >> 6) & 63) | cast(usize, 128)));
        d_put_byte(buffer, cast(u8, (scalar & 63) | cast(usize, 128)));
    }
}

unsafe bool sh39_platform_imports(ref DBuffer bytes, ref Sh39PlatformPe image, ref DBuffer dlls, ref DBuffer functions) {
    usize rva = sh39_platform_directory(bytes, image, 1, false); usize size = sh39_platform_directory(bytes, image, 1, true);
    if !image.valid || rva == 0 || size < 20 || size > 1048576 { return false; } usize offset = 0;
    while offset + 20 <= size {
        usize at = sh39_platform_rva(bytes, image, rva + offset, 20); if at == bytes.length { return false; }
        usize lookup = sh39_platform_number(bytes, at, 4); usize name = sh39_platform_number(bytes, at + 12, 4); usize iat = sh39_platform_number(bytes, at + 16, 4);
        if lookup == 0 && name == 0 && iat == 0 { return dlls.ok && functions.ok; }
        text dll = sh39_platform_cstring(bytes, image, name); if dll == "" { return false; }
        usize cursor = 0; while cursor < text.byte_length(dll) { u8 value = byte_at_or_zero(dll, cursor); if value >= 65 && value <= 90 { value = value + 32; } d_put_byte(dlls, value); cursor = cursor + 1; } d_put_byte(dlls, 10);
        if lookup == 0 { lookup = iat; } usize entry = 0; bool terminated = false;
        while entry < 65536 {
            usize thunk = sh39_platform_rva(bytes, image, lookup + entry * 8, 8); if thunk == bytes.length { return false; }
            usize value = sh39_platform_number(bytes, thunk, 8); if value == 0 { terminated = true; break; }
            if value >> 63 != 0 { return false; } text function = sh39_platform_cstring(bytes, image, value + 2); if function == "" { return false; }
            d_put(functions, function); d_put_byte(functions, 10); entry = entry + 1;
        }
        if !terminated { return false; } offset = offset + 20;
    }
    return false;
}

unsafe usize sh39_platform_directory(ref DBuffer bytes, ref Sh39PlatformPe image, usize index, bool size) {
    if !image.valid || index >= 16 { return 0; } usize offset = image.optional_offset + 112 + index * 8; if size { offset = offset + 4; }
    return sh39_platform_number(bytes, offset, 4);
}

unsafe bool sh39_json_valid(text source) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !sh39_json_value(source, state, 0) { return false; }
    project_json_skip_space(source, state);
    return !state.failed && state.cursor == text.byte_length(source);
}

unsafe bool sh39_platform_json_equal(text left, text right, usize depth) {
    if depth > 16 || left == "" || right == "" { return false; }
    u8 kind = byte_at_or_zero(left, 0); if kind != byte_at_or_zero(right, 0) { return false; }
    if kind == 34 { return sh39_library_decode(left) == sh39_library_decode(right); }
    if kind == 91 {
        JsonState first = JsonState{cursor = 0, failed = false}; JsonState second = JsonState{cursor = 0, failed = false};
        while !first.failed && !second.failed {
            text one = sh39_library_next(left, first); text two = sh39_library_next(right, second);
            if one == "" || two == "" { return one == "" && two == "" && !first.failed && !second.failed; }
            if !sh39_platform_json_equal(one, two, depth + 1) { return false; }
        }
        return false;
    }
    if kind != 123 { return left == right; }
    usize[2] counts = {0, 0}; text[2] objects = {left, right}; usize side = 0;
    while side < 2 {
        JsonState state = JsonState{cursor = 0, failed = false}; text object = objects[side]; if !project_json_take(object, state, 123) { return false; }
        while !state.failed {
            project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            TextSpan key = project_json_string(object, state); text name = sh39_library_slice(object, key.start, key.length);
            if !project_json_take(object, state, 58) { return false; } project_json_skip_space(object, state); usize start = state.cursor;
            if !sh39_json_value(object, state, 1) { return false; }
            if side == 0 && !sh39_platform_json_equal(sh39_library_slice(object, start, state.cursor - start), sh39_library_raw(right, name), depth + 1) { return false; }
            counts[side] = counts[side] + 1; project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            if !project_json_take(object, state, 44) { return false; }
        }
        if !project_json_take(object, state, 125) || state.failed { return false; } side = side + 1;
    }
    return counts[0] == counts[1];
}

unsafe text sh39_library_field(text source, text name) {
    return sh39_library_decode(sh39_library_raw(source, name));
}

unsafe bool sh39_platform_project_bind(text root, text relative, ref DBuffer bindings) {
    text filename = sh39_library_join(root, relative); usize slash = text.byte_length(filename);
    while slash != 0 && byte_at_or_zero(filename, slash - 1) != 47 && byte_at_or_zero(filename, slash - 1) != 92 { slash = slash - 1; }
    text base = sh39_library_slice(filename, 0, slash); DBuffer project = sh39_library_read(filename, 262144);
    bool okay = project.ok && sh39_platform_bind(root, relative, bindings); text modules = sh39_library_raw(d_buffer_text(project), "modules");
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    if !project_json_take(modules, state, 123) { d_buffer_destroy(project); return false; }
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; }
        project_json_skip_space(modules, state); usize start = state.cursor; if !sh39_json_value(modules, state, 1) { break; }
        text paths = sh39_library_slice(modules, start, state.cursor - start); JsonState items = JsonState{cursor = 0, failed = false};
        while !items.failed {
            text item = sh39_library_next(paths, items); if item == "" { break; }
            okay = sh39_library_hash_input(sh39_library_join(base, sh39_library_decode(item)), 33554432, bindings) && okay; count = count + 1;
        }
        if items.failed { okay = false; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_buffer_destroy(project); return okay && !state.failed && count != 0;
}

unsafe text sh39_platform_cstring(ref DBuffer bytes, ref Sh39PlatformPe image, usize rva) {
    usize length = 0; usize first = sh39_platform_rva(bytes, image, rva, 1); if first == bytes.length { return ""; }
    while length < 4096 {
        usize at = sh39_platform_rva(bytes, image, rva + length, 1); if at != first + length || at == bytes.length { return ""; }
        if *(bytes.data + at) == cast(byte, 0) { return text.from_utf8(bytes.data + first, length); } length = length + 1;
    }
    return "";
}

unsafe void sh28_platform_release_text(text value) {
    ptr byte representation = reinterpret(ptr byte, &value);
    usize address = read_usize(representation, 0);
    if address != 0 { memory.free(sh28_platform_pointer(address)); }
}

unsafe bool sh39_library_put_file(text filename, text value) {
    DBuffer data = d_buffer_create(text.byte_length(value) + 1); d_put(data, value); bool okay = sh39_library_write(filename, data); d_buffer_destroy(data); return okay;
}

unsafe bool sh39_library_hash(text filename, text wanted) {
    DBuffer digest = d_buffer_create(65); bool hashed = cli_workflow_sha256(filename, digest);
    bool same = hashed && digest.ok && digest.length == 64 && d_buffer_text(digest) == wanted; d_buffer_destroy(digest); return same;
}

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

