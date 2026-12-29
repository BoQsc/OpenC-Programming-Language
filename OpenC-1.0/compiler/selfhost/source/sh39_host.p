import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe usize sh39_host_number(ptr byte data, usize offset, usize width) {
    usize value = 0; usize index = 0;
    while index < width { value = value | (cast(usize, cast(u8, *(data + offset + index))) << (index * 8)); index = index + 1; } return value;
}

unsafe status sh39_host_call(text name, ptr byte arguments, usize count, ref usize result) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library); if !opened.ok { return opened; }
    scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return resolved; }
    result = sh28_platform_call(address, arguments, count); return status{code = 0};
}

unsafe status sh39_host_ticks(out usize ticks, out usize frequency) {
    usize counter = 0; usize rate = 0; usize returned = 0;
    usize[1] arguments = {sh28_platform_word(reinterpret(ptr byte, &rate))};
    status queried = sh39_host_call("QueryPerformanceFrequency", reinterpret(ptr byte, &arguments), 1, returned);
    if !queried.ok || returned == 0 || rate == 0 || rate > 1000000000 { return status{code = 3}; }
    arguments[0] = sh28_platform_word(reinterpret(ptr byte, &counter));
    queried = sh39_host_call("QueryPerformanceCounter", reinterpret(ptr byte, &arguments), 1, returned);
    if !queried.ok || returned == 0 { return status{code = 3}; }
    ticks = counter; frequency = rate; return status{code = 0};
}

unsafe bool sh39_host_facts(ref DBuffer report) {
    ptr byte data = memory.alloc(128); if data == null { return false; } scope memory.free(data);
    usize cursor = 0; while cursor < 128 { *(data + cursor) = cast(byte, 0); cursor = cursor + 1; }
    usize returned = 0; usize[3] arguments = {sh28_platform_word(data), 0, 0};
    status queried = sh39_host_call("GetNativeSystemInfo", reinterpret(ptr byte, &arguments), 1, returned); if !queried.ok { return false; }
    usize ticks; usize frequency; status timed = sh39_host_ticks(out ticks, out frequency); if !timed.ok { return false; }
    d_put(report, "{\"schema\":\"openc.host.v1\",\"architecture\":"); d_put_usize(report, sh39_host_number(data, 0, 2));
    d_put(report, ",\"logical_processors\":"); d_put_usize(report, sh39_host_number(data, 32, 4));
    d_put(report, ",\"page_bytes\":"); d_put_usize(report, sh39_host_number(data, 4, 4));
    d_put(report, ",\"allocation_granularity\":"); d_put_usize(report, sh39_host_number(data, 40, 4));
    d_put(report, ",\"monotonic_ticks\":"); d_put_usize(report, ticks);
    d_put(report, ",\"ticks_per_second\":"); d_put_usize(report, frequency);
    memory.store_usize(data + 48, 80);
    arguments[0] = ~cast(usize, 0); arguments[1] = sh28_platform_word(data + 48); arguments[2] = 80;
    queried = sh39_host_call("K32GetProcessMemoryInfo", reinterpret(ptr byte, &arguments), 3, returned);
    if !queried.ok || returned == 0 { return false; }
    d_put(report, ",\"working_set_bytes\":"); d_put_usize(report, memory.load_usize(data + 64));
    d_put(report, ",\"peak_working_set_bytes\":"); d_put_usize(report, memory.load_usize(data + 56));
    d_put(report, ",\"private_bytes\":"); d_put_usize(report, memory.load_usize(data + 120));
    d_put(report, "}\n"); return report.ok;
}

unsafe bool sh39_host_quote(ref DBuffer command, text value) {
    d_put_byte(command, 34); usize cursor = 0; usize slashes = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); if character == 0 { return false; } cursor = cursor + 1;
        if character == 92 { slashes = slashes + 1; continue; }
        usize count = slashes; if character == 34 { count = slashes * 2 + 1; }
        while count != 0 { d_put_byte(command, 92); count = count - 1; }
        slashes = 0; d_put_byte(command, character);
    }
    slashes = slashes * 2; while slashes != 0 { d_put_byte(command, 92); slashes = slashes - 1; }
    d_put_byte(command, 34); return command.ok;
}

unsafe void sh39_host_json(ref DBuffer report, text value) {
    d_put_byte(report, 34); usize cursor = 0;
    while cursor < text.byte_length(value) {
        u8 character = byte_at_or_zero(value, cursor); cursor = cursor + 1;
        if character == 34 || character == 92 { d_put_byte(report, 92); d_put_byte(report, character); }
        else if character < 32 {
            d_put(report, "\\u00");
            u8 high = character >> 4; u8 low = character & 15;
            if high < 10 { d_put_byte(report, high + 48); } else { d_put_byte(report, high + 87); }
            if low < 10 { d_put_byte(report, low + 48); } else { d_put_byte(report, low + 87); }
        } else { d_put_byte(report, character); }
    }
    d_put_byte(report, 34);
}

unsafe i32 sh39_host_command() {
    text operation = process.argument(1); text output_path = ""; usize timeout = 300000; usize argument = 2; bool release_profile = false; bool seen_timeout = false; usize timeout_digits = 0;
    while argument < process.argument_count() && process.argument(argument) != "--" {
        text value = process.argument(argument);
        if cli_has_prefix(value, "--output=") { output_path = cli_remove_prefix(value, "--output="); }
        else if operation == "measure" && value == "--profile=release-controller" && !release_profile { release_profile = true; }
        else if operation == "measure" && cli_has_prefix(value, "--timeout-ms=") {
            text digits = cli_remove_prefix(value, "--timeout-ms="); timeout_digits = text.byte_length(digits); if seen_timeout || timeout_digits > 7 { return 64; } timeout = native_parse_usize(digits); seen_timeout = true;
        }
        else { io.error("usage: openc tool host [--output=JSON] | tool measure [--output=JSON] [--timeout-ms=N] [--profile=release-controller] -- PROGRAM ARGS...\n"); return 64; }
        argument = argument + 1;
    }
    if operation != "host" && operation != "measure" { return 64; }
    usize report_limit = 1048576;
    if operation == "measure" { report_limit = 20971520; }
    DBuffer report = d_buffer_create(report_limit); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    bool completed = true;
    if operation == "host" {
        if argument != process.argument_count() { return 64; }
        if !sh39_host_facts(report) { return 1; }
    } else {
        usize maximum_timeout = 300000; if release_profile { maximum_timeout = 2700000; if !seen_timeout { timeout = maximum_timeout; } }
        if timeout == 0 || timeout > maximum_timeout || (!release_profile && timeout_digits > 6) || argument + 1 >= process.argument_count() { return 64; }
        DBuffer command = d_buffer_create(32768); ptr byte command_owner = reinterpret(ptr byte, &command); scope d_buffer_destroy_owner(command_owner); argument = argument + 1;
        while argument < process.argument_count() {
            if command.length != 0 { d_put(command, " "); } if !sh39_host_quote(command, process.argument(argument)) { return 64; } argument = argument + 1;
        }
        if !command.ok { return 64; }
        Sh39Capture captured = sh39_capture_create(4194304);
        ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
        if release_profile { completed = sh39_process_capture_budget(d_buffer_text(command), "", "", timeout, 536870912, 268435456, captured); }
        else { completed = sh39_process_capture(d_buffer_text(command), "", "", timeout, captured); }
        d_put(report, "{\"schema\":\"openc.measure.v2\""); if release_profile { d_put(report, ",\"profile\":\"release-controller\""); }
        d_put(report, ",\"command\":"); sh39_host_json(report, d_buffer_text(command));
        d_put(report, ",\"measurement\":"); sh39_capture_report(report, captured); d_put(report, "}\n");
    }
    if !report.ok { return 1; }
    if text.byte_length(output_path) != 0 { status written = file.write_text(output_path, d_buffer_text(report)); if !written.ok { return 1; } }
    else { io.print(d_buffer_text(report)); }
    if !completed { return 1; }
    return 0;
}
