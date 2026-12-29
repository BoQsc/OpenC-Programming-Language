import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;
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

