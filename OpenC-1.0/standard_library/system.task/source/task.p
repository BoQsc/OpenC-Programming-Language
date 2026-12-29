import system.memory;
import system.text;

export resource Task { own ptr byte state; }

export struct State {
    bool running;
    bool finished;
    bool input_ready;
    bool stdout_closed;
    bool stderr_closed;
    i32 exit_code;
}

export struct ResourceSnapshot {
    u64 working_set_bytes;
    u64 peak_working_set_bytes;
    u64 private_bytes;
    u64 peak_pagefile_bytes;
}

external(c, "K32GetProcessMemoryInfo") unsafe i32 task_memory_info(usize process, ptr byte counters, u32 length);

export status resource_snapshot(ref const Task value, out ResourceSnapshot result) {
    if value.state == null { return status{code = 2}; }
    unsafe {
        usize handle = memory.load_usize(value.state + 8);
        if handle == 0 || handle == ~cast(usize, 0) { return status{code = 2}; }
        memory.Bytes counters; status allocated = memory.allocate(80, out counters); if !allocated.ok { return allocated; }
        scope memory.bytes_destroy(counters); memory.clear(counters); memory.store_usize(counters.data, 80);
        if task_memory_info(handle, counters.data, 80) == 0 { return status{code = 3}; }
        result = ResourceSnapshot{working_set_bytes = cast(u64, memory.load_usize(counters.data + 16)),
            peak_working_set_bytes = cast(u64, memory.load_usize(counters.data + 8)), private_bytes = cast(u64, memory.load_usize(counters.data + 72)),
            peak_pagefile_bytes = cast(u64, memory.load_usize(counters.data + 64))}; return status{code = 0};
    }
}

external(c, "oc_memory_allocate") own ptr byte task_allocate(usize count, usize alignment);
external(c, "oc_memory_release") void task_release(own ptr byte data);
external(c, "oc_memory_clear") void task_clear(ptr byte data, usize count);
external(c, "oc_memory_copy") void task_copy(ptr byte destination, ptr const byte source, usize count);
external(c, "CloseHandle") unsafe i32 task_close_handle(usize handle);
external(c, "GetLastError") unsafe u32 task_error();
external(c, "CreatePipe") unsafe i32 task_pipe(ptr usize reader, ptr usize writer, ptr byte security, u32 size);
external(c, "SetHandleInformation") unsafe i32 task_inherit(usize handle, u32 mask, u32 flags);
external(c, "CreateNamedPipeW") unsafe usize task_named_pipe(ptr const byte name, u32 mode, u32 type, u32 instances, u32 output_size, u32 input_size, u32 timeout, ptr byte security);
external(c, "ConnectNamedPipe") unsafe i32 task_connect(usize handle, ptr byte overlapped);
external(c, "CreateFileW") unsafe usize task_file(ptr const byte name, u32 access, u32 sharing, ptr byte security, u32 disposition, u32 flags, usize template_handle);
external(c, "CreateEventW") unsafe usize task_event(ptr byte security, i32 manual, i32 initial, ptr const byte name);
external(c, "ResetEvent") unsafe i32 task_reset(usize handle);
external(c, "GetOverlappedResult") unsafe i32 task_result(usize handle, ptr byte overlapped, ptr u32 count, i32 wait);
external(c, "CancelIoEx") unsafe i32 task_cancel_io(usize handle, ptr byte overlapped);
external(c, "WriteFile") unsafe i32 task_write(usize handle, ptr const byte buffer, u32 count, ptr u32 written, ptr byte overlapped);
external(c, "ReadFile") unsafe i32 task_read(usize handle, ptr byte buffer, u32 count, ptr u32 received, ptr byte overlapped);
external(c, "PeekNamedPipe") unsafe i32 task_peek(usize handle, ptr byte buffer, u32 size, ptr u32 received, ptr u32 available, ptr u32 remaining);
external(c, "CreateJobObjectW") unsafe usize task_job(ptr byte security, ptr const byte name);
external(c, "SetInformationJobObject") unsafe i32 task_limits(usize job, u32 kind, ptr byte data, u32 length);
external(c, "AssignProcessToJobObject") unsafe i32 task_assign(usize job, usize child);
external(c, "TerminateJobObject") unsafe i32 task_terminate_job(usize job, u32 code);
external(c, "TerminateProcess") unsafe i32 task_terminate(usize child, u32 code);
external(c, "CreateProcessW") unsafe i32 task_create(ptr const byte program, ptr byte command, ptr byte process_security, ptr byte thread_security, i32 inherit, u32 flags, ptr byte variables, ptr const byte directory, ptr byte startup, ptr byte information);
external(c, "ResumeThread") unsafe u32 task_resume(usize thread);
external(c, "WaitForSingleObject") unsafe u32 task_wait(usize handle, u32 milliseconds);
external(c, "GetExitCodeProcess") unsafe i32 task_exit_code(usize child, ptr u32 code);
external(c, "GetTickCount64") unsafe u64 task_ticks();
external(c, "GetCurrentProcessId") unsafe u32 task_pid();
external(c, "CompareStringOrdinal") unsafe i32 task_compare(ptr const byte first, i32 first_length, ptr const byte second, i32 second_length, i32 ignore_case);

bool valid_text(text value) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character; status read = text.byte_at(value, cursor, out character);
        if !read.ok { return false; }
        if character == 0 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe void close_slot(ptr byte state, usize offset) {
    usize handle = memory.load_usize(state + offset);
    if handle != 0 && handle != ~cast(usize, 0) { task_close_handle(handle); }
    memory.store_usize(state + offset, 0);
}

unsafe void stop_input(ptr byte state) {
    usize handle = memory.load_usize(state + 16);
    if handle != 0 && memory.load_usize(state + 48) != 0 {
        task_cancel_io(handle, state + 192);
        u32 count = 0; task_result(handle, state + 192, &count, 1);
        memory.store_usize(state + 48, 0);
    }
    close_slot(state, 16); memory.store_usize(state + 56, 1);
}

unsafe void stop_task(ptr byte state, usize reason) {
    if memory.load_usize(state + 104) == 0 { memory.store_usize(state + 104, reason); }
    usize job = memory.load_usize(state);
    if job != 0 { task_terminate_job(job, 1); }
    usize child = memory.load_usize(state + 8);
    if child != 0 { task_terminate(child, 1); }
    stop_input(state);
}

unsafe void destroy_state(ptr byte state) {
    if state == null { return; }
    stop_task(state, 6);
    usize child = memory.load_usize(state + 8);
    if child != 0 { task_wait(child, 5000); }
    close_slot(state, 176); close_slot(state, 168); close_slot(state, 160); close_slot(state, 152);
    close_slot(state, 40); close_slot(state, 32); close_slot(state, 24);
    close_slot(state, 8); close_slot(state, 0);
    task_release(state);
}

unsafe bool put(ref memory.Bytes buffer, ref usize used, u8 value) {
    if used >= buffer.length { return false; }
    *(buffer.data + used) = cast(byte, value); used = used + 1; return true;
}

unsafe bool quote(ref memory.Bytes buffer, ref usize used, text value) {
    if !valid_text(value) || !put(buffer, used, 34) { return false; }
    usize cursor = 0; usize slashes = 0;
    while cursor < text.byte_length(value) {
        u8 character; status read = text.byte_at(value, cursor, out character);
        if !read.ok { return false; }
        cursor = cursor + 1;
        if character == 92 { slashes = slashes + 1; continue; }
        usize repeat = slashes; if character == 34 { repeat = slashes * 2 + 1; }
        while repeat > 0 { if !put(buffer, used, 92) { return false; } repeat = repeat - 1; }
        slashes = 0; if !put(buffer, used, character) { return false; }
    }
    slashes = slashes * 2;
    while slashes > 0 { if !put(buffer, used, 92) { return false; } slashes = slashes - 1; }
    return put(buffer, used, 34);
}

status command_line(text program, const text[] arguments, out memory.Bytes result) {
    memory.Bytes bytes; status allocated = memory.allocate(131072, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes); usize used = 0;
    unsafe { if !quote(bytes, used, program) { return status{code = 2}; } }
    usize index = 0;
    while index < arguments.length {
        unsafe { if !put(bytes, used, 32) || !quote(bytes, used, arguments[index]) { return status{code = 2}; } }
        index = index + 1;
    }
    bytes.length = used; text decoded; status converted = text.decode_utf8(bytes, out decoded);
    if !converted.ok { return converted; }
    memory.Bytes encoded; status wide = text.encode_utf16(decoded, true, out encoded); if !wide.ok { return wide; }
    if encoded.length > 65534 { memory.bytes_destroy(encoded); return status{code = 2}; }
    result = encoded; return status{code = 0};
}

status compare_environment(text first, text second, out i32 order) {
    memory.Bytes left; status left_encoded = text.encode_utf16(first, true, out left); if !left_encoded.ok { return left_encoded; }
    scope memory.bytes_destroy(left);
    memory.Bytes right; status right_encoded = text.encode_utf16(second, true, out right); if !right_encoded.ok { return right_encoded; }
    scope memory.bytes_destroy(right);
    usize left_count = 0; usize right_count = 0;
    unsafe {
        while left_count * 2 + 1 < left.length {
            if *(left.data + left_count * 2) == cast(byte, 61) && *(left.data + left_count * 2 + 1) == cast(byte, 0) { break; }
            left_count = left_count + 1;
        }
        while right_count * 2 + 1 < right.length {
            if *(right.data + right_count * 2) == cast(byte, 61) && *(right.data + right_count * 2 + 1) == cast(byte, 0) { break; }
            right_count = right_count + 1;
        }
        i32 compared = task_compare(left.data, cast(i32, left_count), right.data, cast(i32, right_count), 1);
        if compared == 0 { return status{code = 3}; }
        order = compared - 2; return status{code = 0};
    }
}

status environment_block(const text[] variables, out memory.Bytes result) {
    usize[64] ordering = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    usize index = 0;
    while index < variables.length {
        text entry = variables[index]; if !valid_text(entry) { return status{code = 2}; }
        usize equals; status found = text.find(entry, "=", 0, out equals); if !found.ok { return status{code = 2}; }
        if equals == 0 { return status{code = 2}; }
        usize position = index;
        while position > 0 {
            i32 compared; status comparison = compare_environment(variables[ordering[position - 1]], entry, out compared);
            if !comparison.ok { return comparison; }
            if compared == 0 { return status{code = 2}; }
            if compared < 0 { break; }
            ordering[position] = ordering[position - 1]; position = position - 1;
        }
        ordering[position] = index; index = index + 1;
    }
    memory.Bytes bytes; status allocated = memory.allocate(131072, out bytes); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(bytes); usize used = 0; index = 0;
    while index < variables.length {
        text entry = variables[ordering[index]]; usize cursor = 0;
        while cursor < text.byte_length(entry) {
            u8 character; status read = text.byte_at(entry, cursor, out character); if !read.ok { return read; }
            unsafe { if !put(bytes, used, character) { return status{code = 2}; } }
            cursor = cursor + 1;
        }
        unsafe { if !put(bytes, used, 0) { return status{code = 2}; } }
        index = index + 1;
    }
    unsafe { if !put(bytes, used, 0) { return status{code = 2}; } if variables.length == 0 { if !put(bytes, used, 0) { return status{code = 2}; } } }
    bytes.length = used; text decoded; status converted = text.decode_utf8(bytes, out decoded); if !converted.ok { return converted; }
    memory.Bytes encoded; status wide = text.encode_utf16(decoded, false, out encoded); if !wide.ok { return wide; }
    if encoded.length > 65534 { memory.bytes_destroy(encoded); return status{code = 2}; }
    result = encoded; return status{code = 0};
}

unsafe status launch(ptr byte state, ref memory.Bytes application, ref memory.Bytes command, ref memory.Bytes directory,
    ref memory.Bytes variables, bool inherit_environment, usize memory_limit) {
    memory.Bytes security; status security_allocated = memory.allocate(24, out security); if !security_allocated.ok { return security_allocated; }
    scope memory.bytes_destroy(security); memory.clear(security); memory.store_usize(security.data, 24); memory.store_usize(security.data + 16, 1);
    usize address = *reinterpret(ptr usize, &state);
    text identifier; status formatted = text.format_u64(cast(u64, address), out identifier); if !formatted.ok { return formatted; }
    text process_id; status pid_formatted = text.format_u64(cast(u64, task_pid()), out process_id); if !pid_formatted.ok { return pid_formatted; }
    text name = text.concat(text.concat("\\\\.\\pipe\\OpenC-task-", process_id), text.concat("-", identifier));
    memory.Bytes pipe_name; status named = text.encode_utf16(name, true, out pipe_name); if !named.ok { return named; }
    scope memory.bytes_destroy(pipe_name);
    usize input = task_named_pipe(pipe_name.data, 1074266114, 8, 1, 16384, 16384, 0, null);
    if input == ~cast(usize, 0) { return status{code = 3}; }
    memory.store_usize(state + 16, input);
    usize input_child = task_file(pipe_name.data, 2147483648, 0, security.data, 3, 0, 0);
    if input_child == ~cast(usize, 0) { return status{code = 3}; }
    memory.store_usize(state + 152, input_child);
    usize event_handle = task_event(null, 1, 0, null); if event_handle == 0 { return status{code = 3}; }
    memory.store_usize(state + 40, event_handle); memory.store_usize(state + 216, event_handle);
    if task_connect(input, state + 192) == 0 && task_error() != 535 { return status{code = 3}; }
    usize output_read = 0; usize output_write = 0;
    if task_pipe(&output_read, &output_write, security.data, 16384) == 0 { return status{code = 3}; }
    memory.store_usize(state + 24, output_read); memory.store_usize(state + 160, output_write);
    usize errors_read = 0; usize errors_write = 0;
    if task_pipe(&errors_read, &errors_write, security.data, 16384) == 0 { return status{code = 3}; }
    memory.store_usize(state + 32, errors_read); memory.store_usize(state + 168, errors_write);
    if task_inherit(output_read, 1, 0) == 0 || task_inherit(errors_read, 1, 0) == 0 { return status{code = 3}; }
    usize job = task_job(null, null); if job == 0 { return status{code = 3}; } memory.store_usize(state, job);
    memory.Bytes limits; status allocated = memory.allocate(144, out limits); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(limits); memory.clear(limits); memory.store_usize(limits.data + 16, 8704); memory.store_usize(limits.data + 120, memory_limit);
    if task_limits(job, 9, limits.data, 144) == 0 { return status{code = 3}; }
    memory.Bytes startup; status startup_allocated = memory.allocate(104, out startup); if !startup_allocated.ok { return startup_allocated; }
    scope memory.bytes_destroy(startup); memory.clear(startup); memory.store_usize(startup.data, 104); memory.store_usize(startup.data + 60, 256);
    memory.store_usize(startup.data + 80, input_child); memory.store_usize(startup.data + 88, output_write); memory.store_usize(startup.data + 96, errors_write);
    memory.Bytes information; status information_allocated = memory.allocate(24, out information); if !information_allocated.ok { return information_allocated; }
    scope memory.bytes_destroy(information); memory.clear(information);
    ptr byte environment = variables.data; if inherit_environment { environment = null; }
    ptr byte working = directory.data; if directory.length == 2 { working = null; }
    if task_create(application.data, command.data, null, null, 1, 134218756, environment, working, startup.data, information.data) == 0 { return status{code = 3}; }
    usize child = memory.load_usize(information.data); usize thread = memory.load_usize(information.data + 8);
    memory.store_usize(state + 8, child); memory.store_usize(state + 176, thread);
    if task_assign(job, child) == 0 { return status{code = 3}; }
    if task_resume(thread) == 4294967295 { return status{code = 3}; }
    close_slot(state, 176); close_slot(state, 168); close_slot(state, 160); close_slot(state, 152);
    memory.store_usize(state + 64, cast(usize, task_ticks())); return status{code = 0};
}

export status start(text program, const text[] arguments, text directory, const text[] variables,
    u32 timeout_ms, usize output_limit, usize memory_limit, out Task result) {
    if text.byte_length(program) == 0 || !valid_text(program) || !valid_text(directory) || arguments.length > 64 || variables.length > 64 ||
        timeout_ms == 0 || timeout_ms > 300000 || output_limit == 0 || output_limit > 67108864 || memory_limit < 8388608 || memory_limit > 268435456 { return status{code = 2}; }
    memory.Bytes command; status commanded = command_line(program, arguments, out command); if !commanded.ok { return commanded; }
    scope memory.bytes_destroy(command);
    memory.Bytes application; status encoded = text.encode_utf16(program, true, out application); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(application);
    memory.Bytes cwd; status cwd_encoded = text.encode_utf16(directory, true, out cwd); if !cwd_encoded.ok { return cwd_encoded; }
    scope memory.bytes_destroy(cwd);
    memory.Bytes environment; status environment_encoded = environment_block(variables, out environment); if !environment_encoded.ok { return environment_encoded; }
    scope memory.bytes_destroy(environment);
    ptr byte state = task_allocate(16640, 8); if state == null { return status{code = 3}; }
    unsafe {
        task_clear(state, 16640); memory.store_usize(state + 72, cast(usize, timeout_ms)); memory.store_usize(state + 80, output_limit);
        status launched = launch(state, application, command, cwd, environment, variables.length == 0, memory_limit);
        if !launched.ok { destroy_state(state); return launched; }
    }
    result = Task{own state = state}; return status{code = 0};
}

unsafe status progress(ptr byte state) {
    usize reason = memory.load_usize(state + 104); if reason != 0 { return status{code = cast(i32, reason)}; }
    if memory.load_usize(state + 112) == 0 {
        u32 waited = task_wait(memory.load_usize(state + 8), 0);
        if waited == 0 {
            u32 code = 0; if task_exit_code(memory.load_usize(state + 8), &code) == 0 { stop_task(state, 3); return status{code = 3}; }
            memory.store_usize(state + 112, 1); memory.store_usize(state + 120, cast(usize, code));
            task_terminate_job(memory.load_usize(state), 1); stop_input(state);
        } else if waited != 258 { stop_task(state, 3); return status{code = 3}; }
    }
    if memory.load_usize(state + 48) != 0 {
        u32 count = 0;
        if task_result(memory.load_usize(state + 16), state + 192, &count, 0) != 0 {
            memory.store_usize(state + 48, 0);
            if cast(usize, count) != memory.load_usize(state + 184) { stop_task(state, 3); return status{code = 3}; }
        }
        else {
            u32 error_code = task_error();
            if error_code == 109 || error_code == 232 { stop_input(state); }
            else if error_code != 996 { stop_task(state, 3); return status{code = 3}; }
        }
    }
    if memory.load_usize(state + 56) != 0 && memory.load_usize(state + 48) == 0 { close_slot(state, 16); }
    usize stream = 0;
    while stream < 2 {
        usize closed_offset = 128 + stream * 8;
        if memory.load_usize(state + closed_offset) == 0 {
            u32 available = 0;
            if task_peek(memory.load_usize(state + 24 + stream * 8), null, 0, null, &available, null) == 0 {
                if task_error() == 109 { memory.store_usize(state + closed_offset, 1); }
                else { stop_task(state, 3); return status{code = 3}; }
            } else if cast(usize, available) > memory.load_usize(state + 80) - memory.load_usize(state + 88 + stream * 8) {
                stop_task(state, 5); return status{code = 5};
            }
        }
        stream = stream + 1;
    }
    bool finished = memory.load_usize(state + 112) != 0 && memory.load_usize(state + 128) != 0 && memory.load_usize(state + 136) != 0;
    if !finished && task_ticks() - cast(u64, memory.load_usize(state + 64)) >= cast(u64, memory.load_usize(state + 72)) {
        stop_task(state, 4); return status{code = 4};
    }
    return status{code = 0};
}

export status poll(ref Task value, u32 wait_ms, out State result) {
    if value.state == null || wait_ms > 1000 { return status{code = 2}; }
    unsafe {
        status advanced = progress(value.state); if !advanced.ok { return advanced; }
        if wait_ms != 0 && memory.load_usize(value.state + 112) == 0 {
            usize elapsed = cast(usize, task_ticks() - cast(u64, memory.load_usize(value.state + 64)));
            usize remaining = 0;
            if elapsed < memory.load_usize(value.state + 72) { remaining = memory.load_usize(value.state + 72) - elapsed; }
            u32 duration = wait_ms; if cast(usize, duration) > remaining { duration = cast(u32, remaining); }
            if duration > 5 { duration = 5; }
            task_wait(memory.load_usize(value.state + 8), duration);
            status waited = progress(value.state); if !waited.ok { return waited; }
        }
        bool exited = memory.load_usize(value.state + 112) != 0;
        bool output_closed = memory.load_usize(value.state + 128) != 0; bool errors_closed = memory.load_usize(value.state + 136) != 0;
        result = State{running = !exited, finished = exited && output_closed && errors_closed,
            input_ready = memory.load_usize(value.state + 48) == 0 && memory.load_usize(value.state + 56) == 0,
            stdout_closed = output_closed, stderr_closed = errors_closed, exit_code = reinterpret(i32, cast(u32, memory.load_usize(value.state + 120)))};
        return status{code = 0};
    }
}

export status read_chunk(ref Task value, bool diagnostic, ref memory.Bytes buffer, out usize received) {
    if value.state == null || buffer.data == null || buffer.length == 0 || buffer.length > 65536 { return status{code = 2}; }
    unsafe {
        status advanced = progress(value.state); if !advanced.ok { return advanced; }
        usize stream = 0; if diagnostic { stream = 1; }
        if memory.load_usize(value.state + 128 + stream * 8) != 0 { received = 0; return status{code = 0}; }
        u32 available = 0; usize handle = memory.load_usize(value.state + 24 + stream * 8);
        if task_peek(handle, null, 0, null, &available, null) == 0 {
            if task_error() == 109 { memory.store_usize(value.state + 128 + stream * 8, 1); received = 0; return status{code = 0}; }
            stop_task(value.state, 3); return status{code = 3};
        }
        if available == 0 { received = 0; return status{code = 0}; }
        usize count = cast(usize, available); if count > buffer.length { count = buffer.length; }
        u32 actual = 0;
        if task_read(handle, buffer.data, cast(u32, count), &actual, null) == 0 { stop_task(value.state, 3); return status{code = 3}; }
        usize used = memory.load_usize(value.state + 88 + stream * 8);
        memory.store_usize(value.state + 88 + stream * 8, used + cast(usize, actual));
        received = cast(usize, actual); return status{code = 0};
    }
}

export status write_chunk(ref Task value, ref const memory.Bytes buffer, usize count) {
    if value.state == null || count > buffer.length || count > 16384 || (count != 0 && buffer.data == null) { return status{code = 2}; }
    unsafe {
        status advanced = progress(value.state); if !advanced.ok { return advanced; }
        if memory.load_usize(value.state + 56) != 0 { return status{code = 7}; }
        if memory.load_usize(value.state + 48) != 0 { return status{code = 1}; }
        if count == 0 { return status{code = 0}; }
        task_copy(value.state + 256, buffer.data, count); task_clear(value.state + 192, 32);
        memory.store_usize(value.state + 184, count);
        usize event_handle = memory.load_usize(value.state + 40); memory.store_usize(value.state + 216, event_handle);
        if task_reset(event_handle) == 0 { stop_task(value.state, 3); return status{code = 3}; }
        u32 written = 0;
        if task_write(memory.load_usize(value.state + 16), value.state + 256, cast(u32, count), &written, value.state + 192) != 0 {
            if cast(usize, written) != count { stop_task(value.state, 3); return status{code = 3}; }
            return status{code = 0};
        }
        u32 error_code = task_error();
        if error_code == 997 { memory.store_usize(value.state + 48, 1); return status{code = 0}; }
        if error_code == 109 || error_code == 232 { stop_input(value.state); return status{code = 7}; }
        stop_task(value.state, 3); return status{code = 3};
    }
}

export status end_input(ref Task value) {
    if value.state == null { return status{code = 2}; }
    unsafe {
        status advanced = progress(value.state); if !advanced.ok { return advanced; }
        memory.store_usize(value.state + 56, 1);
        if memory.load_usize(value.state + 48) == 0 { close_slot(value.state, 16); }
        return status{code = 0};
    }
}

export status cancel(ref Task value) {
    if value.state == null { return status{code = 2}; }
    unsafe { stop_task(value.state, 6); }
    return status{code = 0};
}

export void close(own Task value) {
    if value.state == null { return; }
    unsafe { destroy_state(value.state); }
}
