import system.file;
import system.http;
import system.io;
import system.memory;
import system.process;
import system.text;

external(c, "SetFilePointerEx") unsafe i32 seek_file(usize handle, i64 distance, ptr i64 position, u32 origin);

export void fail(text message) {
    io.error(message);
    process.exit(70);
}

export void print(text value) { io.print(value); }
export void println(text value) { io.println(value); }

export text input(text prompt) {
    io.print(prompt);
    text value;
    status received = io.read_line(out value);
    if received.ok { return value; }
    if received.code == 1 { fail("input: end of input before an answer was received"); }
    else if received.code == 2 { fail("input: line exceeds the 64 KiB limit"); }
    else { fail("input: could not read valid UTF-8 input"); }
    return "";
}

export text read(text path) {
    text value;
    status received = file.read_text(path, out value);
    if received.ok { return value; }
    fail(text.concat("read: could not read UTF-8 file: ", path));
    return "";
}

export File open(text path) {
    File result;
    status acquired = file.open_read(path, out result);
    if acquired.ok { return result; }
    fail(text.concat("open: could not open file for reading: ", path));
    return File{handle = null, open = false};
}

export File open(text path, text mode) {
    if mode == "r" { return open(path); }
    if mode != "w" && mode != "a" {
        fail("open: mode must be r, w or a");
        return File{handle = null, open = false};
    }
    File result;
    status acquired = file.open_write(path, mode == "w", out result);
    if !acquired.ok {
        fail(text.concat("open: could not open file for writing: ", path));
        return File{handle = null, open = false};
    }
    if mode == "a" {
        unsafe {
            usize handle = memory.load_usize(reinterpret(ptr byte, &result.handle));
            if seek_file(handle, 0, null, 2) == 0 {
                file.close(result);
                fail(text.concat("open: could not seek to the end of file: ", path));
                return File{handle = null, open = false};
            }
        }
    }
    return result;
}

export void write(text path, text value) {
    status written = file.write_text(path, value);
    if !written.ok { fail(text.concat("write: could not replace file contents: ", path)); }
}

export void write(text path, ref const Bytes value) {
    unsafe {
        status written = file.write_bytes(path, value.data, value.length);
        if !written.ok { fail(text.concat("write: could not replace binary file contents: ", path)); }
    }
}

export void append(text path, text value) {
    File destination = open(path, "a");
    scope file.close(destination);
    status written = file.write_all(destination, value);
    if !written.ok { fail(text.concat("append: could not write file: ", path)); }
    status flushed = file.flush(destination);
    if !flushed.ok { fail(text.concat("append: could not finish file: ", path)); }
}

export text argument(usize index) { return process.argument(index); }
export usize argument_count() { return process.argument_count(); }
export text directory() { return process.current_directory(); }

export text environment(text name) {
    text value;
    status found = process.environment(name, out value);
    if found.ok { return value; }
    fail(text.concat("environment: variable is unavailable: ", name));
    return "";
}

Bytes empty_bytes() {
    ptr byte empty = null;
    return Bytes{own data = empty, length = 0};
}

void download_failure(status result, text url) {
    text reason = "download: network operation failed";
    if result.code == 2 { reason = "download: invalid URL, destination or options"; }
    else if result.code == 4 { reason = "download: deadline exceeded"; }
    else if result.code == 5 { reason = "download: response exceeds the configured byte limit"; }
    else if result.code == 6 { reason = "download: cancelled"; }
    else if result.code == 7 { reason = "download: TLS certificate validation failed"; }
    else if result.code == 8 { reason = "download: HTTP response was not 2xx"; }
    fail(text.concat(text.concat(reason, ": "), url));
}

export Bytes download(text url) {
    http.Options options = http.Options{timeout_ms = 30000, byte_limit = 8388608, cancel_event = 0, allow_http = false};
    u32 response_code;
    Bytes response;
    status received = http.get(url, options, out response_code, out response);
    if !received.ok { download_failure(received, url); return empty_bytes(); }
    if response_code < 200 || response_code >= 300 {
        memory.bytes_destroy(response);
        fail(text("download: HTTP response ", response_code, ": ", url));
        return empty_bytes();
    }
    return response;
}

export void download(text url, text destination, bool replace) {
    http.Options options = http.Options{timeout_ms = 30000, byte_limit = 67108864, cancel_event = 0, allow_http = false};
    usize received;
    status transferred = http.download(url, destination, replace, options, out received);
    if !transferred.ok { download_failure(transferred, url); }
}

export void download(text url, text destination) { download(url, destination, false); }
