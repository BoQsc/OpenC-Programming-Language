import system.memory;
import system.text;
import system.net;

export struct Request {
    u64 connection;
    text method;
    text target;
    bool keep_alive;
}

export resource Event {
    own ptr byte backing;
    u32 kind;
    Request request;
    u32 error;
}

external(c, "oc_memory_release") void release_event(own ptr byte data);

export void event_destroy(own Event event) { release_event(event.backing); }

own ptr byte event_take_backing(own memory.Bytes bytes) { return bytes.data; }

export status listen(u16 port, bool loopback_only, usize connections, u32 timeout_ms, out net.Server server) {
    return net.listen(port, loopback_only, connections, 8192, 16384, timeout_ms, out server);
}

bool header_equal(text value, text expected) {
    if text.byte_length(value) != text.byte_length(expected) { return false; }
    usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 current; status current_read = text.byte_at(value, cursor, out current); if !current_read.ok { return false; }
        u8 desired; status desired_read = text.byte_at(expected, cursor, out desired); if !desired_read.ok { return false; }
        if current >= 65 && current <= 90 { current = current + 32; } if current != desired { return false; }
        cursor = cursor + 1;
    }
    return true;
}

status byte_part(text value, usize start, usize end, out text result) {
    return text.slice(value, start, end, out result);
}

status parse_request(ref const memory.Bytes bytes, u64 connection, out Request request) {
    if bytes.length > 8192 { return status{code = 5}; }
    usize header_end = 0;
    unsafe {
        usize scan_cursor = 0;
        while scan_cursor < bytes.length {
            u8 value = cast(u8, *(bytes.data + scan_cursor));
            if value > 126 || value == 0 || (value < 32 && value != 9 && value != 10 && value != 13) { return status{code = 9}; }
            if scan_cursor >= 3 && *(bytes.data + scan_cursor - 3) == cast(byte, 13) && *(bytes.data + scan_cursor - 2) == cast(byte, 10) && *(bytes.data + scan_cursor - 1) == cast(byte, 13) && value == 10 { header_end = scan_cursor + 1; break; }
            scan_cursor = scan_cursor + 1;
        }
    }
    if header_end == 0 { if bytes.length == 8192 { return status{code = 5}; } return status{code = 1}; }
    if header_end != bytes.length { return status{code = 9}; }
    text source; unsafe { source = text.from_utf8(bytes.data, bytes.length); }
    usize line_end; status line_found = text.find(source, "\r\n", 0, out line_end); if !line_found.ok { return status{code = 9}; }
    usize first_space; status first_found = text.find(source, " ", 0, out first_space); if !first_found.ok { return status{code = 9}; } if first_space >= line_end { return status{code = 9}; }
    usize second_space; status second_found = text.find(source, " ", first_space + 1, out second_space); if !second_found.ok { return status{code = 9}; } if second_space >= line_end { return status{code = 9}; }
    text method; status method_read = byte_part(source, 0, first_space, out method); if !method_read.ok { return status{code = 9}; }
    if method != "GET" && method != "HEAD" { return status{code = 9}; }
    text target; status target_read = byte_part(source, first_space + 1, second_space, out target); if !target_read.ok { return status{code = 9}; } if text.byte_length(target) == 0 { return status{code = 9}; }
    u8 first; status first_read = text.byte_at(target, 0, out first); if !first_read.ok { return status{code = 9}; } if first != 47 { return status{code = 9}; }
    usize target_cursor = 0;
    while target_cursor < text.byte_length(target) { u8 current; status current_read = text.byte_at(target, target_cursor, out current); if !current_read.ok { return status{code = 9}; } if current <= 32 || current == 35 || current == 127 { return status{code = 9}; } target_cursor = target_cursor + 1; }
    text version; status version_read = byte_part(source, second_space + 1, line_end, out version); if !version_read.ok { return status{code = 9}; } if version != "HTTP/1.1" { return status{code = 9}; }
    bool host = false; bool length_seen = false; bool keep_alive = true; usize cursor = line_end + 2; usize fields = 0;
    while cursor < header_end - 2 {
        if fields >= 64 { return status{code = 5}; } fields = fields + 1;
        usize end; status end_found = text.find(source, "\r\n", cursor, out end); if !end_found.ok { return status{code = 9}; } if end == cursor { return status{code = 9}; }
        usize colon; status colon_found = text.find(source, ":", cursor, out colon); if !colon_found.ok { return status{code = 9}; } if colon >= end || colon == cursor { return status{code = 9}; }
        text key; status key_read = byte_part(source, cursor, colon, out key); if !key_read.ok { return status{code = 9}; }
        usize key_cursor = 0;
        while key_cursor < text.byte_length(key) {
            u8 current; status key_byte = text.byte_at(key, key_cursor, out current); if !key_byte.ok { return status{code = 9}; }
            if !((current >= 65 && current <= 90) || (current >= 97 && current <= 122) || (current >= 48 && current <= 57) ||
                current == 33 || current == 35 || current == 36 || current == 37 || current == 38 || current == 39 || current == 42 || current == 43 || current == 45 || current == 46 || current == 94 || current == 95 || current == 96 || current == 124 || current == 126) { return status{code = 9}; }
            key_cursor = key_cursor + 1;
        }
        text raw; status raw_read = byte_part(source, colon + 1, end, out raw); if !raw_read.ok { return status{code = 9}; }
        text value = text.trim(raw);
        usize value_cursor = 0;
        while value_cursor < text.byte_length(value) { u8 current; status value_byte = text.byte_at(value, value_cursor, out current); if !value_byte.ok { return status{code = 9}; } if current < 32 || current == 127 { return status{code = 9}; } value_cursor = value_cursor + 1; }
        if header_equal(key, "host") {
            if host || text.byte_length(value) == 0 { return status{code = 9}; } host = true;
        }
        if header_equal(key, "transfer-encoding") || header_equal(key, "expect") { return status{code = 9}; }
        if header_equal(key, "content-length") { if length_seen { return status{code = 9}; } length_seen = true; u64 length; status parsed = text.parse_u64(value, out length); if !parsed.ok { return status{code = 9}; } if length != 0 { return status{code = 9}; } }
        if header_equal(key, "connection") {
            text lower = value; usize token_cursor = 0;
            while token_cursor < text.byte_length(lower) {
                usize separator; status separator_found = text.find(lower, ",", token_cursor, out separator); if !separator_found.ok { separator = text.byte_length(lower); }
                text token; status token_read = byte_part(lower, token_cursor, separator, out token); if !token_read.ok { return status{code = 9}; }
                if header_equal(text.trim(token), "close") { keep_alive = false; }
                token_cursor = separator + 1;
            }
        }
        cursor = end + 2;
    }
    if !host { return status{code = 9}; }
    request = Request{connection = connection, method = method, target = target, keep_alive = keep_alive}; return status{code = 0};
}

export status poll(ref net.Server server, u32 wait_ms, out Event event) {
        net.Event next; status polled = net.poll(server, wait_ms, out next); if !polled.ok { return polled; }
        if next.kind == 1 { return status{code = 1}; }
        if next.kind == 3 { status received = net.receive_more(server, next.connection, true); if !received.ok { status cancelled = net.cancel(server, next.connection); return received; } return status{code = 1}; }
        if next.kind == 4 || next.kind == 5 {
            ptr byte empty_data = null;
            event = Event{own backing = empty_data, kind = next.kind, request = Request{connection = next.connection, method = "", target = "", keep_alive = false}, error = next.error}; return status{code = 0};
        }
        if next.kind != 2 { return status{code = 3}; }
        memory.Bytes bytes; status read = net.read(server, next.connection, out bytes); if !read.ok { return read; }
        Request request; status parsed = parse_request(bytes, next.connection, out request);
        if parsed.ok { ptr byte owned_data = event_take_backing(bytes); event = Event{own backing = owned_data, kind = 2, request = request, error = 0}; return status{code = 0}; }
        memory.bytes_destroy(bytes);
        if parsed.code == 1 { status received = net.receive_more(server, next.connection, false); if !received.ok { status cancelled = net.cancel(server, next.connection); return received; } return status{code = 1}; }
        status rejected = net.cancel(server, next.connection); if !rejected.ok { return rejected; }
        ptr byte rejected_data = null;
        event = Event{own backing = rejected_data, kind = 6, request = Request{connection = next.connection, method = "", target = "", keep_alive = false}, error = cast(u32, parsed.code)}; return status{code = 0};
}

unsafe void response_text(ref memory.Bytes buffer, ref usize used, text value) {
    text.copy_utf8_unchecked(buffer.data + used, value); used = used + text.byte_length(value);
}

unsafe void response_number(ref memory.Bytes buffer, ref usize used, usize value) {
    usize divisor = 1; while value / divisor >= 10 { divisor = divisor * 10; }
    usize remaining = value;
    while true { *(buffer.data + used) = cast(byte, 48 + remaining / divisor); used = used + 1;
        remaining = remaining % divisor; if divisor == 1 { break; } divisor = divisor / 10; }
}

export status respond(ref net.Server server, Request request, u32 code, text content_type, ref const memory.Bytes body, bool close_after) {
    if code < 200 || code > 599 || body.length > 64000 || text.byte_length(content_type) == 0 || text.byte_length(content_type) > 128 { return status{code = 2}; }
    usize cursor = 0;
    while cursor < text.byte_length(content_type) { u8 value; status read = text.byte_at(content_type, cursor, out value); if !read.ok { return status{code = 2}; } if value < 32 || value > 126 { return status{code = 2}; } cursor = cursor + 1; }
    bool closing = close_after || !request.keep_alive; text connection = "keep-alive"; if closing { connection = "close"; }
    usize payload_size = body.length; if request.method == "HEAD" || code == 204 || code == 304 { payload_size = 0; }
    if 384 + payload_size > server.write_limit { return status{code = 5}; }
    memory.Bytes response; status allocated = memory.allocate(384 + payload_size, out response); if !allocated.ok { return allocated; } scope memory.bytes_destroy(response);
    unsafe { usize used = 0; response_text(response, used, "HTTP/1.1 "); response_number(response, used, cast(usize, code));
        response_text(response, used, " Response\r\nContent-Type: "); response_text(response, used, content_type);
        response_text(response, used, "\r\nContent-Length: "); usize content_length = body.length; if code == 204 || code == 304 { content_length = 0; }
        response_number(response, used, content_length); response_text(response, used, "\r\nConnection: "); response_text(response, used, connection); response_text(response, used, "\r\n\r\n");
        usize index = 0; while index < payload_size { *(response.data + used + index) = *(body.data + index); index = index + 1; }
        response.length = used + payload_size; }
    return net.send(server, request.connection, response, closing);
}
