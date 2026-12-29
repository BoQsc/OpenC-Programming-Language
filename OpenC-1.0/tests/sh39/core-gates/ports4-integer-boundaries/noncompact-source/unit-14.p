import system.memory;
import system.text;

struct Sh39PlatformChecks { DBuffer values; usize total; usize passed; }

text sh39_platform_bool(bool value) { if value { return "true"; } return "false"; }

unsafe bool sh39_platform_markers(text source, text markers, bool present) {
    usize cursor = 0;
    while cursor < text.byte_length(markers) {
        usize start = cursor; while cursor < text.byte_length(markers) && byte_at_or_zero(markers, cursor) != 10 { cursor = cursor + 1; }
        if cursor != start && native_contains(source, sh39_library_slice(markers, start, cursor - start)) != present { return false; } cursor = cursor + 1;
    }
    return true;
}

struct Sh39PlatformEnvironment { DBuffer path; bool existed; bool saved; bool changed; }

unsafe bool sh39_platform_env_set(ptr byte value) {
    ptr byte name = sh28_platform_utf16("PATH"); if name == null { return false; } scope memory.free(name);
    usize returned = 0; usize[2] arguments = {sh28_platform_word(name), sh28_platform_word(value)};
    status set = sh39_host_call("SetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 2, returned); return set.ok && returned != 0;
}

unsafe bool sh39_platform_environment(ref Sh39PlatformEnvironment saved) {
    ptr byte name = sh28_platform_utf16("PATH"); if name == null { return false; } scope memory.free(name);
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize clear_error = sh39_platform_abi_export(kernel, "SetLastError"); usize get_error = sh39_platform_abi_export(kernel, "GetLastError"); usize get_value = sh39_platform_abi_export(kernel, "GetEnvironmentVariableW");
    if clear_error == 0 || get_error == 0 || get_value == 0 { return false; }
    usize returned = 0; usize[3] arguments = {0, 0, 0}; sh28_platform_call(clear_error, reinterpret(ptr byte, &arguments), 1);
    arguments[0] = sh28_platform_word(name); arguments[1] = sh28_platform_word(saved.path.data); arguments[2] = saved.path.capacity / 2;
    usize units = sh28_platform_call(get_value, reinterpret(ptr byte, &arguments), 3); returned = sh28_platform_call(get_error, null, 0);
    if units >= saved.path.capacity / 2 || (units == 0 && returned != 0 && returned != 203) { return false; }
    saved.existed = units != 0 || returned != 203; saved.path.length = (units + 1) * 2; *(saved.path.data + units * 2) = cast(byte, 0); *(saved.path.data + units * 2 + 1) = cast(byte, 0); saved.saved = true;
    DBuffer system = d_buffer_create(65536); arguments[0] = sh28_platform_word(system.data); arguments[1] = 32768;
    status found = sh39_host_call("GetSystemDirectoryW", reinterpret(ptr byte, &arguments), 2, returned);
    bool okay = found.ok && returned > 0 && returned < 32768; if okay { saved.changed = true; okay = sh39_platform_env_set(system.data); }
    d_buffer_destroy(system); return okay;
}

unsafe void sh39_platform_environment_destroy(ptr byte owner) {
    ref Sh39PlatformEnvironment saved = *reinterpret(ptr Sh39PlatformEnvironment, owner);
    if saved.saved && saved.changed { ptr byte value = null; if saved.existed { value = saved.path.data; } sh39_platform_env_set(value); }
    d_buffer_destroy(saved.path);
}

unsafe bool sh39_platform_environment_restore(ref Sh39PlatformEnvironment saved) {
    if !saved.saved || !saved.changed { return false; } ptr byte value = null; if saved.existed { value = saved.path.data; }
    bool restored = sh39_platform_env_set(value); if restored { saved.changed = false; } return restored;
}

unsafe bool sh39_platform_no_toolchain_files(text directory, usize depth, ref usize count) {
    if depth > 32 || count > 10000 { return false; }
    ptr byte wide = sh28_platform_utf16(sh39_library_join(directory, "*")); if wide == null { return false; } scope memory.free(wide);
    DBuffer data = d_buffer_create(592); ptr byte data_owner = reinterpret(ptr byte, &data); scope d_buffer_destroy_owner(data_owner);
    usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data.data)}; usize handle = 0;
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return false; } scope sh28_platform_library_close(kernel);
    usize first = sh39_platform_abi_export(kernel, "FindFirstFileW"); usize next = sh39_platform_abi_export(kernel, "FindNextFileW"); usize last_error = sh39_platform_abi_export(kernel, "GetLastError");
    if first == 0 || next == 0 || last_error == 0 { return false; }
    handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2); if handle == ~cast(usize, 0) { return false; }
    scope sh39_audit_close(handle); DBuffer name = d_buffer_create(1041); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    while true {
        if !sh39_audit_name(data.data, name) { return false; } text entry = d_buffer_text(name);
        if entry != "." && entry != ".." {
            count = count + 1; if count > 10000 { return false; } usize attributes = sh39_host_number(data.data, 0, 4); if (attributes & 1024) != 0 { return false; }
            if (attributes & 16) != 0 { if !sh39_platform_no_toolchain_files(sh39_library_join(directory, entry), depth + 1, count) { return false; } }
            else {
                usize suffix = name.length; while suffix != 0 && *(name.data + suffix - 1) != cast(byte, 46) { suffix = suffix - 1; }
                DBuffer extension = d_buffer_create(64); usize cursor = suffix;
                while cursor < name.length { u8 value = cast(u8, *(name.data + cursor)); if value >= 65 && value <= 90 { value = value + 32; } d_put_byte(extension, value); cursor = cursor + 1; }
                text ext = d_buffer_text(extension); bool forbidden = ext == "c" || ext == "obj" || ext == "o" || ext == "rsp"; d_buffer_destroy(extension); if forbidden { return false; }
            }
        }
        arguments[0] = handle; arguments[1] = sh28_platform_word(data.data); usize returned = sh28_platform_call(next, reinterpret(ptr byte, &arguments), 2);
        if returned == 0 { return sh28_platform_call(last_error, null, 0) == 18; }
    }
    return false;
}

unsafe void sh39_platform_check(ref Sh39PlatformChecks checks, text name, bool passed) {
    if checks.total != 0 { d_put_byte(checks.values, 44); }
    sh39_library_json(checks.values, name); d_put_byte(checks.values, 58); native_put_bool(checks.values, passed);
    checks.total = checks.total + 1; if passed { checks.passed = checks.passed + 1; }
}

text sh39_platform_authority(text gate) {
    if gate == "abi-x64" { return "scripts/verify_sh15_windows_x64.py"; }
    if gate == "pe-runtime" { return "scripts/verify_sh16_pe_runtime.py"; }
    if gate == "winmd" { return "scripts/verify_sh17_winmd_projection.py"; }
    if gate == "windows-modules" { return "scripts/verify_sh18_windows_modules.py"; }
    if gate == "native-scalars" { return "scripts/verify_sh19_native_scalars.py"; }
    return "";
}

text sh39_platform_authority_hash(text gate) {
    if gate == "abi-x64" { return "63b8a09a20f4e9d954977abc7eb478617db86eb3307c9668b433cdc564f287ae"; }
    if gate == "pe-runtime" { return "8f74483e38a65e0df448531b686924a9bb831234b55ebbbc7a57ba750c48f9da"; }
    if gate == "winmd" { return "001781bef305271fe2119d4b554e42d57366290688882adb94aa4836e473fbd1"; }
    if gate == "windows-modules" { return "11641a14941a754b7846a89732f669abd93159b093b888b53fb4e11713a34fee"; }
    if gate == "native-scalars" { return "a6530142a567a75716149f767203adc7680ecc9a3ff8dc1435932fc228792f98"; }
    return "";
}

unsafe bool sh39_platform_bind(text root, text relative, ref DBuffer bindings) {
    return sh39_library_hash_input(sh39_library_join(root, relative), 33554432, bindings);
}

unsafe bool sh39_platform_unchanged(ref DBuffer bindings) {
    usize cursor = 0; bool okay = bindings.ok;
    while cursor < bindings.length {
        usize start = cursor; while cursor < bindings.length && *(bindings.data + cursor) != cast(byte, 0) { cursor = cursor + 1; }
        if cursor == bindings.length || bindings.length - cursor < 66 { return false; }
        text filename = text.from_utf8(bindings.data + start, cursor - start);
        okay = sh39_library_hash(filename, text.from_utf8(bindings.data + cursor + 1, 64)) && okay;
        cursor = cursor + 66;
    }
    return okay;
}

unsafe bool sh39_platform_command(ref DBuffer command, text directory, usize timeout, ref Sh39Capture capture, ref DBuffer observations) {
    if observations.length != 0 { d_put_byte(observations, 44); }
    d_put(observations, "{\"command\":"); sh39_library_json(observations, d_buffer_text(command));
    bool ran = command.ok && sh39_process_capture(d_buffer_text(command), directory, "", timeout, capture);
    d_put(observations, ",\"measurement\":"); sh39_capture_report(observations, capture); d_put_byte(observations, 125);
    return ran && sh39_library_capture_ok(capture, 268435456, 8388608);
}

unsafe bool sh39_platform_invoke(text compiler, text operation, text first, text second, text third, text fourth, text directory, usize timeout, ref DBuffer observations) {
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, compiler); sh39_library_arg(command, operation);
    if first != "" { sh39_library_arg(command, first); } if second != "" { sh39_library_arg(command, second); }
    if third != "" { sh39_library_arg(command, third); } if fourth != "" { sh39_library_arg(command, fourth); }
    Sh39Capture capture = sh39_capture_create(4194304); ptr byte owner = reinterpret(ptr byte, &capture); scope sh39_capture_destroy_owner(owner);
    bool okay = sh39_platform_command(command, directory, timeout, capture, observations) && capture.exit_code == 0;
    d_buffer_destroy(command); return okay;
}

unsafe bool sh39_platform_equal_files(text first, text second, usize limit) {
    DBuffer left = sh39_library_read(first, limit); DBuffer right = sh39_library_read(second, limit);
    bool same = sh39_library_same(left, right); d_buffer_destroy(left); d_buffer_destroy(right); return same;
}

unsafe bool sh39_platform_json_equal(text left, text right, usize depth) {
    if depth > 16 || left == "" || right == "" { return false; }
    u8 kind = byte_at_or_zero(left, 0); if kind != byte_at_or_zero(right, 0) { return false; }
    if kind == 34 { return sh39_library_decode(left) == sh39_library_decode(right); }
    if kind == 91 {
        JsonState first = JsonState{cursor = 0, failed = false}; JsonState second = JsonState{cursor = 0, failed = false};
        while !first.failed && !second.failed {
            text one = sh39_library_next(left, first); text two = sh39_library_next(right, second);
            if one == "" || two == "" { return one == "" && two == "" && !first.failed && !second.failed; }
            if !sh39_platform_json_equal(one, two, depth + 1) { return false; }
        }
        return false;
    }
    if kind != 123 { return left == right; }
    usize[2] counts = {0, 0}; text[2] objects = {left, right}; usize side = 0;
    while side < 2 {
        JsonState state = JsonState{cursor = 0, failed = false}; text object = objects[side]; if !project_json_take(object, state, 123) { return false; }
        while !state.failed {
            project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            TextSpan key = project_json_string(object, state); text name = sh39_library_slice(object, key.start, key.length);
            if !project_json_take(object, state, 58) { return false; } project_json_skip_space(object, state); usize start = state.cursor;
            if !sh39_json_value(object, state, 1) { return false; }
            if side == 0 && !sh39_platform_json_equal(sh39_library_slice(object, start, state.cursor - start), sh39_library_raw(right, name), depth + 1) { return false; }
            counts[side] = counts[side] + 1; project_json_skip_space(object, state); if byte_at_or_zero(object, state.cursor) == 125 { break; }
            if !project_json_take(object, state, 44) { return false; }
        }
        if !project_json_take(object, state, 125) || state.failed { return false; } side = side + 1;
    }
    return counts[0] == counts[1];
}

unsafe bool sh39_platform_project_bind(text root, text relative, ref DBuffer bindings) {
    text filename = sh39_library_join(root, relative); usize slash = text.byte_length(filename);
    while slash != 0 && byte_at_or_zero(filename, slash - 1) != 47 && byte_at_or_zero(filename, slash - 1) != 92 { slash = slash - 1; }
    text base = sh39_library_slice(filename, 0, slash); DBuffer project = sh39_library_read(filename, 262144);
    bool okay = project.ok && sh39_platform_bind(root, relative, bindings); text modules = sh39_library_raw(d_buffer_text(project), "modules");
    JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    if !project_json_take(modules, state, 123) { d_buffer_destroy(project); return false; }
    while !state.failed {
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        project_json_string(modules, state); if !project_json_take(modules, state, 58) { break; }
        project_json_skip_space(modules, state); usize start = state.cursor; if !sh39_json_value(modules, state, 1) { break; }
        text paths = sh39_library_slice(modules, start, state.cursor - start); JsonState items = JsonState{cursor = 0, failed = false};
        while !items.failed {
            text item = sh39_library_next(paths, items); if item == "" { break; }
            okay = sh39_library_hash_input(sh39_library_join(base, sh39_library_decode(item)), 33554432, bindings) && okay; count = count + 1;
        }
        if items.failed { okay = false; }
        project_json_skip_space(modules, state); if byte_at_or_zero(modules, state.cursor) == 125 { break; }
        if !project_json_take(modules, state, 44) { break; }
    }
    if !project_json_take(modules, state, 125) { okay = false; } d_buffer_destroy(project); return okay && !state.failed && count != 0;
}

unsafe bool sh39_platform_gate(text compiler, text root, text output, text gate_name, ref DBuffer report) {
    text authority = sh39_platform_authority(gate_name); if authority == "" { return false; }
    DBuffer bindings = d_buffer_create(1048576); ptr byte bindings_owner = reinterpret(ptr byte, &bindings); scope d_buffer_destroy_owner(bindings_owner);
    DBuffer observations = d_buffer_create(16777216); ptr byte observations_owner = reinterpret(ptr byte, &observations); scope d_buffer_destroy_owner(observations_owner);
    Sh39PlatformChecks checks = Sh39PlatformChecks{values = d_buffer_create(131072), total = 0, passed = 0}; ptr byte checks_owner = reinterpret(ptr byte, &checks.values); scope d_buffer_destroy_owner(checks_owner);
    bool admitted = sh39_library_hash(sh39_library_join(root, authority), sh39_platform_authority_hash(gate_name)) && sh39_platform_bind(root, authority, bindings) && sh39_library_hash_input(compiler, 67108864, bindings);
    text[7] units = {"sh39_platform_gates.p", "sh39_platform_gates_pe.p", "sh39_platform_gates_abi.p", "sh39_platform_gates_runtime.p", "sh39_platform_gates_winmd.p", "sh39_platform_gates_modules.p", "sh39_platform_gates_scalars.p"};
    usize index = 0; while index < 7 { admitted = sh39_platform_bind(root, text.concat("compiler/selfhost/source/", units[index]), bindings) && admitted; index = index + 1; }
    bool fresh = admitted && sh39_library_attributes(output) == 4294967295 && sh39_library_mkdir(output);
    sh39_platform_check(checks, "fresh_directory_and_supplied_compiler", fresh);
    if fresh {
        if gate_name == "abi-x64" { sh39_platform_abi(compiler, root, output, checks, observations, bindings); }
        if gate_name == "pe-runtime" { sh39_platform_runtime(compiler, root, output, checks, observations, bindings); }
        if gate_name == "winmd" { sh39_platform_winmd(compiler, root, output, checks, observations, bindings); }
        if gate_name == "windows-modules" { sh39_platform_modules(compiler, root, output, checks, observations, bindings); }
        if gate_name == "native-scalars" { sh39_platform_scalars(compiler, root, output, checks, observations, bindings); }
    }
    sh39_platform_check(checks, "compiler_and_all_bound_inputs_unchanged", admitted && sh39_platform_unchanged(bindings));
    bool passed = fresh && checks.total == checks.passed && checks.values.ok && observations.ok && report.ok;
    d_put(report, "{\"schema\":\"openc.sh39.platform_gate.v1\",\"gate\":"); sh39_library_json(report, gate_name);
    d_put(report, ",\"authority\":"); sh39_library_json(report, authority); d_put(report, ",\"authority_executed\":false,\"partial\":"); native_put_bool(report, !fresh); d_put(report, ",\"sh19_complete\":false,\"inputs\":"); sh39_library_bindings_json(report, bindings);
    d_put(report, ",\"checks\":{"); d_put_raw(report, checks.values.data, checks.values.length); d_put(report, "},\"checks_passed\":"); d_put_usize(report, checks.passed);
    d_put(report, ",\"checks_total\":"); d_put_usize(report, checks.total); d_put(report, ",\"observations\":["); d_put_raw(report, observations.data, observations.length);
    d_put(report, "],\"status\":"); sh39_put_status(report, passed); d_put(report, "}\n");
    bool written = fresh && report.ok && sh39_write_new(sh39_library_join(output, "report.json"), d_buffer_text(report)); return passed && written;
}
