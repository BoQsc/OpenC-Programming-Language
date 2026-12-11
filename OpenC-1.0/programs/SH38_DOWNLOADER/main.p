import system.http;
import system.io;
import system.process;
import system.text;

i32 transfer(http.Options options) {
    usize written; status downloaded = http.download(process.argument(0), process.argument(1), false, options, out written);
    if !downloaded.ok {
        io.error(text("Download failed (status ", downloaded.code, ")\n")); return downloaded.code;
    }
    io.print("Downloaded "); io.print(written); io.println(" bytes"); return 0;
}

i32 usage() {
    io.error("usage: downloader URL DESTINATION [--allow-http] [--cancel-event NAME]\n"); return 2;
}

i32 main() {
    usize count = process.argument_count();
    if count < 2 || count > 5 { return usage(); }
    http.Options options = http.defaults();
    text event_name = ""; bool event_selected = false;
    usize index = 2;
    while index < count {
        text option = process.argument(index);
        if option == "--allow-http" {
            if options.allow_http { return usage(); }
            options.allow_http = true;
        } else if option == "--cancel-event" {
            if event_selected || index + 1 >= count { return usage(); }
            index = index + 1; event_name = process.argument(index);
            if text.byte_length(event_name) == 0 { return usage(); }
            event_selected = true;
        } else { return usage(); }
        index = index + 1;
    }
    if event_selected {
        http.CancelSignal signal; status opened = http.open_cancel_signal(event_name, out signal);
        if !opened.ok { io.error("Could not open cancellation event\n"); return opened.code; }
        scope http.cancel_signal_destroy(signal);
        options.cancel_event = http.cancel_signal_handle(signal);
        return transfer(options);
    }
    return transfer(options);
}
