import system.io;
import system.memory;
import system.process;
import system.task;
import system.text;
external(c, "GetProcessHandleCount") unsafe i32 handle_count(usize process_handle, ptr u32 count);
external(c, "GetTickCount64") unsafe u64 ticks();
external(c, "CreateProcessW") unsafe i32 control_start(ptr const byte program, ptr byte command, ptr byte process_security, ptr byte thread_security, i32 inherit, u32 flags, ptr byte variables, ptr const byte directory, ptr byte startup, ptr byte information);
external(c, "TerminateProcess") unsafe i32 control_terminate(usize handle, u32 code);
external(c, "CloseHandle") unsafe i32 control_close(usize handle);
external(c, "WaitForSingleObject") unsafe u32 control_wait(usize handle, u32 milliseconds);
status warm_process_api() {
    text missing = text.concat(process.current_directory(), "/OpenC-control-absent.exe");
    Bytes application; status encoded = text.encode_utf16(missing, true, out application); if !encoded.ok { return encoded; } scope memory.bytes_destroy(application);
    Bytes command; status commanded = text.encode_utf16(missing, true, out command); if !commanded.ok { return commanded; } scope memory.bytes_destroy(command);
    Bytes startup; status allocated = memory.allocate(104, out startup); if !allocated.ok { return allocated; } scope memory.bytes_destroy(startup); memory.clear(startup);
    Bytes information; status info = memory.allocate(24, out information); if !info.ok { return info; } scope memory.bytes_destroy(information); memory.clear(information);
    unsafe {
        memory.store_usize(startup.data, 104);
        if control_start(application.data, command.data, null, null, 0, 134218756, null, null, startup.data, information.data) != 0 {
            usize child = memory.load_usize(information.data); control_terminate(child, 1);
            control_close(memory.load_usize(information.data + 8)); control_close(child); return status{code = 2};
        }
    }
    Bytes helper; status helper_encoded = text.encode_utf16(process.argument(0), true, out helper); if !helper_encoded.ok { return helper_encoded; } scope memory.bytes_destroy(helper);
    text invocation = text.concat(text.concat("\"", process.argument(0)), "\" exit");
    Bytes helper_command; status helper_commanded = text.encode_utf16(invocation, true, out helper_command); if !helper_commanded.ok { return helper_commanded; } scope memory.bytes_destroy(helper_command);
    unsafe {
        if control_start(helper.data, helper_command.data, null, null, 0, 134218752, null, null, startup.data, information.data) == 0 { return status{code = 3}; }
        usize child = memory.load_usize(information.data); u32 waited = control_wait(child, 5000);
        if waited != 0 { control_terminate(child, 1); }
        control_close(memory.load_usize(information.data + 8)); control_close(child);
        if waited != 0 { return status{code = 3}; }
    }
    return status{code = 0};
}
status launch(text operation, u32 timeout_ms, usize output_limit, usize memory_limit, out Task child) {
    text[1] arguments = {operation}; text[1] variables = {""};
    return task.start(process.argument(0), arguments, "", variables[0..0], timeout_ms, output_limit, memory_limit, out child);
}
status drain(ref Task child, out text output, out text errors, out i32 code) {
    Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(buffer); text captured = ""; text diagnostic = "";
    while true {
        usize received; status read = task.read_chunk(child, false, buffer, out received); if !read.ok { return read; }
        if received != 0 { buffer.length = received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return decoded; } captured = text.concat(captured, part); }
        usize error_received; status error_read = task.read_chunk(child, true, buffer, out error_received); if !error_read.ok { return error_read; }
        if error_received != 0 { buffer.length = error_received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return decoded; } diagnostic = text.concat(diagnostic, part); }
        State state; status polled = task.poll(child, 5, out state); if !polled.ok { return polled; }
        if state.finished { output = captured; errors = diagnostic; code = state.exit_code; return status{code = 0}; }
    }
    return status{code = 3};
}
i32 cleanup_once(bool pending) {
    Task child; status started = launch("hang", 15000, 1048576, 33554432, out child); if !started.ok { return 1; }
    scope task.close(child);
    if pending {
        Bytes buffer; status allocated = memory.allocate(16384, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer); memory.clear(buffer);
        usize index = 0; while index < 8 { status sent = task.write_chunk(child, buffer, buffer.length); if sent.code == 1 { break; } if !sent.ok { return 3; } index = index + 1; }
    }
    return 0;
}

i32 main() {
Task child; status started = launch("prompt", 10000, 1048576, 33554432, out child); if !started.ok { return 1; } scope task.close(child);
Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 2; } scope memory.bytes_destroy(buffer);
text output = ""; text errors = "";
while output != "READY>" || errors != "ERR>" {
usize received; status read = task.read_chunk(child, false, buffer, out received); if !read.ok { return 3; }
if received != 0 { buffer.length = received; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return 4; } output = text.concat(output, part); }
usize diagnostic; status error_read = task.read_chunk(child, true, buffer, out diagnostic); if !error_read.ok { return 5; }
if diagnostic != 0 { buffer.length = diagnostic; text part; status decoded = text.decode_utf8(buffer, out part); buffer.length = 4096; if !decoded.ok { return 6; } errors = text.concat(errors, part); }
State state; status polled = task.poll(child, 5, out state); if !polled.ok || !state.running { return 7; }
}
Bytes answer; status encoded = text.encode_utf8("Alice\n", out answer); if !encoded.ok { return 8; } scope memory.bytes_destroy(answer);
status written = task.write_chunk(child, answer, answer.length); if !written.ok { return 9; }
memory.clear(answer); status ended = task.end_input(child); if !ended.ok { return 10; }
text rest; text diagnostics; i32 code; status drained = drain(child, out rest, out diagnostics, out code);
if !drained.ok || rest != "reply:Alice\n" || diagnostics != "done\n" || code != 7 { return 11; }
io.println("prompt-before-input-ok");
return 0;
}

