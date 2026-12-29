import system.io;
import system.memory;
import system.process;
import system.text;

external(c, "CreatePipe") unsafe i32 sh39_capture_pipe(ptr usize reader, ptr usize writer, ptr byte attributes, u32 capacity);
external(c, "SetHandleInformation") unsafe i32 sh39_capture_inherit(usize handle, u32 mask, u32 flags);
external(c, "CreateFileW") unsafe usize sh39_capture_open(ptr const byte path, u32 access, u32 sharing, ptr byte attributes, u32 disposition, u32 flags, usize template_handle);
external(c, "WriteFile") unsafe i32 sh39_capture_write(usize handle, ptr const byte data, u32 count, ptr u32 written, ptr byte overlapped);
external(c, "ReadFile") unsafe i32 sh39_capture_read(usize handle, ptr byte data, u32 count, ptr u32 received, ptr byte overlapped);
external(c, "SetFilePointerEx") unsafe i32 sh39_capture_seek(usize handle, i64 offset, ptr u64 position, u32 origin);
external(c, "DeleteFileW") unsafe i32 sh39_capture_delete(ptr const byte path);
external(c, "CloseHandle") unsafe i32 sh39_capture_close(usize handle);
external(c, "CreateProcessW") unsafe i32 sh39_capture_create_process(ptr const byte application, ptr byte command, ptr byte process_attributes, ptr byte thread_attributes, i32 inherit, u32 flags, ptr byte environment, ptr const byte directory, ptr byte startup, ptr byte information);
external(c, "CreateJobObjectW") unsafe usize sh39_capture_create_job(ptr byte attributes, ptr const byte name);
external(c, "SetInformationJobObject") unsafe i32 sh39_capture_limits(usize job, i32 kind, ptr byte information, u32 length);
external(c, "AssignProcessToJobObject") unsafe i32 sh39_capture_assign(usize job, usize child);
external(c, "ResumeThread") unsafe u32 sh39_capture_resume(usize thread);
external(c, "TerminateJobObject") unsafe i32 sh39_capture_kill(usize job, u32 code);
external(c, "TerminateProcess") unsafe i32 sh39_capture_kill_root(usize child, u32 code);
external(c, "WaitForSingleObject") unsafe u32 sh39_capture_wait(usize handle, u32 milliseconds);
external(c, "GetExitCodeProcess") unsafe i32 sh39_capture_exit(usize handle, ptr u32 code);
external(c, "PeekNamedPipe") unsafe i32 sh39_capture_peek(usize handle, ptr byte buffer, u32 count, ptr u32 received, ptr u32 available, ptr u32 remaining);
external(c, "GetLastError") unsafe u32 sh39_capture_error();
external(c, "GetStdHandle") unsafe usize sh39_capture_standard(i32 identifier);
external(c, "Sleep") unsafe void sh39_capture_sleep(u32 milliseconds);

unsafe i32 sh39_capture_actor() {
    if process.argument_count() != 3 { return 64; }
    text mode = process.argument(2);
    if mode == "streams" { io.print("standard output\n"); io.error("standard error\n"); return 42; }
    if mode == "directory" { io.print(process.current_directory()); return 0; }
    if mode == "unicode-environment" {
        ptr byte name = sh28_platform_utf16("ZZ_OPENC_CAPTURE_TEST"); ptr byte expected = sh28_platform_utf16("世界🙂");
        ptr byte value = memory.alloc(32);
        scope memory.free(name); scope memory.free(expected); scope memory.free(value);
        if name == null || expected == null || value == null { return 1; }
        usize[3] arguments = {sh28_address(name), sh28_address(value), 16}; usize units = 0;
        status loaded = sh39_host_call("GetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 3, units);
        if !loaded.ok || units != 4 { return 1; }
        usize cursor = 0; while cursor < 8 { if *(value + cursor) != *(expected + cursor) { return 1; } cursor = cursor + 1; }
        io.print("世界🙂"); return 0;
    }
    if mode == "sleep" { sh39_capture_sleep(10000); return 0; }
    if mode == "echo" {
        ptr byte data = memory.alloc(4096);
        if data == null { return 1; }
        scope memory.free(data);
        usize input = sh39_capture_standard(-10); usize output = sh39_capture_standard(-11);
        while true {
            u32 received = 0;
            if sh39_capture_read(input, data, 4096, &received, null) == 0 { return 2; }
            if received == 0 { return 0; }
            u32 written = 0;
            if sh39_capture_write(output, data, received, &written, null) == 0 || written != received { return 3; }
        }
    }
    if mode == "flood" {
        usize index = 0;
        while index < 65536 { io.print("0123456789abcdef"); index = index + 1; }
        return 0;
    }
    if mode == "memory" {
        ptr byte allocation = memory.alloc(83886080);
        if allocation == null { return 1; }
        scope memory.free(allocation);
        usize offset = 0;
        while offset < 83886080 { *(allocation + offset) = cast(byte, 7); offset = offset + 4096; }
        sh39_capture_sleep(1000);
        return 0;
    }
    if mode == "child-memory" {
        DBuffer command = d_buffer_create(32768);
        ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner);
        native_put_quoted(command, process.executable_path()); d_put(command, " tool capture-actor memory");
        Sh39Capture result = sh39_capture_create(8192);
        ptr byte result_owner = reinterpret(ptr byte, &result); scope sh39_capture_destroy_owner(result_owner);
        bool complete = command.ok && sh39_process_capture_budget(d_buffer_text(command), "", "", 5000, 536870912, 536870912, result);
        if complete && result.exit_observed && result.exit_code == 0 { return 0; }
        return 1;
    }
    return 64;
}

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
    bool isolated;
    usize launch_error;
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
        root_only_process_limit = false, isolated = false, launch_error = 0};
}

struct Sh39CaptureAttributes { ptr byte list; ptr byte values; usize delete_attributes; bool initialized; bool ok; }

unsafe void sh39_capture_attributes_destroy(ptr byte owner) {
    ref Sh39CaptureAttributes value = *reinterpret(ptr Sh39CaptureAttributes, owner);
    if value.initialized {
        usize[1] arguments = {sh28_address(value.list)}; sh28_platform_call(value.delete_attributes, reinterpret(ptr byte, &arguments), 1);
    }
    memory.free(value.list); memory.free(value.values);
}

unsafe Sh39CaptureAttributes sh39_capture_attributes(usize kernel, ptr byte sid, usize input, usize output, usize errors) {
    Sh39CaptureAttributes value = Sh39CaptureAttributes{list = null, values = null, delete_attributes = 0, initialized = false, ok = false};
    usize initialize; usize update; usize delete_attributes;
    status first = sh28_platform_symbol(kernel, "InitializeProcThreadAttributeList", out initialize); if !first.ok { return value; }
    status second = sh28_platform_symbol(kernel, "UpdateProcThreadAttribute", out update); if !second.ok { return value; }
    status third = sh28_platform_symbol(kernel, "DeleteProcThreadAttributeList", out delete_attributes); if !third.ok { return value; } value.delete_attributes = delete_attributes;
    usize required = 0; usize[4] arguments = {0, 3, 0, sh28_address(reinterpret(ptr byte, &required))};
    if sh28_platform_call(initialize, reinterpret(ptr byte, &arguments), 4) != 0 || sh39_capture_error() != 122 || required == 0 || required > 65536 { return value; }
    value.list = memory.alloc(required); value.values = memory.alloc(64); if value.list == null || value.values == null { return value; }
    usize index = 0; while index < 64 { *(value.values + index) = cast(byte, 0); index = index + 1; }
    arguments[0] = sh28_address(value.list);
    if sh28_platform_call(initialize, reinterpret(ptr byte, &arguments), 4) == 0 { return value; } value.initialized = true;
    memory.store_usize(value.values, sh28_address(sid)); sh28_u32(value.values, 24, 1);
    memory.store_usize(value.values + 32, input); memory.store_usize(value.values + 40, output); memory.store_usize(value.values + 48, errors);
    usize[7] attributes = {sh28_address(value.list), 0, 131081, sh28_address(value.values), 24, 0, 0};
    if sh28_platform_call(update, reinterpret(ptr byte, &attributes), 7) == 0 { return value; }
    attributes[2] = 131086; attributes[3] = sh28_address(value.values + 24); attributes[4] = 4;
    if sh28_platform_call(update, reinterpret(ptr byte, &attributes), 7) == 0 { return value; }
    attributes[2] = 131074; attributes[3] = sh28_address(value.values + 32); attributes[4] = 24;
    if sh28_platform_call(update, reinterpret(ptr byte, &attributes), 7) == 0 { return value; }
    value.ok = true; return value;
}

unsafe bool sh39_capture_environment_valid(ptr byte environment) {
    if environment == null { return false; } usize offset = 0; bool previous = false;
    while offset < 65536 {
        bool zero = *(environment + offset) == cast(byte, 0) && *(environment + offset + 1) == cast(byte, 0);
        if zero && previous { return true; } previous = zero; offset = offset + 2;
    }
    return false;
}

unsafe void sh39_capture_destroy_owner(ptr byte owner) {
    if owner == null { return; }
    ref Sh39Capture value = *reinterpret(ptr Sh39Capture, owner);
    d_buffer_destroy(value.output); d_buffer_destroy(value.errors);
}

unsafe void sh39_capture_close_handle(usize handle) {
    if handle != 0 && handle != ~cast(usize, 0) { sh39_capture_close(handle); }
}

unsafe usize sh39_capture_call(usize address, ptr byte arguments, usize count) {
    if address == 0 || count > 6 { return 0; }
    return sh28_platform_call(address, arguments, count);
}

bool sh39_capture_text_valid(text value) {
    usize index = 0;
    while index < text.byte_length(value) {
        if byte_at_or_zero(value, index) == 0 { return false; }
        index = index + 1;
    }
    return true;
}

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

unsafe bool sh39_process_capture(text command, text directory, text input, usize timeout, ref Sh39Capture result) {
    return sh39_process_capture_budget(command, directory, input, timeout, 268435456, 67108864, result);
}

unsafe bool sh39_process_capture_budget(text command, text directory, text input, usize timeout,
    usize private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_scoped(command, directory, input, timeout, private_limit, private_limit, working_set_limit, result);
}

unsafe bool sh39_process_capture_scoped(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_internal(command, directory, input, timeout, private_limit, job_private_limit, working_set_limit, false, result);
}

unsafe bool sh39_process_capture_orchestrator(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, ref Sh39Capture result) {
    return sh39_process_capture_internal(command, directory, input, timeout, private_limit, job_private_limit, working_set_limit, true, result);
}

unsafe bool sh39_process_capture_internal(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, bool root_only, ref Sh39Capture result) {
    return sh39_process_capture_extended(command, directory, input, timeout, private_limit, job_private_limit, working_set_limit, root_only, null, null, result);
}

unsafe bool sh39_process_capture_isolated(text command, text directory, text input, usize timeout,
    ptr byte environment_utf16, ptr byte appcontainer_sid, ref Sh39Capture result) {
    if appcontainer_sid == null || !sh39_capture_environment_valid(environment_utf16) { return false; }
    return sh39_process_capture_extended(command, directory, input, timeout, 268435456, 268435456, 67108864, false, environment_utf16, appcontainer_sid, result);
}

unsafe bool sh39_process_capture_extended(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, bool root_only,
    ptr byte environment, ptr byte appcontainer_sid, ref Sh39Capture result) {
    return sh39_process_capture_mode(command, directory, input, timeout, private_limit, job_private_limit,
        working_set_limit, root_only, environment, appcontainer_sid, false, result);
}

unsafe bool sh39_process_capture_hidden_console(text command, text directory, usize timeout, ref Sh39Capture result) {
    return sh39_process_capture_mode(command, directory, "", timeout, 268435456, 268435456, 67108864,
        false, null, null, true, result);
}

usize sh39_process_capture_timeout_limit(bool root_only) {
    if root_only { return 18000000; }
    return 10800000;
}

unsafe bool sh39_process_capture_mode(text command, text directory, text input, usize timeout,
    usize private_limit, usize job_private_limit, usize working_set_limit, bool root_only,
    ptr byte environment, ptr byte appcontainer_sid, bool owned_console, ref Sh39Capture result) {
    if timeout == 0 || timeout > sh39_process_capture_timeout_limit(root_only) || !sh39_capture_text_valid(command) ||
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
    Sh39CaptureAttributes extended = Sh39CaptureAttributes{list = null, values = null, delete_attributes = 0, initialized = false, ok = false};
    ptr byte extended_owner = reinterpret(ptr byte, &extended); scope sh39_capture_attributes_destroy(extended_owner);
    u32 creation_flags = 134217732;
    if owned_console {
        if appcontainer_sid != null || environment != null { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; }
        sh28_u32(startup, 60, 1); creation_flags = 20;
    }
    if appcontainer_sid != null {
        extended = sh39_capture_attributes(kernel, appcontainer_sid, input_handle, output_write, error_write);
        if !extended.ok { sh39_capture_close_handle(output_write); sh39_capture_close_handle(error_write); return false; }
        sh28_u32(startup, 0, 112); memory.store_usize(startup + 104, sh28_address(extended.list)); creation_flags = 134743044;
        result.isolated = true;
    }
    if environment != null { creation_flags = creation_flags | 1024; }
    ptr byte clock = native_state + 1616;
    memory.store_usize(arguments, sh28_address(clock));
    if sh39_capture_call(frequency_api, arguments, 1) == 0 { return false; }
    result.ticks_per_second = memory.load_usize(clock);
    if result.ticks_per_second == 0 { return false; }
    if sh39_capture_call(counter_api, arguments, 1) == 0 { return false; }
    usize start_ticks = memory.load_usize(clock);
    usize started = process.monotonic_milliseconds();
    i32 launched = sh39_capture_create_process(null, wide_command, null, null, 1, creation_flags, environment, wide_directory, startup, information);
    if launched == 0 { result.launch_error = sh39_capture_error(); }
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

unsafe void sh39_capture_hex(ref DBuffer report, ref DBuffer bytes) {
    d_put_byte(report, 34); usize index = 0;
    while index < bytes.length && report.ok {
        u8 value = cast(u8, *(bytes.data + index));
        d_put(report, project_hex_digit(cast(usize, value) / 16));
        d_put(report, project_hex_digit(cast(usize, value) % 16)); index = index + 1;
    }
    d_put_byte(report, 34);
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
    d_put(report, ",\"isolated\":"); native_put_bool(report, result.isolated);
    d_put(report, ",\"launch_error\":"); d_put_usize(report, result.launch_error);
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
