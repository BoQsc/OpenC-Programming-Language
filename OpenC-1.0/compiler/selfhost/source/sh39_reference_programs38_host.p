import system.memory;
import system.process;
import system.text;

struct Sh39Programs38Attributes { usize kernel; usize delete_list; ptr byte list; ptr byte handles; bool initialized; bool ok; }
struct Sh39Programs38Host { Sh39NetworkChild child; usize input_write; bool prompt_before_input; bool input_released; }

unsafe void sh39_programs38_attributes_close(ptr byte owner) {
    ref Sh39Programs38Attributes value = *reinterpret(ptr Sh39Programs38Attributes, owner);
    if value.initialized { usize[1] arguments = {sh28_platform_word(value.list)}; sh28_platform_call(value.delete_list, reinterpret(ptr byte, &arguments), 1); }
    memory.free(value.list); memory.free(value.handles); if value.kernel != 0 { sh28_platform_library_close(value.kernel); }
}

unsafe Sh39Programs38Attributes sh39_programs38_attributes(usize input, usize output, usize errors) {
    Sh39Programs38Attributes value = Sh39Programs38Attributes{kernel = 0, delete_list = 0, list = null, handles = null, initialized = false, ok = false};
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return value; } value.kernel = kernel;
    usize initialize; status initialized = sh28_platform_symbol(kernel, "InitializeProcThreadAttributeList", out initialize);
    usize update; status updated = sh28_platform_symbol(kernel, "UpdateProcThreadAttribute", out update);
    usize delete_attributes; status destroyed = sh28_platform_symbol(kernel, "DeleteProcThreadAttributeList", out delete_attributes);
    if !initialized.ok || !updated.ok || !destroyed.ok { return value; } value.delete_list = delete_attributes;
    usize required = 0; usize[4] arguments = {0, 1, 0, sh28_platform_word(reinterpret(ptr byte, &required))};
    if sh28_platform_call(initialize, reinterpret(ptr byte, &arguments), 4) != 0 || sh39_capture_error() != 122 || required == 0 || required > 65536 { return value; }
    value.list = memory.alloc(required); value.handles = memory.alloc(24); arguments[0] = sh28_platform_word(value.list);
    if sh28_platform_call(initialize, reinterpret(ptr byte, &arguments), 4) == 0 { return value; } value.initialized = true;
    memory.store_usize(value.handles, input); memory.store_usize(value.handles + 8, output); memory.store_usize(value.handles + 16, errors);
    usize[7] attributes = {sh28_platform_word(value.list), 0, 131074, sh28_platform_word(value.handles), 24, 0, 0};
    value.ok = sh28_platform_call(update, reinterpret(ptr byte, &attributes), 7) != 0; return value;
}

unsafe Sh39Programs38Host sh39_programs38_host_create() {
    Sh39NetworkChild child = sh39_network_child_create(); d_buffer_destroy(child.output); d_buffer_destroy(child.errors);
    child.output = d_buffer_create(4194304); child.errors = d_buffer_create(4194304);
    return Sh39Programs38Host{child = child, input_write = 0, prompt_before_input = false, input_released = false};
}

unsafe void sh39_programs38_host_close(ptr byte owner) {
    ref Sh39Programs38Host host = *reinterpret(ptr Sh39Programs38Host, owner);
    sh39_capture_close_handle(host.input_write); host.input_write = 0;
    sh39_network_child_close(reinterpret(ptr byte, &host.child));
}

unsafe bool sh39_programs38_host_start(text command, text directory, usize timeout, bool interactive, ref Sh39Programs38Host host) {
    ref Sh39NetworkChild child = host.child;
    if child.launched || !sh39_capture_text_valid(command) || !sh39_capture_text_valid(directory) || timeout == 0 || timeout > 120000 { return false; }
    ptr byte state = memory.alloc(512); ptr byte wide_command = sh28_platform_utf16(command); ptr byte wide_directory = sh28_platform_utf16(directory);
    scope memory.free(state); scope memory.free(wide_command); scope memory.free(wide_directory);
    if state == null || wide_command == null || wide_directory == null { return false; } sh39_network_clear(state, 512);
    sh28_u32(state, 0, 24); sh28_u32(state, 16, 1);
    if interactive {
        if sh39_capture_pipe(&child.input, &host.input_write, state, 16384) == 0 || sh39_capture_inherit(host.input_write, 1, 0) == 0 { return false; }
    } else {
        ptr byte nul = sh28_platform_utf16("NUL"); if nul == null { return false; } scope memory.free(nul);
        child.input = sh39_capture_open(nul, 2147483648, 3, state, 3, 128, 0);
        if child.input == ~cast(usize, 0) { child.input = 0; return false; }
    }
    usize output_write = 0; usize error_write = 0;
    if sh39_capture_pipe(&child.output_read, &output_write, state, 16384) == 0 { return false; } scope sh39_capture_close_handle(output_write);
    if sh39_capture_pipe(&child.error_read, &error_write, state, 16384) == 0 { return false; } scope sh39_capture_close_handle(error_write);
    if sh39_capture_inherit(child.output_read, 1, 0) == 0 || sh39_capture_inherit(child.error_read, 1, 0) == 0 { return false; }
    child.job = sh39_capture_create_job(null, null); if child.job == 0 { return false; }
    ptr byte limits = state + 32; sh28_u32(limits, 16, 8960); memory.store_usize(limits + 112, 268435456); memory.store_usize(limits + 120, 268435456);
    if sh39_capture_limits(child.job, 9, limits, 144) == 0 { return false; }
    Sh39Programs38Attributes attributes = sh39_programs38_attributes(child.input, output_write, error_write);
    ptr byte attributes_owner = reinterpret(ptr byte, &attributes); scope sh39_programs38_attributes_close(attributes_owner); if !attributes.ok { return false; }
    ptr byte startup = state + 184; ptr byte information = state + 312; sh28_u32(startup, 0, 112); sh28_u32(startup, 60, 256);
    memory.store_usize(startup + 80, child.input); memory.store_usize(startup + 88, output_write); memory.store_usize(startup + 96, error_write); memory.store_usize(startup + 104, sh28_platform_word(attributes.list));
    child.started = process.monotonic_milliseconds(); child.timeout = timeout;
    if sh39_capture_create_process(null, wide_command, null, null, 1, 134742020, null, wide_directory, startup, information) == 0 { return false; }
    child.child = memory.load_usize(information); child.thread = memory.load_usize(information + 8); child.launched = true;
    if sh39_capture_assign(child.job, child.child) == 0 { sh39_capture_kill_root(child.child, 1); return false; } child.guarded = true;
    if sh39_capture_resume(child.thread) != 1 { return false; }
    return true;
}

unsafe bool sh39_programs38_host_step(ref Sh39Programs38Host host) {
    bool ok = sh39_network_child_step(host.child) && host.child.peak_working_set <= 67108864 && host.child.output.length + host.child.errors.length <= 4194304;
    if !ok { host.child.failed = true; sh39_capture_kill(host.child.job, 1); } return ok;
}

unsafe bool sh39_programs38_input(ref Sh39Programs38Host host, text prompt, text input) {
    if host.input_released || host.input_write == 0 || host.child.observed || !native_contains(d_buffer_text(host.child.output), prompt) { return false; }
    host.prompt_before_input = true; usize offset = 0; bool ok = true;
    while ok && offset < text.byte_length(input) {
        u32 written = 0; usize remaining = text.byte_length(input) - offset; if remaining > 16384 { remaining = 16384; }
        ok = sh39_capture_write(host.input_write, sh28_pointer(memory.load_usize(reinterpret(ptr byte, &input))) + offset, cast(u32, remaining), &written, null) != 0 && written > 0 && written <= remaining;
        offset = offset + written;
    }
    sh39_capture_close_handle(host.input_write); host.input_write = 0; host.input_released = true; return ok;
}

unsafe bool sh39_programs38_record(ref Sh39ReferenceGate gate, text id, text command, text directory, ref Sh39Programs38Host host, i32 expected, bool nonzero) {
    ref Sh39NetworkChild child = host.child; usize elapsed = process.monotonic_milliseconds() - child.started;
    bool timeout = elapsed >= child.timeout; bool memory_exceeded = child.peak_private > 268435456 || child.peak_job_private > 268435456 || child.peak_working_set > 67108864;
    bool output_exceeded = !child.output.ok || !child.errors.ok || child.output.length + child.errors.length > 4194304;
    bool complete = sh39_network_child_finished(child) && !child.failed && !timeout && !memory_exceeded && !output_exceeded;
    bool exit_ok = child.observed && child.exit_code == expected; if nonzero { exit_ok = child.observed && child.exit_code != 0; }
    bool expected_failure = nonzero && child.exit_code == 70 && native_contains(d_buffer_text(child.errors), "error[OPENC-SCRIPT-FAILURE-001]");
    bool internal = native_contains(d_buffer_text(child.errors), "SH28-BRIDGE") || native_contains(d_buffer_text(child.errors), "missing runtime bridge") ||
        (!expected_failure && native_contains(d_buffer_text(child.errors), "OpenC checked failure")) || native_contains(d_buffer_text(child.errors), "OpenC target fault");
    bool passed = complete && exit_ok && child.launched && child.guarded && !internal;
    gate.commands = gate.commands + 1; bool row = sh39_gate_row_begin(gate, text.concat(id, ":execute"), passed);
    d_put(gate.rows, ",\"command\":"); sh39_json_text(gate.rows, command); d_put(gate.rows, ",\"cwd\":"); sh39_json_text(gate.rows, directory);
    d_put(gate.rows, ",\"measurement\":{\"launched\":"); native_put_bool(gate.rows, child.launched);
    d_put(gate.rows, ",\"supervision_complete\":"); native_put_bool(gate.rows, complete); d_put(gate.rows, ",\"guarded_before_execution\":"); native_put_bool(gate.rows, child.guarded);
    d_put(gate.rows, ",\"exit_code\":"); if !child.observed { d_put(gate.rows, "null"); }
    else if child.exit_code < 0 { d_put(gate.rows, "-"); d_put_usize(gate.rows, cast(usize, -cast(i64, child.exit_code))); } else { d_put_usize(gate.rows, cast(usize, child.exit_code)); }
    d_put(gate.rows, ",\"elapsed_ms\":"); d_put_usize(gate.rows, elapsed); d_put(gate.rows, ",\"peak_private_bytes\":"); d_put_usize(gate.rows, child.peak_private);
    d_put(gate.rows, ",\"peak_job_private_bytes\":"); d_put_usize(gate.rows, child.peak_job_private); d_put(gate.rows, ",\"peak_working_set_bytes\":"); d_put_usize(gate.rows, child.peak_working_set);
    d_put(gate.rows, ",\"timed_out\":"); native_put_bool(gate.rows, timeout); d_put(gate.rows, ",\"memory_limit_exceeded\":"); native_put_bool(gate.rows, memory_exceeded);
    d_put(gate.rows, ",\"output_limit_exceeded\":"); native_put_bool(gate.rows, output_exceeded); d_put(gate.rows, "},\"prompt_observed_before_input\":"); native_put_bool(gate.rows, host.prompt_before_input);
    d_put(gate.rows, ",\"stdout\":"); bool output_saved = sh39_gate_stream_record(gate, "stdout", child.output);
    d_put(gate.rows, ",\"stderr\":"); bool errors_saved = sh39_gate_stream_record(gate, "stderr", child.errors); d_put(gate.rows, "}");
    if !output_saved || !errors_saved { gate.ok = false; } return row && output_saved && errors_saved;
}

unsafe bool sh39_programs38_wait(ref Sh39Programs38Host host) {
    bool ok = true;
    while ok && !sh39_network_child_finished(host.child) { ok = sh39_programs38_host_step(host); if ok { sh39_capture_sleep(1); } }
    return ok && !host.child.failed && sh39_network_child_finished(host.child);
}
