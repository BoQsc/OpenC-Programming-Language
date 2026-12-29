import system.memory;
import system.process;
import system.text;

unsafe bool sh39_network_server_ready(ref Sh39NetworkChild server, ref usize port) {
    usize started = process.monotonic_milliseconds();
    while process.monotonic_milliseconds() - started < 60000 {
        if !sh39_network_child_step(server) { return false; } text output = d_buffer_text(server.output);
        if native_contains(output, "\n") { usize end = 5; while end < server.output.length && byte_at_or_zero(output, end) != 10 { end = end + 1; } if !cli_has_prefix(output, "PORT=") || end == server.output.length { return false; }
            port = native_parse_usize(sh39_library_slice(output, 5, end - 5)); return port > 0 && port <= 65535 && !server.observed; }
        if server.observed { return false; } sh39_capture_sleep(1);
    } return false;
}

unsafe bool sh39_network_server_start(text compiler, text directory, bool script, usize capacity, usize timeout, ref Sh39NetworkChild server, ref usize port) {
    DBuffer command = d_buffer_create(32768); sh39_network_command(compiler, directory, script, command); sh39_library_arg(command, "0");
    DBuffer number = d_buffer_create(64); d_put_usize(number, capacity); sh39_library_arg(command, d_buffer_text(number)); number.length = 0; d_put_usize(number, timeout); sh39_library_arg(command, d_buffer_text(number)); d_buffer_destroy(number);
    bool started = command.ok && sh39_network_child_start(d_buffer_text(command), directory, 600000, server); d_buffer_destroy(command); return started && sh39_network_server_ready(server, port);
}

unsafe bool sh39_network_server_exchange(ref Sh39NetworkApi api, ref Sh39NetworkChild server, usize socket, text request, bool head, usize expected_status, bool fragment) {
    ptr byte request_data = sh28_pointer(memory.load_usize(reinterpret(ptr byte, &request))); usize length = text.byte_length(request); bool sent = false;
    if fragment { usize first = 27; if first > length { return false; } sent = sh39_network_send_all(api, socket, request_data, first, 5000); sh39_capture_sleep(20); sent = sh39_network_send_all(api, socket, request_data + first, length - first, 5000) && sent; }
    else { sent = sh39_network_send_all(api, socket, request_data, length, 5000); } if !sent { return false; }
    DBuffer response = d_buffer_create(65536); ptr byte response_owner = reinterpret(ptr byte, &response); scope d_buffer_destroy_owner(response_owner); usize started = process.monotonic_milliseconds();
    while process.monotonic_milliseconds() - started < 20000 {
        if !sh39_network_child_step(server) { return false; } if response.length == response.capacity { return false; }
        usize received = sh39_network_receive(api, socket, response.data + response.length, response.capacity - response.length);
        if received == 4294967295 { if sh39_network_proc(api, 13, null, 0) != 10035 { return false; } sh39_network_poll_one(api, socket, 256, 1); continue; }
        if received == 0 || received > response.capacity - response.length { return false; } response.length = response.length + received;
        usize boundary = response.length; usize index = 0; while index + 3 < response.length { if sh39_host_number(response.data, index, 4) == 168626701 { boundary = index; break; } index = index + 1; }
        if boundary != response.length { usize wanted = boundary + 4; if !head { wanted = wanted + 12; } if response.length < wanted { continue; } if response.length != wanted { return false; }
            text header = text.from_utf8(response.data, boundary + 4); bool status_match = cli_has_prefix(header, "HTTP/1.1 200 "); if expected_status == 404 { status_match = cli_has_prefix(header, "HTTP/1.1 404 "); }
            return status_match && native_contains(header, "\r\nContent-Length: 12\r\n") && (head || text.from_utf8(response.data + boundary + 4, 12) == "OpenC SH-38\n"); }
    } return false;
}

unsafe usize sh39_network_server_connect(ref Sh39NetworkApi api, usize port) {
    usize socket = sh39_network_connect(api, port); if socket == ~cast(usize, 0) { return socket; } if sh39_network_poll_one(api, socket, 16, 20000) == 0 || !sh39_network_connected(api, socket) { sh39_network_socket_close(api, socket); return ~cast(usize, 0); } return socket;
}

unsafe bool sh39_network_server_drain(ref Sh39NetworkApi api, ref Sh39NetworkChild server, usize socket, usize timeout, bool empty) {
    ptr byte scratch = memory.alloc(65536); if scratch == null { return false; } scope memory.free(scratch); usize started = process.monotonic_milliseconds();
    while process.monotonic_milliseconds() - started < timeout {
        if !sh39_network_child_step(server) { return false; } usize received = sh39_network_receive(api, socket, scratch, 65536);
        if received == 0 { return true; } if received == 4294967295 { usize error = sh39_network_proc(api, 13, null, 0); if error == 10054 || error == 10053 { return true; } if error != 10035 { return false; } sh39_network_poll_one(api, socket, 256, 1); }
        else if empty { return false; }
    } return false;
}

unsafe bool sh39_network_server_stop(ref Sh39NetworkApi api, ref Sh39NetworkChild server, usize port) {
    usize socket = sh39_network_server_connect(api, port); if socket == ~cast(usize, 0) { return false; }
    bool replied = sh39_network_server_exchange(api, server, socket, "GET /stop HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n", false, 200, false); sh39_network_socket_close(api, socket); usize started = process.monotonic_milliseconds();
    while !sh39_network_child_finished(server) && process.monotonic_milliseconds() - started < 10000 { if !sh39_network_child_step(server) { return false; } sh39_capture_sleep(1); }
    return replied && sh39_network_child_finished(server) && !server.failed && server.exit_code == 0 && server.errors.length == 0;
}

unsafe void sh39_network_server_row(text name, text mode, bool okay, ref DBuffer report, ref usize count, ref usize passed) {
    if count != 0 { d_put_byte(report, 44); } d_put(report, "{\"name\":"); sh39_library_json(report, name); d_put(report, ",\"mode\":"); sh39_library_json(report, mode); d_put(report, ",\"status\":"); sh39_put_status(report, okay); d_put_byte(report, 125); count = count + 1; if okay { passed = passed + 1; }
}

unsafe bool sh39_network_server_keepalive(ref Sh39NetworkApi api, ref Sh39NetworkChild server, usize port) {
    usize socket = sh39_network_server_connect(api, port); if socket == ~cast(usize, 0) { return false; }
    bool okay = sh39_network_server_exchange(api, server, socket, "GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n", false, 200, false);
    okay = sh39_network_server_exchange(api, server, socket, "HEAD /health HTTP/1.1\r\nHost: localhost\r\n\r\n", true, 200, false) && okay;
    okay = sh39_network_server_exchange(api, server, socket, "GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n", false, 404, false) && okay;
    okay = sh39_network_server_exchange(api, server, socket, "GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n", false, 200, false) && okay;
    sh39_network_socket_close(api, socket); return okay;
}

unsafe bool sh39_network_server_backpressure(ref Sh39NetworkApi api, ref Sh39NetworkChild server, usize port) {
    usize socket = sh39_network_server_connect(api, port); if socket == ~cast(usize, 0) { return false; } usize receive_size = 1024;
    usize[5] arguments = {socket, 65535, 4098, sh28_address(reinterpret(ptr byte, &receive_size)), 4}; bool okay = sh39_network_proc(api, 11, reinterpret(ptr byte, &arguments), 5) == 0;
    text request = "GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n"; usize index = 0;
    while index < 5 { bool sent = sh39_network_send_all(api, socket, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &request))), text.byte_length(request), 1000); if !sent { break; } sh39_capture_sleep(100); index = index + 1; }
    sh39_capture_sleep(2000); okay = sh39_network_server_drain(api, server, socket, 20000, false) && okay; sh39_network_socket_close(api, socket);
    socket = sh39_network_server_connect(api, port); if socket == ~cast(usize, 0) { return false; }
    okay = sh39_network_server_exchange(api, server, socket, "GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n", false, 200, false) && okay; sh39_network_socket_close(api, socket); return okay;
}

unsafe bool sh39_network_server_cases(text compiler, text directory, bool script, text spec, bool prepared, ref Sh39NetworkApi api, ref DBuffer report, ref usize count, ref usize passed) {
    text mode = "native"; if script { mode = "script"; } Sh39NetworkChild server = sh39_network_child_create(); ptr byte server_owner = reinterpret(ptr byte, &server); scope sh39_network_child_close(server_owner); usize port = 0;
    bool started = prepared && sh39_network_server_start(compiler, directory, script, 8, 1000, server, port); bool all = started;
    bool keepalive = started && sh39_network_server_keepalive(api, server, port); sh39_network_server_row("server-keepalive-head-status", mode, keepalive, report, count, passed); all = keepalive && all;
    usize socket = ~cast(usize, 0); if started { socket = sh39_network_server_connect(api, port); } bool fragmented = socket != ~cast(usize, 0) && sh39_network_server_exchange(api, server, socket, "GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n", false, 200, true);
    sh39_network_socket_close(api, socket); sh39_network_server_row("server-fragmented-request", mode, fragmented, report, count, passed); all = fragmented && all;
    text malformed = sh39_library_raw(spec, "malformed_requests_hex"); JsonState state = JsonState{cursor = 0, failed = false}; usize ordinal = 0;
    while !state.failed { text raw = sh39_library_next(malformed, state); if raw == "" { break; } DBuffer bytes = d_buffer_create(16384); bool decoded = sh39_library_unhex(sh39_library_decode(raw), bytes);
        socket = ~cast(usize, 0); if started { socket = sh39_network_server_connect(api, port); } bool rejected = socket != ~cast(usize, 0) && decoded && sh39_network_send_all(api, socket, bytes.data, bytes.length, 20000) && sh39_network_server_drain(api, server, socket, 20000, true); d_buffer_destroy(bytes); sh39_network_socket_close(api, socket);
        DBuffer name = d_buffer_create(64); d_put(name, "server-reject-"); d_put_usize(name, ordinal); sh39_network_server_row(d_buffer_text(name), mode, rejected, report, count, passed); d_buffer_destroy(name); all = rejected && all; ordinal = ordinal + 1;
    } if state.failed || ordinal != 7 { all = false; }
    socket = ~cast(usize, 0); if started { socket = sh39_network_server_connect(api, port); } text partial = "GET /health HTTP/1.1\r\nHost:"; usize begin = process.monotonic_milliseconds(); bool deadline = socket != ~cast(usize, 0) && sh39_network_send_all(api, socket, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &partial))), text.byte_length(partial), 20000) && sh39_network_server_drain(api, server, socket, 4000, true) && process.monotonic_milliseconds() - begin < 4000;
    sh39_network_socket_close(api, socket); sh39_network_server_row("server-slow-header-deadline", mode, deadline, report, count, passed); all = deadline && all;
    socket = ~cast(usize, 0); if started { socket = sh39_network_server_connect(api, port); } text cancel = "GET /cancel HTTP/1.1\r\nHost: localhost\r\n\r\n"; bool cancelled = socket != ~cast(usize, 0) && sh39_network_send_all(api, socket, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &cancel))), text.byte_length(cancel), 20000) && sh39_network_server_drain(api, server, socket, 20000, true);
    sh39_network_socket_close(api, socket); sh39_network_server_row("server-explicit-cancel", mode, cancelled, report, count, passed); all = cancelled && all;
    bool backpressure = started && sh39_network_server_backpressure(api, server, port); sh39_network_server_row("server-slow-reader-backpressure", mode, backpressure, report, count, passed); all = backpressure && all;
    bool stopped = started && sh39_network_server_stop(api, server, port); sh39_network_server_row("server-shutdown-drains-pending", mode, stopped, report, count, passed); return all && stopped;
}
