import system.io;
import system.memory;
import system.text;

unsafe usize core_host_load(ptr byte name, usize file, u32 flags) {
    usize[3] arguments = {sh28_platform_word(name), cast(usize, file), cast(usize, flags)};
    return argument_api("LoadLibraryExW", reinterpret(ptr byte, &arguments), 3);
}
unsafe usize core_host_module(ptr byte name) {
    usize[1] arguments = {sh28_platform_word(name)};
    return argument_api("GetModuleHandleW", reinterpret(ptr byte, &arguments), 1);
}
unsafe usize core_host_address(usize library, ptr byte name) {
    usize[2] arguments = {cast(usize, library), sh28_platform_word(name)};
    return argument_api("GetProcAddress", reinterpret(ptr byte, &arguments), 2);
}
unsafe i32 core_host_unload(usize library) {
    usize[1] arguments = {cast(usize, library)};
    return cast(i32, argument_api("FreeLibrary", reinterpret(ptr byte, &arguments), 1));
}
unsafe usize core_host_command() {
    return argument_api("GetCommandLineW", null, 0);
}
unsafe usize core_host_local_free(usize address) {
    usize[1] arguments = {cast(usize, address)};
    return argument_api("LocalFree", reinterpret(ptr byte, &arguments), 1);
}
unsafe i32 core_host_widen(u32 page, u32 flags, ptr byte input, i32 length, ptr byte output, i32 capacity) {
    usize[6] arguments = {cast(usize, page), cast(usize, flags), sh28_platform_word(input), reinterpret(usize, cast(isize, length)), sh28_platform_word(output), reinterpret(usize, cast(isize, capacity))};
    return cast(i32, argument_api("MultiByteToWideChar", reinterpret(ptr byte, &arguments), 6));
}
unsafe i32 core_host_narrow(u32 page, u32 flags, ptr byte input, i32 length, ptr byte output, i32 capacity, ptr byte fallback, ptr byte used) {
    usize[8] arguments = {cast(usize, page), cast(usize, flags), sh28_platform_word(input), reinterpret(usize, cast(isize, length)), sh28_platform_word(output), reinterpret(usize, cast(isize, capacity)), sh28_platform_word(fallback), sh28_platform_word(used)};
    return cast(i32, argument_api("WideCharToMultiByte", reinterpret(ptr byte, &arguments), 8));
}
unsafe usize core_host_event(ptr byte attributes, i32 manual, i32 signaled, ptr byte name) {
    usize[4] arguments = {sh28_platform_word(attributes), reinterpret(usize, cast(isize, manual)), reinterpret(usize, cast(isize, signaled)), sh28_platform_word(name)};
    return argument_api("CreateEventW", reinterpret(ptr byte, &arguments), 4);
}
unsafe i32 core_host_set(usize event) {
    usize[1] arguments = {cast(usize, event)};
    return cast(i32, argument_api("SetEvent", reinterpret(ptr byte, &arguments), 1));
}
unsafe usize core_host_thread(ptr byte attributes, usize stack, usize callback, ptr byte context, u32 flags, ptr u32 identifier) {
    usize[6] arguments = {sh28_platform_word(attributes), cast(usize, stack), cast(usize, callback), sh28_platform_word(context), cast(usize, flags), sh28_platform_word(reinterpret(ptr byte, identifier))};
    return argument_api("CreateThread", reinterpret(ptr byte, &arguments), 6);
}
unsafe u32 core_host_wait(usize handle, u32 timeout) {
    usize[2] arguments = {cast(usize, handle), cast(usize, timeout)};
    return cast(u32, argument_api("WaitForSingleObject", reinterpret(ptr byte, &arguments), 2));
}
unsafe i32 core_host_exit(usize handle, ptr u32 code) {
    usize[2] arguments = {cast(usize, handle), sh28_platform_word(reinterpret(ptr byte, code))};
    return cast(i32, argument_api("GetExitCodeThread", reinterpret(ptr byte, &arguments), 2));
}
unsafe i32 core_host_close(usize handle) {
    usize[1] arguments = {cast(usize, handle)};
    return cast(i32, argument_api("CloseHandle", reinterpret(ptr byte, &arguments), 1));
}


unsafe ptr byte core_host_wide(text value) { return sh28_platform_utf16(value); }

unsafe usize core_host_symbol(usize library, text name) {
    usize length = text.byte_length(name); ptr byte encoded = memory.alloc(length + 1); if encoded == null { return 0; }
    text.copy_utf8_unchecked(encoded, name); *(encoded + length) = cast(byte, 0); usize address = core_host_address(library, encoded); memory.free(encoded); return address;
}

unsafe usize core_host_find(text name) { ptr byte wide = core_host_wide(name); if wide == null { return 0; } usize handle = core_host_module(wide); memory.free(wide); return handle; }

unsafe bool core_host_shell() { return core_host_find("shell32.dll") != 0; }

unsafe usize core_host_count(usize function) { return sh28_platform_call(function, null, 0); }

export unsafe usize snapshot_thread(ptr byte context) {
    if core_host_wait(memory.load_usize(context), 10000) != 0 { return 2; }
    usize count = memory.load_usize(context + 24); usize count_fn = memory.load_usize(context + 8); usize hash_fn = memory.load_usize(context + 16);
    if memory.load_usize(context + 40) % 2 == 0 && core_host_count(count_fn) != count { return 3; }
    ptr byte hashes = sh28_platform_pointer(memory.load_usize(context + 32)); usize repeat = 0;
    while repeat < 32 {
        usize index = 0; while index < count {
            usize[1] argument = {index}; if sh28_platform_call(hash_fn, reinterpret(ptr byte, &argument), 1) != memory.load_usize(hashes + index * 8) { return 4; } index = index + 1;
        }
        if core_host_count(count_fn) != count { return 5; } repeat = repeat + 1;
    }
    return 0;
}

unsafe bool core_host_threads(usize own_module, usize count_fn, usize hash_fn, usize count, ptr byte hashes) {
    usize callback = core_host_symbol(own_module, "snapshot_thread"); if callback == 0 { return false; }
    usize start = core_host_event(null, 1, 0, null); if start == 0 { return false; }
    ptr byte contexts = memory.alloc(16 * 48); if contexts == null { core_host_close(start); return false; }
    usize[16] threads = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}; usize index = 0; usize created = 0;
    while index < 16 {
        ptr byte context = contexts + index * 48; memory.store_usize(context, start); memory.store_usize(context + 8, count_fn); memory.store_usize(context + 16, hash_fn);
        memory.store_usize(context + 24, count); memory.store_usize(context + 32, sh28_platform_word(hashes)); memory.store_usize(context + 40, index);
        threads[index] = core_host_thread(null, 0, callback, context, 0, null); if threads[index] == 0 { break; } created = created + 1; index = index + 1;
    }
    bool good = core_host_set(start) != 0 && created == 16; bool joined = true; index = 0;
    while index < created {
        if core_host_wait(threads[index], 10000) != 0 { good = false; joined = false; }
        else { u32 code = 0; if core_host_exit(threads[index], &code) == 0 || code != 0 { good = false; } }
        if core_host_close(threads[index]) == 0 { good = false; } index = index + 1;
    }
    if joined { memory.free(contexts); if core_host_close(start) == 0 { good = false; } }
    return good && joined;
}

unsafe ptr byte core_host_expected(ref usize count) {
    ptr byte shell_name = core_host_wide("shell32.dll"); if shell_name == null { return null; }
    usize shell = core_host_load(shell_name, 0, 2048); memory.free(shell_name); if shell == 0 { return null; }
    usize parse = core_host_symbol(shell, "CommandLineToArgvW"); if parse == 0 { core_host_unload(shell); return null; }
    i32 argc = 0; usize[2] arguments = {core_host_command(), sh28_platform_word(reinterpret(ptr byte, &argc))}; usize argv = sh28_platform_call(parse, reinterpret(ptr byte, &arguments), 2);
    if argv == 0 || argc < 1 || argc > 32768 { if argv != 0 { core_host_local_free(argv); } core_host_unload(shell); return null; }
    count = cast(usize, argc - 1); ptr byte hashes = memory.alloc((count + 1) * 8); bool okay = hashes != null; usize index = 0;
    while okay && index < count {
        usize word = memory.load_usize(sh28_platform_pointer(argv) + (index + 1) * 8); ptr byte wide = sh28_platform_pointer(word);
        i32 bytes = core_host_narrow(65001, 128, wide, -1, null, 0, null, null); if bytes < 1 { okay = false; break; }
        ptr byte encoded = memory.alloc(cast(usize, bytes)); if encoded == null { okay = false; break; }
        if core_host_narrow(65001, 128, wide, -1, encoded, bytes, null, null) != bytes { memory.free(encoded); okay = false; break; }
        usize length = cast(usize, bytes - 1); usize hash = length * 100000; usize cursor = 0;
        while cursor < length { hash = hash + cast(usize, cast(u8, *(encoded + cursor))) * (cursor + 1); cursor = cursor + 1; }
        memory.store_usize(hashes + index * 8, hash); memory.free(encoded); index = index + 1;
    }
    if core_host_local_free(argv) != 0 { okay = false; } if core_host_unload(shell) == 0 { okay = false; }
    if !okay { memory.free(hashes); return null; } return hashes;
}

unsafe i32 core_host_failure(text phase, usize cycle, bool concurrent) {
    io.print("{\"event\":\"failure\",\"phase\":\""); io.print(phase); io.print("\",\"cycle\":"); io.print(cycle); io.print(",\"concurrent\":"); io.print(concurrent); io.println(",\"detail\":1}"); return 1;
}

export unsafe usize argument_host_entry(usize own_module) {
    usize mode = argument_host_mode(); usize expected_count = 0; ptr byte expected = null;
    if mode == 0 { expected = core_host_expected(expected_count); if expected == null { return 1; } }
    ptr byte target = core_host_wide(argument_host_target()); if target == null { memory.free(expected); return 1; }
    if mode == 0 {
        usize library = core_host_load(target, 0, 2304); memory.free(target); if library == 0 { memory.free(expected); return 1; }
        usize count_fn = core_host_symbol(library, "snapshot_count"); usize hash_fn = core_host_symbol(library, "snapshot_hash");
        bool passed = count_fn != 0 && hash_fn != 0 && core_host_threads(own_module, count_fn, hash_fn, expected_count, expected);
        if !passed { return 1; } memory.free(expected); if core_host_unload(library) == 0 { return 1; }
        io.print("{\"passed\":true,\"threads\":16,\"repeats\":32,\"arguments\":"); io.print(expected_count); io.println("}"); return 0;
    }
    if core_host_shell() { memory.free(target); io.println("{\"event\":\"baseline\",\"status\":\"INCONCLUSIVE\",\"reason\":\"shell32_preloaded\"}"); return 77; }
    io.println("{\"event\":\"baseline\",\"shell32_loaded\":false,\"status\":\"PASS\"}"); usize phase = 0;
    while phase < 2 {
        bool concurrent = phase == 1; usize cycles = 32; if concurrent { cycles = 8; } usize cycle = 0;
        while cycle < cycles {
            if core_host_shell() { return cast(usize, core_host_failure("before_load_shell32_present", cycle, concurrent)); }
            usize library = core_host_load(target, 0, 2304); if library == 0 { return cast(usize, core_host_failure("load_candidate", cycle, concurrent)); }
            if core_host_find(argument_host_basename()) != library { return cast(usize, core_host_failure("candidate_handle_observation", cycle, concurrent)); }
            bool after_load = core_host_shell(); usize count_fn = core_host_symbol(library, "snapshot_count"); if count_fn == 0 { return cast(usize, core_host_failure("resolve_snapshot_count", cycle, concurrent)); }
            if concurrent { if !core_host_threads(own_module, count_fn, 0, 0, null) { return cast(usize, core_host_failure("snapshot_count_thread", cycle, concurrent)); } }
            else { usize repeat = 0; while repeat < 32 { if core_host_count(count_fn) != 0 { return cast(usize, core_host_failure("snapshot_count", cycle, concurrent)); } repeat = repeat + 1; } }
            bool after_calls = core_host_shell(); if core_host_unload(library) == 0 { return cast(usize, core_host_failure("unload_candidate", cycle, concurrent)); }
            if core_host_find(argument_host_basename()) != 0 { return cast(usize, core_host_failure("candidate_still_loaded", cycle, concurrent)); }
            if core_host_shell() { return cast(usize, core_host_failure("after_unload_shell32_present", cycle, concurrent)); }
            io.print("{\"event\":\"cycle\",\"cycle\":"); io.print(cycle); io.print(",\"concurrent\":"); io.print(concurrent);
            io.print(",\"shell32_before_load\":false,\"shell32_after_load\":"); io.print(after_load); io.print(",\"shell32_after_calls\":"); io.print(after_calls);
            io.println(",\"shell32_after_unload\":false,\"candidate_after_unload\":false,\"status\":\"PASS\"}"); cycle = cycle + 1;
        }
        phase = phase + 1;
    }
    memory.free(target); io.println("{\"event\":\"summary\",\"status\":\"PASS\",\"serial_cycles\":32,\"concurrent_cycles\":8,\"threads\":16,\"calls_per_thread\":32}"); return 0;
}

i32 main() { return 0; }

text argument_host_target() { return "C:\\Users\\windows10\\Documents\\OpenC Programming Language\\OpenC-1.0/tests/sh39/core-gates/observed-03-argument-snapshot/retaining/retaining.dll"; }
text argument_host_basename() { return "retaining.dll"; }
usize argument_host_mode() { return 2; }
