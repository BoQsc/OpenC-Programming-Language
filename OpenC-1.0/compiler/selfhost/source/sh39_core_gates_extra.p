import system.memory;
import system.text;

unsafe bool sh39_core_extra_bind(text filename, usize limit, ref DBuffer bindings) {
    DBuffer staged = d_buffer_create(text.byte_length(filename) + 66);
    bool read = sh39_library_hash_input(filename, limit, staged); if read { d_put_raw(bindings, staged.data, staged.length); }
    d_buffer_destroy(staged); return read && bindings.ok;
}

unsafe status sh39_core_extra_call(text library_name, text name, ptr byte arguments, usize count, ref usize returned) {
    usize library; status opened = sh28_platform_library_open(library_name, out library); if !opened.ok { return opened; } scope sh28_platform_library_close(library);
    usize function; status found = sh28_platform_symbol(library, name, out function); if !found.ok { return found; }
    returned = sh28_platform_call(function, arguments, count); return status{code = 0};
}

unsafe void sh39_core_extra_u16(ptr byte data, usize offset, usize value) {
    *(data + offset) = cast(byte, value & 255); *(data + offset + 1) = cast(byte, (value >> 8) & 255);
}

unsafe bool sh39_core_extra_public_project(text root, text directory, ref Sh39CoreRun run) {
    text registration_path = sh39_library_join(root, "standard_library/openc.project.json"); DBuffer registration = sh39_library_read(registration_path, 262144);
    bool okay = registration.ok && sh39_core_extra_bind(registration_path, 262144, run.bindings); text modules = sh39_library_raw(d_buffer_text(registration), "modules");
    DBuffer project = d_buffer_create(16384); d_put(project, "{\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"app.main\":[\"main.p\"]");
    text[6] names = {"file", "io", "memory", "path", "process", "text"}; usize index = 0;
    while index < 6 {
        text name = text.concat("system.", names[index]); text list = sh39_library_raw(modules, name); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
        d_put_byte(project, 44); sh39_library_json(project, name); d_put(project, ":[");
        while !state.failed {
            text raw = sh39_library_next(list, state); if raw == "" { break; } text relative = sh39_library_decode(raw); if !sh39_relative_safe(relative) { state.failed = true; break; }
            if count != 0 { d_put_byte(project, 44); } sh39_library_json(project, text.concat("@openc/standard_library/", relative)); count = count + 1;
        }
        if state.failed || count == 0 { okay = false; } d_put_byte(project, 93); index = index + 1;
    }
    d_put(project, "}}"); d_buffer_destroy(registration); bool written = okay && project.ok && sh39_library_write(sh39_library_join(directory, "openc.project.json"), project); d_buffer_destroy(project); return written;
}

unsafe bool sh39_core_extra_build(text compiler, text project, text binary, text directory, ref Sh39Capture capture, ref Sh39CoreRun run) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); d_put(command, " build --no-cache"); sh39_library_arg(command, text.concat("--project=", project)); sh39_library_arg(command, text.concat("--output=", binary));
    bool captured = sh39_core_run(command, directory, 30000, 268435456, 67108864, 2097152, capture, run.observations); d_buffer_destroy(command); return captured;
}
