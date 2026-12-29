import system.memory;
import system.process;
import system.text;

struct Sh39NetworkApi { usize library; ptr byte procedures; bool ready; }
struct Sh39NetworkChild {
    usize child; usize thread; usize job; usize input; usize output_read; usize error_read;
    usize started; usize timeout; usize peak_private; usize peak_working_set; usize peak_job_private;
    usize starting_handles; usize ending_handles; usize peak_handles; i32 exit_code;
    bool launched; bool guarded; bool observed; bool output_closed; bool errors_closed; bool failed;
    DBuffer output; DBuffer errors;
}

unsafe status sh39_network_call(text library_name, text name, ptr byte arguments, usize count, ref usize returned) {
    usize library; status opened = sh28_platform_library_open(library_name, out library); if !opened.ok { return opened; } scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return resolved; }
    returned = sh28_platform_call(address, arguments, count); return status{code = 0};
}

unsafe void sh39_network_clear(ptr byte data, usize length) { usize index = 0; while index < length { *(data + index) = cast(byte, 0); index = index + 1; } }

unsafe Sh39NetworkApi sh39_network_api_create() { return Sh39NetworkApi{library = 0, procedures = null, ready = false}; }

unsafe usize sh39_network_proc(ref Sh39NetworkApi api, usize index, ptr byte arguments, usize count) {
    if api.procedures == null || index >= 16 { return 0; } return sh28_platform_call(memory.load_usize(api.procedures + index * 8), arguments, count);
}

unsafe bool sh39_network_api_open(ref Sh39NetworkApi api) {
    usize library; status loaded = sh28_platform_library_open("ws2_32.dll", out library); if !loaded.ok { return false; } api.library = library;
    api.procedures = memory.alloc(128); if api.procedures == null { return false; }
    text[16] names = {"WSASocketW", "ioctlsocket", "connect", "bind", "listen", "getsockname", "accept", "send", "recv", "closesocket", "WSAPoll", "setsockopt", "getsockopt", "WSAGetLastError", "WSAStartup", "WSACleanup"};
    usize index = 0; while index < 16 { usize address; status resolved = sh28_platform_symbol(library, names[index], out address); if !resolved.ok { return false; } memory.store_usize(api.procedures + index * 8, address); index = index + 1; }
    ptr byte data = memory.alloc(512); if data == null { return false; } scope memory.free(data); usize[2] arguments = {514, sh28_address(data)};
    if sh39_network_proc(api, 14, reinterpret(ptr byte, &arguments), 2) != 0 { return false; } api.ready = true; return true;
}

unsafe void sh39_network_api_close(ptr byte owner) {
    ref Sh39NetworkApi api = *reinterpret(ptr Sh39NetworkApi, owner); if api.ready { sh39_network_proc(api, 15, null, 0); }
    memory.free(api.procedures); if api.library != 0 { sh28_platform_library_close(api.library); }
}

unsafe usize sh39_network_socket(ref Sh39NetworkApi api) {
    usize[6] arguments = {2, 1, 6, 0, 0, 128}; usize socket = sh39_network_proc(api, 0, reinterpret(ptr byte, &arguments), 6);
    if socket == ~cast(usize, 0) { return socket; } usize mode = 1; arguments[0] = socket; arguments[1] = 2147772030; arguments[2] = sh28_address(reinterpret(ptr byte, &mode));
    if sh39_network_proc(api, 1, reinterpret(ptr byte, &arguments), 3) != 0 { arguments[0] = socket; sh39_network_proc(api, 9, reinterpret(ptr byte, &arguments), 1); return ~cast(usize, 0); } return socket;
}

unsafe void sh39_network_socket_close(ref Sh39NetworkApi api, usize socket) {
    if socket == ~cast(usize, 0) { return; } usize[1] arguments = {socket}; sh39_network_proc(api, 9, reinterpret(ptr byte, &arguments), 1);
}

unsafe void sh39_network_address(ptr byte address, usize port) {
    sh39_network_clear(address, 16); *(address) = cast(byte, 2); *(address + 2) = cast(byte, cast(u8, port / 256)); *(address + 3) = cast(byte, cast(u8, port % 256)); *(address + 4) = cast(byte, 127); *(address + 7) = cast(byte, 1);
}

unsafe usize sh39_network_listener(ref Sh39NetworkApi api, ref usize port) {
    usize socket = sh39_network_socket(api); if socket == ~cast(usize, 0) { return socket; }
    ptr byte address = memory.alloc(24); if address == null { sh39_network_socket_close(api, socket); return ~cast(usize, 0); } scope memory.free(address); sh39_network_address(address, 0);
    usize[3] arguments = {socket, sh28_address(address), 16};
    if sh39_network_proc(api, 3, reinterpret(ptr byte, &arguments), 3) != 0 { sh39_network_socket_close(api, socket); return ~cast(usize, 0); }
    arguments[1] = 128; if sh39_network_proc(api, 4, reinterpret(ptr byte, &arguments), 2) != 0 { sh39_network_socket_close(api, socket); return ~cast(usize, 0); }
    memory.store_usize(address + 16, 16); arguments[1] = sh28_address(address); arguments[2] = sh28_address(address + 16);
    if sh39_network_proc(api, 5, reinterpret(ptr byte, &arguments), 3) != 0 { sh39_network_socket_close(api, socket); return ~cast(usize, 0); }
    port = sh39_host_number(address, 2, 1) * 256 + sh39_host_number(address, 3, 1); return socket;
}

unsafe usize sh39_network_accept(ref Sh39NetworkApi api, usize listener) { usize[3] arguments = {listener, 0, 0}; return sh39_network_proc(api, 6, reinterpret(ptr byte, &arguments), 3); }

unsafe usize sh39_network_poll_one(ref Sh39NetworkApi api, usize socket, usize events, usize timeout) {
    ptr byte descriptor = memory.alloc(16); if descriptor == null { return 0; } scope memory.free(descriptor); sh39_network_clear(descriptor, 16);
    memory.store_usize(descriptor, socket); *(descriptor + 8) = cast(byte, cast(u8, events & 255)); *(descriptor + 9) = cast(byte, cast(u8, events >> 8));
    usize[3] arguments = {sh28_address(descriptor), 1, timeout}; usize returned = sh39_network_proc(api, 10, reinterpret(ptr byte, &arguments), 3);
    if returned == 0 || (returned & 4294967295) == 4294967295 { return 0; } return sh39_host_number(descriptor, 10, 2);
}

unsafe usize sh39_network_connect(ref Sh39NetworkApi api, usize port) {
    usize socket = sh39_network_socket(api); if socket == ~cast(usize, 0) { return socket; }
    ptr byte address = memory.alloc(16); if address == null { sh39_network_socket_close(api, socket); return ~cast(usize, 0); } scope memory.free(address); sh39_network_address(address, port);
    usize[3] arguments = {socket, sh28_address(address), 16}; usize returned = sh39_network_proc(api, 2, reinterpret(ptr byte, &arguments), 3);
    if returned != 0 { usize error = sh39_network_proc(api, 13, null, 0); if error != 10035 && error != 10036 && error != 10037 { sh39_network_socket_close(api, socket); return ~cast(usize, 0); } }
    return socket;
}

unsafe bool sh39_network_connected(ref Sh39NetworkApi api, usize socket) {
    usize error = 0; usize length = 4; usize[5] arguments = {socket, 65535, 4103, sh28_address(reinterpret(ptr byte, &error)), sh28_address(reinterpret(ptr byte, &length))};
    return sh39_network_proc(api, 12, reinterpret(ptr byte, &arguments), 5) == 0 && error == 0;
}

unsafe usize sh39_network_send(ref Sh39NetworkApi api, usize socket, ptr byte data, usize length) {
    usize[4] arguments = {socket, sh28_address(data), length, 0}; return sh39_network_proc(api, 7, reinterpret(ptr byte, &arguments), 4) & 4294967295;
}

unsafe usize sh39_network_receive(ref Sh39NetworkApi api, usize socket, ptr byte data, usize capacity) {
    usize[4] arguments = {socket, sh28_address(data), capacity, 0}; return sh39_network_proc(api, 8, reinterpret(ptr byte, &arguments), 4) & 4294967295;
}

unsafe Sh39NetworkChild sh39_network_child_create() {
    return Sh39NetworkChild{child = 0, thread = 0, job = 0, input = 0, output_read = 0, error_read = 0, started = 0, timeout = 0, peak_private = 0, peak_working_set = 0, peak_job_private = 0,
        starting_handles = 0, ending_handles = 0, peak_handles = 0, exit_code = 0, launched = false, guarded = false, observed = false, output_closed = false, errors_closed = false, failed = false, output = d_buffer_create(1048576), errors = d_buffer_create(1048576)};
}

unsafe void sh39_network_child_close(ptr byte owner) {
    ref Sh39NetworkChild value = *reinterpret(ptr Sh39NetworkChild, owner);
    if value.job != 0 { sh39_capture_kill(value.job, 1); } if value.child != 0 { sh39_capture_wait(value.child, 5000); }
    sh39_capture_close_handle(value.thread); sh39_capture_close_handle(value.child); sh39_capture_close_handle(value.job); sh39_capture_close_handle(value.input);
    sh39_capture_close_handle(value.output_read); sh39_capture_close_handle(value.error_read); d_buffer_destroy(value.output); d_buffer_destroy(value.errors);
}

unsafe bool sh39_network_child_start(text command, text directory, usize timeout, ref Sh39NetworkChild value) {
    if value.launched || !sh39_capture_text_valid(command) || !sh39_capture_text_valid(directory) || timeout == 0 { return false; }
    ptr byte native_state = memory.alloc(512); ptr byte wide_command = sh28_platform_utf16(command); ptr byte wide_directory = sh28_platform_utf16(directory); ptr byte nul = sh28_platform_utf16("NUL");
    if native_state == null || wide_command == null || wide_directory == null || nul == null { memory.free(native_state); memory.free(wide_command); memory.free(wide_directory); memory.free(nul); return false; }
    scope memory.free(native_state); scope memory.free(wide_command); scope memory.free(wide_directory); scope memory.free(nul); sh39_network_clear(native_state, 512);
    sh28_u32(native_state, 0, 24); sh28_u32(native_state, 16, 1); value.input = sh39_capture_open(nul, 2147483648, 3, native_state, 3, 128, 0);
    if value.input == ~cast(usize, 0) { value.input = 0; return false; }
    usize output_write = 0; usize error_write = 0;
    if sh39_capture_pipe(&value.output_read, &output_write, native_state, 16384) == 0 { return false; }
    scope sh39_capture_close_handle(output_write);
    if sh39_capture_pipe(&value.error_read, &error_write, native_state, 16384) == 0 { return false; }
    scope sh39_capture_close_handle(error_write);
    if sh39_capture_inherit(value.output_read, 1, 0) == 0 || sh39_capture_inherit(value.error_read, 1, 0) == 0 { return false; }
    value.job = sh39_capture_create_job(null, null); if value.job == 0 { return false; }
    ptr byte limits = native_state + 32; sh28_u32(limits, 16, 8960); memory.store_usize(limits + 112, 268435456); memory.store_usize(limits + 120, 268435456);
    if sh39_capture_limits(value.job, 9, limits, 144) == 0 { return false; }
    ptr byte startup = native_state + 184; ptr byte information = native_state + 296; sh28_u32(startup, 0, 104); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, value.input); memory.store_usize(startup + 88, output_write); memory.store_usize(startup + 96, error_write);
    value.started = process.monotonic_milliseconds(); value.timeout = timeout;
    if sh39_capture_create_process(null, wide_command, null, null, 1, 134217732, null, wide_directory, startup, information) == 0 { return false; }
    value.child = memory.load_usize(information); value.thread = memory.load_usize(information + 8); value.launched = true;
    if sh39_capture_assign(value.job, value.child) == 0 { sh39_capture_kill_root(value.child, 1); return false; } value.guarded = true;
    if sh39_capture_resume(value.thread) != 1 { return false; } return true;
}

unsafe bool sh39_network_child_step(ref Sh39NetworkChild value) {
    if !value.launched || !value.guarded || value.failed { return false; }
    ptr byte scratch = memory.alloc(65536); if scratch == null { value.failed = true; return false; } scope memory.free(scratch); bool progressed = false;
    bool good = sh39_capture_drain(value.output_read, scratch, value.output, value.output_closed, progressed);
    good = sh39_capture_drain(value.error_read, scratch, value.errors, value.errors_closed, progressed) && good;
    if !value.observed {
        usize returned = 0; sh39_network_clear(scratch, 160); sh28_u32(scratch, 0, 80); usize[5] arguments = {value.child, sh28_address(scratch), 80, 0, 0};
        status memory_read = sh39_host_call("K32GetProcessMemoryInfo", reinterpret(ptr byte, &arguments), 3, returned);
        if !memory_read.ok || returned == 0 { good = false; } else { usize private_bytes = memory.load_usize(scratch + 72); usize working_set = memory.load_usize(scratch + 8); if private_bytes > value.peak_private { value.peak_private = private_bytes; } if working_set > value.peak_working_set { value.peak_working_set = working_set; } }
        sh39_network_clear(scratch, 160); arguments[1] = sh28_address(scratch);
        status handles_read = sh39_host_call("GetProcessHandleCount", reinterpret(ptr byte, &arguments), 2, returned);
        if !handles_read.ok || returned == 0 { good = false; } else { usize handles = sh39_host_number(scratch, 0, 4); if value.starting_handles == 0 { value.starting_handles = handles; } value.ending_handles = handles; if handles > value.peak_handles { value.peak_handles = handles; } }
        arguments[0] = value.job; arguments[1] = 9; arguments[2] = sh28_address(scratch); arguments[3] = 144; arguments[4] = 0;
        status job_read = sh39_host_call("QueryInformationJobObject", reinterpret(ptr byte, &arguments), 5, returned);
        if !job_read.ok || returned == 0 { good = false; } else { usize peak = memory.load_usize(scratch + 136); if peak > value.peak_job_private { value.peak_job_private = peak; } }
        if sh39_capture_wait(value.child, 0) == 0 { u32 exit_code = 0; if sh39_capture_exit(value.child, &exit_code) == 0 { good = false; } else { value.observed = true; value.exit_code = reinterpret(i32, exit_code); } }
    }
    if value.peak_private > 268435456 || value.peak_working_set > 268435456 || value.peak_job_private > 268435456 || process.monotonic_milliseconds() - value.started >= value.timeout || !value.output.ok || !value.errors.ok { good = false; }
    if !good { value.failed = true; } return good;
}

unsafe bool sh39_network_child_finished(ref Sh39NetworkChild value) { return value.observed && value.output_closed && value.errors_closed; }

unsafe void sh39_network_child_json(ref DBuffer report, ref Sh39NetworkChild value) {
    d_put(report, "{\"launched\":"); native_put_bool(report, value.launched); d_put(report, ",\"guarded_before_execution\":"); native_put_bool(report, value.guarded);
    d_put(report, ",\"supervision_complete\":"); native_put_bool(report, !value.failed && sh39_network_child_finished(value)); d_put(report, ",\"exit_code\":"); if !value.observed { d_put(report, "null"); } else { if value.exit_code < 0 { d_put_byte(report, 45); d_put_usize(report, cast(usize, -cast(i64, value.exit_code))); } else { d_put_usize(report, cast(usize, value.exit_code)); } }
    d_put(report, ",\"peak_private_bytes\":"); d_put_usize(report, value.peak_private); d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, value.peak_working_set); d_put(report, ",\"peak_job_private_bytes\":"); d_put_usize(report, value.peak_job_private);
    d_put(report, ",\"starting_handles\":"); d_put_usize(report, value.starting_handles); d_put(report, ",\"ending_handles\":"); d_put_usize(report, value.ending_handles); d_put(report, ",\"peak_handles\":"); d_put_usize(report, value.peak_handles);
    d_put(report, ",\"stdout_hex\":"); sh39_capture_hex(report, value.output); d_put(report, ",\"stderr_hex\":"); sh39_capture_hex(report, value.errors);
    d_put(report, ",\"stdout_utf8\":"); if value.output.length <= 65536 && sh28_utf8_valid(d_buffer_text(value.output)) { sh39_library_json(report, d_buffer_text(value.output)); } else { d_put(report, "null"); }
    d_put(report, ",\"stderr_utf8\":"); if value.errors.length <= 65536 && sh28_utf8_valid(d_buffer_text(value.errors)) { sh39_library_json(report, d_buffer_text(value.errors)); } else { d_put(report, "null"); } d_put_byte(report, 125);
}
