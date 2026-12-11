import system.memory;
import system.text;

external(c, "oc_process_argument_count") usize runtime_argument_count();
external(c, "oc_process_argument") text runtime_argument(usize index, u32 span_id);
external(c, "oc_process_current_directory") text runtime_current_directory();
external(c, "oc_process_executable_directory") text runtime_executable_directory();
external(c, "oc_process_executable_path") text runtime_executable_path();
external(c, "oc_process_run") status runtime_run(text command, out i32 exit_code, out text output);
external(c, "ExitProcess") void runtime_exit(u32 code);

export void exit(i32 code) { unsafe { runtime_exit(reinterpret(u32, code)); } }

export usize argument_count() {
    return runtime_argument_count();
}

export text argument(usize index) {
    return runtime_argument(index, 0);
}

export text current_directory() {
    return runtime_current_directory();
}

export text executable_directory() {
    return runtime_executable_directory();
}

export text executable_path() {
    return runtime_executable_path();
}

export status run(text command, out i32 exit_code, out text output) {
    return runtime_run(command, out exit_code, out output);
}

external(c, "GetEnvironmentVariableW") unsafe u32 environment_read(ptr const byte name, ptr byte value, u32 capacity);
external(c, "GetLastError") unsafe u32 execution_error();
external(c, "SetLastError") unsafe void execution_set_error(u32 code);
external(c, "CloseHandle") unsafe i32 execution_close(usize handle);
external(c, "CreatePipe") unsafe i32 execution_pipe(ptr usize read_handle, ptr usize write_handle, ptr byte security, u32 size);
external(c, "SetHandleInformation") unsafe i32 execution_inherit(usize handle, u32 mask, u32 flags);
external(c, "CreateJobObjectW") unsafe usize execution_job(ptr byte security, ptr const byte name);
external(c, "SetInformationJobObject") unsafe i32 execution_limits(usize job, u32 kind, ptr byte data, u32 length);
external(c, "AssignProcessToJobObject") unsafe i32 execution_assign(usize job, usize child);
external(c, "TerminateJobObject") unsafe i32 execution_terminate_job(usize job, u32 code);
external(c, "TerminateProcess") unsafe i32 execution_terminate(usize child, u32 code);
external(c, "CreateProcessW") unsafe i32 execution_start(ptr const byte program, ptr byte command, ptr byte process_security, ptr byte thread_security, i32 inherit, u32 flags, ptr byte environment_block, ptr const byte directory, ptr byte startup, ptr byte information);
external(c, "ResumeThread") unsafe u32 execution_resume(usize thread);
external(c, "WaitForSingleObject") unsafe u32 execution_wait(usize handle, u32 milliseconds);
external(c, "GetExitCodeProcess") unsafe i32 execution_code(usize child, ptr u32 code);
external(c, "GetTickCount64") unsafe u64 execution_ticks();
external(c, "PeekNamedPipe") unsafe i32 execution_available(usize handle, ptr byte buffer, u32 size, ptr u32 received, ptr u32 available, ptr u32 remaining);
external(c, "ReadFile") unsafe i32 execution_read(usize handle, ptr byte buffer, u32 size, ptr u32 received, ptr byte overlapped);
external(c, "GetStdHandle") unsafe usize execution_standard(u32 kind);
external(c, "CompareStringOrdinal") unsafe i32 execution_compare_names(ptr const byte first, i32 first_length, ptr const byte second, i32 second_length, i32 ignore_case);

bool execution_text_valid(text value) {
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character; status read = text.byte_at(value, cursor, out character);
        if !read.ok { return false; }
        if character == 0 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

export status environment(text name, out text value) {
    if text.byte_length(name) == 0 || !execution_text_valid(name) { return status{code = 2}; }
    usize equals; status found = text.find(name, "=", 0, out equals);
    if found.ok { return status{code = 2}; }
    memory.Bytes encoded; status converted = text.encode_utf16(name, true, out encoded);
    if !converted.ok { return converted; }
    scope memory.bytes_destroy(encoded);
    u32 count; unsafe { execution_set_error(0); count = environment_read(encoded.data, null, 0); }
    if count == 0 { u32 code; unsafe { code = execution_error(); } if code == 0 { value = ""; return status{code = 0}; } if code == 203 { return status{code = 1}; } return status{code = 3}; }
    if count > 32767 { return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(cast(usize, count) * 2, out buffer);
    if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer);
    u32 written; unsafe { execution_set_error(0); written = environment_read(encoded.data, buffer.data, count); }
    if written >= count { return status{code = 3}; }
    if written == 0 { u32 code; unsafe { code = execution_error(); } if code != 0 { return status{code = 3}; } }
    buffer.length = cast(usize, written) * 2; return text.decode_utf16(buffer, false, out value);
}

unsafe void execution_close_owned(usize handle) { if handle != 0 && handle != ~cast(usize, 0) { execution_close(handle); } }
unsafe void execution_close_owner(ptr byte owner) { execution_close_owned(memory.load_usize(owner)); memory.store_usize(owner, 0); }

unsafe bool execution_put(ref memory.Bytes buffer, ref usize used, u8 value) {
    if used >= buffer.length { return false; }
    *(buffer.data + used) = cast(byte, value); used = used + 1; return true;
}

unsafe bool execution_quote(ref memory.Bytes buffer, ref usize used, text value) {
    if !execution_text_valid(value) || !execution_put(buffer, used, 34) { return false; }
    usize cursor = 0; usize slashes = 0;
    while cursor < text.byte_length(value) {
        u8 character; status read = text.byte_at(value, cursor, out character);
        if !read.ok { return false; }
        cursor = cursor + 1;
        if character == 92 { slashes = slashes + 1; continue; }
        usize repeat = slashes; if character == 34 { repeat = slashes * 2 + 1; }
        while repeat > 0 { if !execution_put(buffer, used, 92) { return false; } repeat = repeat - 1; }
        slashes = 0; if !execution_put(buffer, used, character) { return false; }
    }
    slashes = slashes * 2;
    while slashes > 0 { if !execution_put(buffer, used, 92) { return false; } slashes = slashes - 1; }
    return execution_put(buffer, used, 34);
}

unsafe status execution_drain(usize handle, ref memory.Bytes buffer, ref usize used, out bool closed) {
    u32 available = 0;
    if execution_available(handle, null, 0, null, &available, null) == 0 {
        if execution_error() == 109 { closed = true; return status{code = 0}; }
        return status{code = 3};
    }
    if available == 0 { closed = false; return status{code = 0}; }
    if used == buffer.length { return status{code = 5}; }
    usize count = cast(usize, available);
    if count > buffer.length - used { count = buffer.length - used; }
    if count > 65536 { count = 65536; }
    u32 received = 0;
    if execution_read(handle, buffer.data + used, cast(u32, count), &received, null) == 0 { return status{code = 3}; }
    used = used + cast(usize, received); closed = false; return status{code = 0};
}

status execution_capture(ref memory.Bytes application, ref memory.Bytes command, ref memory.Bytes directory,
    ref memory.Bytes variables, bool inherit_environment, u32 timeout_ms,
    ref memory.Bytes output, ref memory.Bytes errors, out i32 exit_code, out usize output_used, out usize errors_used) {
    unsafe {
    memory.Bytes security; status security_allocated = memory.allocate(24, out security); if !security_allocated.ok { return security_allocated; }
    scope memory.bytes_destroy(security); memory.clear(security); memory.store_usize(security.data, 24); memory.store_usize(security.data + 16, 1);
    usize output_read = 0; usize output_write = 0;
    if execution_pipe(&output_read, &output_write, security.data, 0) == 0 { return status{code = 3}; }
    scope execution_close_owned(output_read);
    ptr byte output_owner = reinterpret(ptr byte, &output_write); scope execution_close_owner(output_owner);
    usize errors_read = 0; usize errors_write = 0;
    if execution_pipe(&errors_read, &errors_write, security.data, 0) == 0 { return status{code = 3}; }
    scope execution_close_owned(errors_read);
    ptr byte errors_owner = reinterpret(ptr byte, &errors_write); scope execution_close_owner(errors_owner);
    if execution_inherit(output_read, 1, 0) == 0 || execution_inherit(errors_read, 1, 0) == 0 { return status{code = 3}; }
    usize job = execution_job(null, null); if job == 0 { return status{code = 3}; }
    scope execution_close_owned(job);
    memory.Bytes limits; status limits_allocated = memory.allocate(144, out limits); if !limits_allocated.ok { return limits_allocated; }
    scope memory.bytes_destroy(limits); memory.clear(limits); memory.store_usize(limits.data + 16, 8704); memory.store_usize(limits.data + 120, 268435456);
    if execution_limits(job, 9, limits.data, 144) == 0 { return status{code = 3}; }
    memory.Bytes startup; status startup_allocated = memory.allocate(104, out startup); if !startup_allocated.ok { return startup_allocated; }
    scope memory.bytes_destroy(startup); memory.clear(startup); memory.store_usize(startup.data, 104); memory.store_usize(startup.data + 60, 256);
    memory.store_usize(startup.data + 80, execution_standard(4294967286)); memory.store_usize(startup.data + 88, output_write); memory.store_usize(startup.data + 96, errors_write);
    memory.Bytes information; status information_allocated = memory.allocate(24, out information); if !information_allocated.ok { return information_allocated; }
    scope memory.bytes_destroy(information); memory.clear(information);
    ptr byte environment_block = variables.data; if inherit_environment { environment_block = null; }
    ptr byte working_directory = directory.data; if directory.length == 2 { working_directory = null; }
    if execution_start(application.data, command.data, null, null, 1, 134218756, environment_block, working_directory, startup.data, information.data) == 0 { return status{code = 3}; }
    usize child = memory.load_usize(information.data); usize thread = memory.load_usize(information.data + 8);
    scope execution_close_owned(child); scope execution_close_owned(thread);
    if execution_assign(job, child) == 0 { execution_terminate(child, 1); return status{code = 3}; }
    if execution_resume(thread) == 4294967295 { return status{code = 3}; }
    execution_close_owner(output_owner); execution_close_owner(errors_owner);
    usize stdout_count = 0; usize stderr_count = 0; u64 started = execution_ticks(); bool exited = false; u32 code = 0;
    while true {
        usize previous_stdout = stdout_count;
        usize previous_stderr = stderr_count;
        bool output_closed; status output_read_status = execution_drain(output_read, output, stdout_count, out output_closed);
        if !output_read_status.ok { return output_read_status; }
        bool errors_closed; status errors_read_status = execution_drain(errors_read, errors, stderr_count, out errors_closed);
        if !errors_read_status.ok { return errors_read_status; }
        if !exited {
            u32 waited = execution_wait(child, 0);
            if waited == 0 { if execution_code(child, &code) == 0 { return status{code = 3}; } exited = true; execution_terminate_job(job, 1); }
            else if waited != 258 { return status{code = 3}; }
        }
        if exited && output_closed && errors_closed { break; }
        if execution_ticks() - started >= cast(u64, timeout_ms) { return status{code = 4}; }
        if !exited && stdout_count == previous_stdout && stderr_count == previous_stderr { execution_wait(child, 5); }
    }
    exit_code = reinterpret(i32, code); output_used = stdout_count; errors_used = stderr_count; return status{code = 0};
    }
}

status execution_compare_environment(text first, text second, out i32 order) {
    memory.Bytes left; status left_encoded = text.encode_utf16(first, true, out left);
    if !left_encoded.ok { return left_encoded; }
    scope memory.bytes_destroy(left);
    memory.Bytes right; status right_encoded = text.encode_utf16(second, true, out right);
    if !right_encoded.ok { return right_encoded; }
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
        i32 compared = execution_compare_names(left.data, cast(i32, left_count), right.data, cast(i32, right_count), 1);
        if compared == 0 { return status{code = 3}; }
        order = compared - 2; return status{code = 0};
    }
}

export status execute(text program, const text[] arguments, text directory, const text[] variables,
    u32 timeout_ms, usize output_limit, out i32 exit_code, out memory.Bytes output, out memory.Bytes errors) {
    if text.byte_length(program) == 0 || !execution_text_valid(program) || !execution_text_valid(directory) ||
        arguments.length > 64 || variables.length > 64 || timeout_ms == 0 || timeout_ms > 300000 || output_limit == 0 || output_limit > 4194304 { return status{code = 2}; }
    memory.Bytes command_bytes; status command_allocated = memory.allocate(131072, out command_bytes); if !command_allocated.ok { return command_allocated; }
    scope memory.bytes_destroy(command_bytes); usize used = 0;
    unsafe { if !execution_quote(command_bytes, used, program) { return status{code = 2}; } }
    usize index = 0;
    while index < arguments.length {
        unsafe { if !execution_put(command_bytes, used, 32) || !execution_quote(command_bytes, used, arguments[index]) { return status{code = 2}; } }
        index = index + 1;
    }
    command_bytes.length = used; text command_text; status command_decoded = text.decode_utf8(command_bytes, out command_text); if !command_decoded.ok { return command_decoded; }
    memory.Bytes command; status command_encoded = text.encode_utf16(command_text, true, out command); if !command_encoded.ok { return command_encoded; }
    scope memory.bytes_destroy(command); if command.length > 65534 { return status{code = 2}; }
    memory.Bytes application; status application_encoded = text.encode_utf16(program, true, out application); if !application_encoded.ok { return application_encoded; }
    scope memory.bytes_destroy(application);
    memory.Bytes cwd; status cwd_encoded = text.encode_utf16(directory, true, out cwd); if !cwd_encoded.ok { return cwd_encoded; }
    scope memory.bytes_destroy(cwd);
    memory.Bytes environment_bytes; status environment_allocated = memory.allocate(131072, out environment_bytes); if !environment_allocated.ok { return environment_allocated; }
    scope memory.bytes_destroy(environment_bytes); usize environment_used = 0; index = 0;
    usize[64] ordering = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    while index < variables.length {
        text entry = variables[index]; if !execution_text_valid(entry) { return status{code = 2}; }
        usize equals; status found = text.find(entry, "=", 0, out equals); if !found.ok { return status{code = 2}; }
        if equals == 0 { return status{code = 2}; }
        usize position = index;
        while position > 0 {
            i32 compared; status comparison = execution_compare_environment(variables[ordering[position - 1]], entry, out compared);
            if !comparison.ok { return comparison; }
            if compared == 0 { return status{code = 2}; }
            if compared < 0 { break; }
            ordering[position] = ordering[position - 1]; position = position - 1;
        }
        ordering[position] = index; index = index + 1;
    }
    index = 0;
    while index < variables.length {
        text entry = variables[ordering[index]];
        usize cursor = 0;
        while cursor < text.byte_length(entry) { u8 character; status read = text.byte_at(entry, cursor, out character); if !read.ok { return read; } unsafe { if !execution_put(environment_bytes, environment_used, character) { return status{code = 2}; } } cursor = cursor + 1; }
        unsafe { if !execution_put(environment_bytes, environment_used, 0) { return status{code = 2}; } }
        index = index + 1;
    }
    unsafe { if !execution_put(environment_bytes, environment_used, 0) { return status{code = 2}; } }
    environment_bytes.length = environment_used; text environment_text; status environment_decoded = text.decode_utf8(environment_bytes, out environment_text); if !environment_decoded.ok { return environment_decoded; }
    memory.Bytes environment_block; status environment_encoded = text.encode_utf16(environment_text, false, out environment_block); if !environment_encoded.ok { return environment_encoded; }
    scope memory.bytes_destroy(environment_block); if environment_block.length > 65534 { return status{code = 2}; }
    memory.Bytes stdout_buffer; status stdout_allocated = memory.allocate(output_limit, out stdout_buffer); if !stdout_allocated.ok { return stdout_allocated; }
    memory.Bytes stderr_buffer; status stderr_allocated = memory.allocate(output_limit, out stderr_buffer); if !stderr_allocated.ok { memory.bytes_destroy(stdout_buffer); return stderr_allocated; }
    i32 code; usize stdout_count; usize stderr_count;
    status captured = execution_capture(application, command, cwd, environment_block, variables.length == 0, timeout_ms, stdout_buffer, stderr_buffer, out code, out stdout_count, out stderr_count);
    if !captured.ok { memory.bytes_destroy(stdout_buffer); memory.bytes_destroy(stderr_buffer); return captured; }
    stdout_buffer.length = stdout_count; stderr_buffer.length = stderr_count;
    exit_code = code; output = stdout_buffer; errors = stderr_buffer; return status{code = 0};
}
