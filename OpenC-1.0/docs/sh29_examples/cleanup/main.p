import system.file;
import system.io;
import system.process;

status write_checked(text path, bool cancel) {
    file.File output;
    status opened = file.open_write(path, true, out output);
    if !opened.ok { return opened; }
    // Registered only after open succeeded. Runs on either return below.
    scope file.close(output);
    if cancel { return status{code = 7}; }
    status written = file.write_all(output, "Committed 世界🙂\n");
    if !written.ok { return written; }
    return file.flush(output);
}

i32 main() {
    if process.argument_count() != 2 {
        io.println("usage: cleanup PATH commit|cancel");
        return 2;
    }
    text path = process.argument(0);
    text mode = process.argument(1);
    if mode != "commit" && mode != "cancel" {
        io.println("mode must be commit or cancel");
        return 2;
    }
    status attempt = write_checked(path, mode == "cancel");
    if mode == "cancel" {
        if attempt.code != 7 { io.println("cancel failed"); return 3; }
        // Reopening the same file after the early return exercises closure.
        status recovered = file.write_text(path, "Recovered after cancellation\n");
        if !recovered.ok { io.println("reopen failed"); return 4; }
        io.println("cancelled; handle closed; recovery written");
        return 0;
    }
    if !attempt.ok { io.println("write failed"); return 3; }
    io.println("committed; handle closed");
    return 0;
}
