import system.http;
import system.net;
import system.memory;
import system.process;
import system.text;
import system.io;

i32 main() {
    u64 port = 0; u64 capacity = 2048; u64 timeout = 10000;
    if process.argument_count() > 3 { io.error("usage: http-service [PORT [CONNECTIONS [TIMEOUT_MS]]]\n"); return 2; }
    if process.argument_count() > 0 { u64 selected_port; status parsed = text.parse_u64(process.argument(0), out selected_port); if !parsed.ok { return 2; } if selected_port > 65535 { return 2; } port = selected_port; }
    if process.argument_count() > 1 { u64 selected_capacity; status parsed = text.parse_u64(process.argument(1), out selected_capacity); if !parsed.ok { return 2; } if selected_capacity == 0 || selected_capacity > 2048 { return 2; } capacity = selected_capacity; }
    if process.argument_count() > 2 { u64 selected_timeout; status parsed = text.parse_u64(process.argument(2), out selected_timeout); if !parsed.ok { return 2; } if selected_timeout < 100 || selected_timeout > 300000 { return 2; } timeout = selected_timeout; }
    net.Server server; status listening = http.listen(cast(u16, port), true, cast(usize, capacity), cast(u32, timeout), out server);
    if !listening.ok { io.error("Could not listen\n"); return 3; } scope net.close(server);
    u16 actual_port; status located = net.local_port(server, out actual_port); if !located.ok { return 3; }
    io.print("PORT="); io.print(actual_port); io.println("");
    memory.Bytes body; status encoded = text.encode_utf8("OpenC SH-38\n", out body); if !encoded.ok { return 3; } scope memory.bytes_destroy(body);
    memory.Bytes large; status allocated = memory.allocate(16000, out large); if !allocated.ok { return 3; } scope memory.bytes_destroy(large);
    usize cursor = 0; while cursor < large.length { status stored = memory.set_byte(large, cursor, 65); if !stored.ok { return 3; } cursor = cursor + 1; }
    u64 stop_connection = 0;
    while true {
        http.Event event; status polled = http.poll(server, 100, out event);
        if !polled.ok { if polled.code == 1 { continue; } io.error("Server poll failed\n"); return 3; }
        scope http.event_destroy(event);
        if event.kind == 4 && event.request.connection == stop_connection { break; }
        if event.kind != 2 { continue; }
        if event.request.target == "/cancel" { status cancelled = net.cancel(server, event.request.connection); if !cancelled.ok { return 3; } continue; }
        bool stopping = event.request.target == "/stop"; u32 code = 200;
        if event.request.target != "/health" && event.request.target != "/large" && !stopping { code = 404; }
        status replied = status{code = 0};
        if event.request.target == "/large" { replied = http.respond(server, event.request, code, "application/octet-stream", large, false); }
        else { replied = http.respond(server, event.request, code, "text/plain; charset=utf-8", body, stopping); }
        if !replied.ok { status cancelled = net.cancel(server, event.request.connection); if !cancelled.ok { return 3; } }
        if stopping { stop_connection = event.request.connection; }
    }
    return 0;
}
