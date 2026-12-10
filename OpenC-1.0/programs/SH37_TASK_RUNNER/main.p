import system.io;
import system.memory;
import system.process;
import system.text;

status forward_stream(ref const Bytes buffer, bool diagnostic) {
    status written = io.write_chunk(buffer, buffer.length, diagnostic);
    if written.ok { return written; }
    if written.code != 4 { return written; }
    text value; status decoded = text.decode_utf8(buffer, out value);
    if !decoded.ok { return decoded; }
    if diagnostic { io.error(value); } else { io.print(value); }
    return status{code = 0};
}

i32 main() {
    usize count = process.argument_count();
    if count < 3 || count > 7 { io.error("usage: task-runner TIMEOUT_MS WORKDIR PROGRAM [up to four arguments]\n"); return 2; }
    u64 timeout; status parsed = text.parse_u64(process.argument(0), out timeout);
    if !parsed.ok { io.error("Invalid timeout\n"); return 2; }
    if timeout == 0 || timeout > 300000 { io.error("Timeout must be 1 through 300000 milliseconds\n"); return 2; }
    text[4] arguments = {"", "", "", ""};
    usize index = 0;
    while index < count - 3 { arguments[index] = process.argument(index + 3); index = index + 1; }
    text[1] variables = {""};
    i32 exit_code; Bytes output; Bytes errors;
    status executed = process.execute(process.argument(2), arguments[0..count - 3], process.argument(1), variables[0..0],
        cast(u32, timeout), 1048576, out exit_code, out output, out errors);
    if !executed.ok {
        if executed.code == 4 { io.error("Child timed out\n"); return 4; }
        if executed.code == 5 { io.error("Child output limit exceeded\n"); return 5; }
        io.error("Could not execute child\n"); return 3;
    }
    scope memory.bytes_destroy(output); scope memory.bytes_destroy(errors);
    status stdout_written = forward_stream(output, false);
    status stderr_written = forward_stream(errors, true);
    if !stdout_written.ok || !stderr_written.ok { io.error("Could not forward child output\n"); return 3; }
    return exit_code;
}
