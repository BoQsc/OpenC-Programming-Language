import system.http;
import system.io;
import system.memory;
import system.process;
import system.text;

i32 rejected(text name) {
    http.CancelSignal value; status opened = http.open_cancel_signal(name, out value);
    if opened.ok { http.cancel_signal_destroy(value); return 1; }
    if opened.code != 2 { return 2; } return 0;
}

i32 main() {
    if rejected("") != 0 || rejected("bad\0name") != 0 { return 1; }
    text oversized = ""; usize index = 0;
    while index < 256 { oversized = text.concat(oversized, "x"); index = index + 1; }
    if rejected(oversized) != 0 { return 2; }
    index = 0;
    while index < 32 {
        http.CancelSignal signal; status opened = http.open_cancel_signal(process.argument(0), out signal);
        if !opened.ok { return 3; } scope http.cancel_signal_destroy(signal);
        http.Options options = http.defaults(); options.allow_http = true; options.cancel_event = http.cancel_signal_handle(signal);
        u32 code; Bytes response; status received = http.get(process.argument(1), options, out code, out response);
        if received.ok { memory.bytes_destroy(response); return 4; }
        if received.code != 6 { return 5; }
        index = index + 1;
    }
    io.println("cancel-signal-ok"); return 0;
}
