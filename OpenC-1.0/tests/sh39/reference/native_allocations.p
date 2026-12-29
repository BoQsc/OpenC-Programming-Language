import system.io;
import system.memory;
import system.process;

unsafe void sh39_profile_sample(text event, text site, usize requested) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { io.error("profile: kernel32 unavailable\n"); return; }
    scope sh28_platform_library_close(library);
    usize address; status resolved = sh28_platform_symbol(library, "K32GetProcessMemoryInfo", out address);
    if !resolved.ok { io.error("profile: process counters unavailable\n"); return; }
    usize[10] counters = {80, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    usize[3] arguments = {~cast(usize, 0), sh28_platform_word(reinterpret(ptr byte, &counters)), 80};
    if sh28_platform_call(address, reinterpret(ptr byte, &arguments), 3) == 0 { io.error("profile: counter query failed\n"); return; }
    DBuffer record = d_buffer_create(1024);
    d_put(record, "{\"event\":"); sh39_json_text(record, event); d_put(record, ",\"site\":"); sh39_json_text(record, site);
    d_put(record, ",\"requested_bytes\":"); d_put_usize(record, requested);
    d_put(record, ",\"private_bytes\":"); d_put_usize(record, counters[9]);
    d_put(record, ",\"working_set_bytes\":"); d_put_usize(record, counters[2]);
    d_put(record, ",\"peak_working_set_bytes\":"); d_put_usize(record, counters[1]);
    d_put(record, ",\"pagefile_bytes\":"); d_put_usize(record, counters[7]);
    d_put(record, ",\"peak_pagefile_bytes\":"); d_put_usize(record, counters[8]); d_put(record, "}\n");
    io.error(d_buffer_text(record)); d_buffer_destroy(record);
}

unsafe ptr byte sh39_profile_alloc(text site, usize requested) {
    sh39_profile_sample("before", site, requested);
    ptr byte result = memory.alloc(requested);
    sh39_profile_sample("after", site, requested); return result;
}

unsafe DBuffer sh39_profile_buffer(text site, usize requested) {
    sh39_profile_sample("before", site, requested);
    DBuffer result = d_buffer_create(requested);
    sh39_profile_sample("after", site, requested); return result;
}

unsafe i32 main() {
    if process.argument_count() < 2 || process.argument(0) != "tool" || process.argument(1) != "metadata" { return 64; }
    sh39_profile_sample("start", "metadata.command", 0);
    i32 result = sh39_metadata_command();
    sh39_profile_sample("finish", "metadata.command", 0); return result;
}
