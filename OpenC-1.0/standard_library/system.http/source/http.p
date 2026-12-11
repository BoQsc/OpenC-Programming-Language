import system.memory;
import system.text;
import system.net;

export struct Options {
    u32 timeout_ms;
    usize byte_limit;
    usize cancel_event;
    bool allow_http;
}

export resource CancelSignal {
    usize handle;
}

struct RequestHandle {
    usize session;
    usize connection;
    usize request;
}

external(c, "WinHttpOpen") unsafe usize client_open(ptr const byte agent, u32 access, ptr const byte proxy, ptr const byte bypass, u32 flags);
external(c, "WinHttpCrackUrl") unsafe i32 client_url(ptr const byte url, u32 length, u32 flags, ptr byte components);
external(c, "WinHttpConnect") unsafe usize client_connect(usize session, ptr const byte host, u16 port, u32 reserved);
external(c, "WinHttpOpenRequest") unsafe usize client_request(usize connection, ptr const byte method, ptr const byte path, ptr const byte version, ptr const byte referer, ptr const byte accept, u32 flags);
external(c, "WinHttpSetTimeouts") unsafe i32 client_timeouts(usize handle, i32 resolve, i32 connect, i32 send, i32 receive);
external(c, "WinHttpSetOption") unsafe i32 client_option(usize handle, u32 option, ptr const byte value, u32 length);
external(c, "WinHttpSendRequest") unsafe i32 client_send(usize request, ptr const byte headers, u32 header_length, ptr const byte data, u32 length, u32 total, usize context);
external(c, "WinHttpReceiveResponse") unsafe i32 client_receive(usize request, ptr byte reserved);
external(c, "WinHttpQueryHeaders") unsafe i32 client_headers(usize request, u32 kind, ptr const byte name, ptr byte buffer, ptr u32 length, ptr u32 index);
external(c, "WinHttpReadData") unsafe i32 client_read(usize request, ptr byte buffer, u32 length, ptr u32 received);
external(c, "WinHttpCloseHandle") unsafe i32 client_close(usize handle);
external(c, "GetTickCount64") unsafe u64 clock_ticks();
external(c, "GetLastError") unsafe u32 provider_error();
external(c, "WaitForSingleObject") unsafe u32 wait_event(usize handle, u32 milliseconds);
external(c, "OpenEventW") unsafe usize signal_open(u32 access, i32 inherit, ptr const byte name);
external(c, "CreateFileW") unsafe usize path_create(ptr const byte path, u32 access, u32 sharing, ptr byte security, u32 creation, u32 attributes, usize template_handle);
external(c, "WriteFile") unsafe i32 path_write(usize handle, ptr const byte data, u32 length, ptr u32 written, ptr byte overlapped);
external(c, "FlushFileBuffers") unsafe i32 path_flush(usize handle);
external(c, "CloseHandle") unsafe i32 path_close(usize handle);
external(c, "DeleteFileW") unsafe i32 path_delete(ptr const byte path);
external(c, "MoveFileExW") unsafe i32 path_replace(ptr const byte source, ptr const byte destination, u32 flags);
external(c, "GetCurrentProcessId") unsafe u32 process_id();

export Options defaults() { return Options{timeout_ms = 30000, byte_limit = 8388608, cancel_event = 0, allow_http = false}; }

export status open_cancel_signal(text name, out CancelSignal result) {
    usize length = text.byte_length(name);
    if length == 0 || length > 768 { return status{code = 2}; }
    usize index = 0;
    while index < length {
        u8 value; status read = text.byte_at(name, index, out value);
        if !read.ok { return status{code = 2}; }
        if value == 0 { return status{code = 2}; }
        index = index + 1;
    }
    memory.Bytes encoded; status converted = text.encode_utf16(name, true, out encoded);
    if !converted.ok { return status{code = 2}; }
    scope memory.bytes_destroy(encoded);
    if encoded.length > 512 { return status{code = 2}; }
    usize handle; unsafe { handle = signal_open(1048576, 0, encoded.data); }
    if handle == 0 { return status{code = 3}; }
    result = CancelSignal{handle = handle}; return status{code = 0};
}

export usize cancel_signal_handle(ref const CancelSignal value) { return value.handle; }

export void cancel_signal_destroy(own CancelSignal value) {
    if value.handle != 0 { unsafe { path_close(value.handle); } }
}

void request_close(RequestHandle handle) {
    unsafe { if handle.request != 0 { client_close(handle.request); }
        if handle.connection != 0 { client_close(handle.connection); }
        if handle.session != 0 { client_close(handle.session); } }
}

status client_failure() {
    u32 code; unsafe { code = provider_error(); }
    if code == 12002 { return status{code = 4}; }
    if code == 12175 || code == 12037 || code == 12038 || code == 12045 || code == 12057 { return status{code = 7}; }
    return status{code = 3};
}

status checkpoint(Options options, u64 started) {
    unsafe {
        if options.cancel_event != 0 { u32 waited = wait_event(options.cancel_event, 0); if waited == 0 { return status{code = 6}; } if waited != 258 { return status{code = 2}; } }
        if clock_ticks() - started >= cast(u64, options.timeout_ms) { return status{code = 4}; }
    }
    return status{code = 0};
}

status operation_failure(Options options, u64 started) {
    status checked = checkpoint(options, started); if !checked.ok { return checked; }
    return client_failure();
}

status phase_timeout(usize handle, Options options, u64 started) {
    status checked = checkpoint(options, started); if !checked.ok { return checked; }
    unsafe {
        u64 elapsed = clock_ticks() - started;
        if elapsed >= cast(u64, options.timeout_ms) { return status{code = 4}; }
        u32 remaining = options.timeout_ms - cast(u32, elapsed); if remaining > 1000 { remaining = 1000; }
        if client_timeouts(handle, cast(i32, remaining), cast(i32, remaining), cast(i32, remaining), cast(i32, remaining)) == 0 { return client_failure(); }
    }
    return status{code = 0};
}

status wide_component(ptr const byte source, usize units, out memory.Bytes result) {
    if units > 16384 { return status{code = 2}; }
    memory.Bytes buffer; status allocated = memory.allocate(units * 2 + 2, out buffer); if !allocated.ok { return allocated; }
    unsafe { usize cursor = 0; while cursor < units * 2 { *(buffer.data + cursor) = *(source + cursor); cursor = cursor + 1; }
        *(buffer.data + units * 2) = cast(byte, 0); *(buffer.data + units * 2 + 1) = cast(byte, 0); }
    result = buffer; return status{code = 0};
}

unsafe ptr byte pointer_from_word(usize word) { ptr byte result = null; *reinterpret(ptr usize, &result) = word; return result; }

status begin_request(text url, Options options, u64 started, out RequestHandle handle, out u32 response_code) {
    if options.timeout_ms == 0 || options.timeout_ms > 300000 || options.byte_limit == 0 || options.byte_limit > 67108864 || text.byte_length(url) == 0 || text.byte_length(url) > 16384 { return status{code = 2}; }
    usize cursor = 0;
    while cursor < text.byte_length(url) { u8 value; status read = text.byte_at(url, cursor, out value); if !read.ok { return status{code = 2}; } if value <= 32 || value == 127 || value == 35 || value == 92 { return status{code = 2}; } cursor = cursor + 1; }
    status checked = checkpoint(options, started); if !checked.ok { return checked; }
    memory.Bytes wide; status encoded = text.encode_utf16(url, true, out wide); if !encoded.ok { return encoded; } scope memory.bytes_destroy(wide);
    memory.Bytes parts; status allocated = memory.allocate(104, out parts); if !allocated.ok { return allocated; } scope memory.bytes_destroy(parts); memory.clear(parts);
    unsafe {
        memory.store_usize(parts.data, 104);
        *reinterpret(ptr u32, parts.data + 32) = 4294967295; *reinterpret(ptr u32, parts.data + 48) = 4294967295;
        *reinterpret(ptr u32, parts.data + 64) = 4294967295; *reinterpret(ptr u32, parts.data + 80) = 4294967295;
        *reinterpret(ptr u32, parts.data + 96) = 4294967295;
        if client_url(wide.data, 0, 0, parts.data) == 0 { return status{code = 2}; }
        u32 scheme = *reinterpret(ptr const u32, parts.data + 20);
        if scheme != 2 && !(scheme == 1 && options.allow_http) { return status{code = 2}; }
        if *reinterpret(ptr const u32, parts.data + 48) != 0 || *reinterpret(ptr const u32, parts.data + 64) != 0 { return status{code = 2}; }
        usize host_length = cast(usize, *reinterpret(ptr const u32, parts.data + 32)); if host_length == 0 { return status{code = 2}; }
        ptr const byte host_source = pointer_from_word(memory.load_usize(parts.data + 24));
        memory.Bytes host; status host_copied = wide_component(host_source, host_length, out host); if !host_copied.ok { return host_copied; } scope memory.bytes_destroy(host);
        usize path_length = cast(usize, *reinterpret(ptr const u32, parts.data + 80)); usize extra_length = cast(usize, *reinterpret(ptr const u32, parts.data + 96));
        if path_length + extra_length > 16384 { return status{code = 2}; }
        memory.Bytes path; status path_allocated = memory.allocate((path_length + extra_length + 2) * 2, out path); if !path_allocated.ok { return path_allocated; } scope memory.bytes_destroy(path);
        usize used = 0; ptr const byte path_source = pointer_from_word(memory.load_usize(parts.data + 72));
        while used < path_length * 2 { *(path.data + used) = *(path_source + used); used = used + 1; }
        if path_length == 0 { *(path.data) = cast(byte, 47); *(path.data + 1) = cast(byte, 0); used = 2; }
        ptr const byte extra_source = pointer_from_word(memory.load_usize(parts.data + 88)); usize extra_cursor = 0;
        while extra_cursor < extra_length * 2 { *(path.data + used) = *(extra_source + extra_cursor); extra_cursor = extra_cursor + 1; used = used + 1; }
        *(path.data + used) = cast(byte, 0); *(path.data + used + 1) = cast(byte, 0);
        memory.Bytes agent; status agent_encoded = text.encode_utf16("OpenC-SH38/1", true, out agent); if !agent_encoded.ok { return agent_encoded; } scope memory.bytes_destroy(agent);
        usize session = client_open(agent.data, 1, null, null, 0); if session == 0 { return client_failure(); }
        u32 retries = 1; u32 protocols = 2048;
        if client_option(session, 4, reinterpret(ptr const byte, &retries), 4) == 0 || client_option(session, 84, reinterpret(ptr const byte, &protocols), 4) == 0 { status failed = client_failure(); client_close(session); return failed; }
        usize connection = client_connect(session, host.data, *reinterpret(ptr const u16, parts.data + 36), 0);
        if connection == 0 { status failed = client_failure(); client_close(session); return failed; }
        u32 flags = 0; if scheme == 2 { flags = 8388608; }
        usize request = client_request(connection, null, path.data, null, null, null, flags);
        if request == 0 { status failed = client_failure(); client_close(connection); client_close(session); return failed; }
        RequestHandle owned = RequestHandle{session = session, connection = connection, request = request};
        u32 disabled = 7; u32 redirect_policy = 0; u32 maximum_headers = 65536;
        if client_option(request, 63, reinterpret(ptr const byte, &disabled), 4) == 0 || client_option(request, 88, reinterpret(ptr const byte, &redirect_policy), 4) == 0 || client_option(request, 91, reinterpret(ptr const byte, &maximum_headers), 4) == 0 {
            status failed = client_failure(); request_close(owned); return failed;
        }
        status send_timeout = phase_timeout(request, options, started); if !send_timeout.ok { request_close(owned); return send_timeout; }
        if client_send(request, null, 0, null, 0, 0, 0) == 0 { status failed = operation_failure(options, started); request_close(owned); return failed; }
        status receive_timeout = phase_timeout(request, options, started); if !receive_timeout.ok { request_close(owned); return receive_timeout; }
        if client_receive(request, null) == 0 { status failed = operation_failure(options, started); request_close(owned); return failed; }
        u32 code = 0; u32 length = 4;
        if client_headers(request, 536870931, null, reinterpret(ptr byte, &code), &length, null) == 0 { status failed = client_failure(); request_close(owned); return failed; }
        status completed = checkpoint(options, started); if !completed.ok { request_close(owned); return completed; }
        response_code = code; handle = owned; return status{code = 0};
    }
}

export status get(text url, Options options, out u32 response_code, out memory.Bytes response) {
    if options.byte_limit > 8388608 { return status{code = 2}; }
    u64 started; unsafe { started = clock_ticks(); }
    RequestHandle handle; u32 code; status opened = begin_request(url, options, started, out handle, out code); if !opened.ok { return opened; } scope request_close(handle);
    memory.Bytes buffer; status allocated = memory.allocate(options.byte_limit + 1, out buffer); if !allocated.ok { return allocated; }
    usize used = 0;
    while true {
        status bounded = phase_timeout(handle.request, options, started); if !bounded.ok { memory.bytes_destroy(buffer); return bounded; }
        usize available = buffer.length - used; if available > 32768 { available = 32768; }
        u32 received = 0;
        unsafe { if client_read(handle.request, buffer.data + used, cast(u32, available), &received) == 0 { status failed = operation_failure(options, started); memory.bytes_destroy(buffer); return failed; } }
        used = used + cast(usize, received);
        if used > options.byte_limit { memory.bytes_destroy(buffer); return status{code = 5}; }
        if received == 0 { break; }
    }
    status completed = checkpoint(options, started); if !completed.ok { memory.bytes_destroy(buffer); return completed; }
    buffer.length = used; response_code = code; response = buffer; return status{code = 0};
}

bool valid_path(text path) {
    if text.byte_length(path) == 0 || text.byte_length(path) > 16000 { return false; }
    usize cursor = 0;
    while cursor < text.byte_length(path) { u8 value; status read = text.byte_at(path, cursor, out value);
        if !read.ok { return false; }
        if value == 0 || value == 42 || value == 63 || value == 34 || value == 60 || value == 62 || value == 124 { return false; }
        if value == 58 && cursor != 1 { return false; } cursor = cursor + 1; }
    return true;
}

status download_into(usize request, usize file, Options options, u64 started, out usize count) {
    memory.Bytes chunk; status allocated = memory.allocate(32768, out chunk); if !allocated.ok { return allocated; } scope memory.bytes_destroy(chunk);
    usize total = 0;
    while true {
        status bounded = phase_timeout(request, options, started); if !bounded.ok { return bounded; }
        u32 received = 0;
        unsafe { if client_read(request, chunk.data, 32768, &received) == 0 { return operation_failure(options, started); } }
        if cast(usize, received) > options.byte_limit - total { return status{code = 5}; }
        if received == 0 { break; } total = total + cast(usize, received);
        u32 cursor = 0;
        while cursor < received { u32 written = 0;
            unsafe { if path_write(file, chunk.data + cast(usize, cursor), received - cursor, &written, null) == 0 || written == 0 { return status{code = 3}; } }
            cursor = cursor + written;
        }
    }
    status completed = checkpoint(options, started); if !completed.ok { return completed; }
    unsafe { if path_flush(file) == 0 { return status{code = 3}; } }
    count = total; return status{code = 0};
}

export status download(text url, text destination, bool replace, Options options, out usize count) {
    if !valid_path(destination) { return status{code = 2}; }
    u64 started; u32 identity; unsafe { started = clock_ticks(); identity = process_id(); }
    RequestHandle handle; u32 code; status opened = begin_request(url, options, started, out handle, out code); if !opened.ok { return opened; } scope request_close(handle);
    if code < 200 || code >= 300 { return status{code = 8}; }
    text process_digits; status formatted_process = text.format_u64(cast(u64, identity), out process_digits); if !formatted_process.ok { return formatted_process; }
    text time_digits; status formatted_time = text.format_u64(started, out time_digits); if !formatted_time.ok { return formatted_time; }
    text temporary = text.concat(text.concat(text.concat(destination, ".openc-"), process_digits), text.concat("-", time_digits));
    memory.Bytes destination_wide; status destination_encoded = text.encode_utf16(destination, true, out destination_wide); if !destination_encoded.ok { return destination_encoded; } scope memory.bytes_destroy(destination_wide);
    usize attempt = 0; usize file = ~cast(usize, 0); text selected_path = "";
    while attempt < 64 {
        text attempt_digits; status formatted_attempt = text.format_u64(cast(u64, attempt), out attempt_digits); if !formatted_attempt.ok { return formatted_attempt; }
        text temporary_path = text.concat(text.concat(temporary, "-"), attempt_digits);
        memory.Bytes temporary_wide; status temporary_encoded = text.encode_utf16(temporary_path, true, out temporary_wide); if !temporary_encoded.ok { return temporary_encoded; } scope memory.bytes_destroy(temporary_wide);
        unsafe { file = path_create(temporary_wide.data, 1073741824, 0, null, 1, 256, 0); }
        if file == ~cast(usize, 0) { u32 error; unsafe { error = provider_error(); } if error == 80 || error == 183 { attempt = attempt + 1; continue; } return status{code = 3}; }
        selected_path = temporary_path; break;
    }
    if file == ~cast(usize, 0) { return status{code = 3}; }
    memory.Bytes selected_wide; status selected_encoded = text.encode_utf16(selected_path, true, out selected_wide);
    if !selected_encoded.ok { unsafe { path_close(file); } return selected_encoded; } scope memory.bytes_destroy(selected_wide);
    usize written; status copied = download_into(handle.request, file, options, started, out written);
    i32 closed; unsafe { closed = path_close(file); }
    if !copied.ok { unsafe { path_delete(selected_wide.data); } return copied; }
    if closed == 0 { unsafe { path_delete(selected_wide.data); } return status{code = 3}; }
    status checked = checkpoint(options, started); if !checked.ok { unsafe { path_delete(selected_wide.data); } return checked; }
    u32 flags = 8; if replace { flags = flags | 1; }
    unsafe { if path_replace(selected_wide.data, destination_wide.data, flags) == 0 { path_delete(selected_wide.data); return status{code = 3}; } }
    count = written; return status{code = 0};
}
