import system.http;
import system.memory;
import system.text;
import system.process;
import system.io;
external(c, "CreateEventW") unsafe usize create_event(ptr byte security, i32 manual, i32 initial, ptr const byte name);
external(c, "CloseHandle") unsafe i32 close_event(usize handle);
void release_event(usize handle) { unsafe { if handle != 0 { close_event(handle); } } }
i32 main() {
    if process.argument_count() != 7 { return 2; }
    http.Options options = http.defaults();
    u64 limit; status limit_read = text.parse_u64(process.argument(3), out limit); if !limit_read.ok { return 2; }
    u64 timeout; status timeout_read = text.parse_u64(process.argument(4), out timeout); if !timeout_read.ok { return 2; }
    options.byte_limit = cast(usize, limit); options.timeout_ms = cast(u32, timeout); options.allow_http = process.argument(5) == "http";
    usize event = 0;
    if text.byte_length(process.argument(6)) != 0 {
        memory.Bytes name; status encoded = text.encode_utf16(process.argument(6), true, out name); if !encoded.ok { return 2; } scope memory.bytes_destroy(name);
        unsafe { event = create_event(null, 1, 0, name.data); } if event == 0 { return 3; }
    }
    scope release_event(event); options.cancel_event = event;
    if process.argument(0) == "download" || process.argument(0) == "replace" {
        usize count; status downloaded = http.download(process.argument(1), process.argument(2), process.argument(0) == "replace", options, out count);
        io.print("status="); io.print(downloaded.code);
        if downloaded.ok { io.print(" bytes="); io.print(count); } io.println(""); return 0;
    }
    u32 code; memory.Bytes body; status received = http.get(process.argument(1), options, out code, out body);
    io.print("status="); io.print(received.code);
    if !received.ok { io.println(""); return 0; } scope memory.bytes_destroy(body);
    io.print(" code="); io.print(code); io.print(" bytes="); io.print(body.length); io.println("");
    status written = io.write_chunk(body, body.length, false); if !written.ok { return 3; } return 0;
}

