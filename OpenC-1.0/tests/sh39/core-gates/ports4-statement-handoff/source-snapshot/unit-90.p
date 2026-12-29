import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize sh39_content_gate_call(usize function, usize count, usize first, usize second, usize third, usize fourth, usize fifth, usize sixth) {
    if function == 0 || count > 6 { return 0; }
    usize[6] arguments = {first, second, third, fourth, fifth, sixth};
    return sh28_platform_call(function, reinterpret(ptr byte, &arguments), count);
}

unsafe usize sh39_content_gate_export(usize library, text name) {
    usize address; status found = sh28_platform_symbol(library, name, out address); if !found.ok { return 0; } return address;
}

unsafe void sh39_content_gate_abort(usize kernel) {
    usize exit_process = sh39_content_gate_export(kernel, "ExitProcess");
    sh39_content_gate_call(exit_process, 1, 1, 0, 0, 0, 0, 0);
    while true { }
}

unsafe bool sh39_content_gate_race(usize kernel, usize start, usize phase, usize count, ref usize address) {
    usize create = sh39_content_gate_export(kernel, "CreateThread"); usize wait = sh39_content_gate_export(kernel, "WaitForMultipleObjects");
    usize sleep = sh39_content_gate_export(kernel, "Sleep"); usize close = sh39_content_gate_export(kernel, "CloseHandle");
    if create == 0 || wait == 0 || sleep == 0 || close == 0 || start == 0 || count > 192 { return false; }
    ptr byte barrier = memory.alloc(8); ptr byte states = memory.alloc(16 * (64 + count * 8)); ptr byte threads = memory.alloc(128);
    if barrier == null || states == null || threads == null { memory.free(barrier); memory.free(states); memory.free(threads); return false; }
    scope memory.free(barrier); scope memory.free(states); scope memory.free(threads);
    write_usize(barrier, 0, 0); usize offset = 0;
    while offset < 16 * (64 + count * 8) { *(states + offset) = cast(byte, 0); offset = offset + 1; }
    usize ordinal = 0;
    while ordinal < 16 {
        ptr byte state = states + ordinal * (64 + count * 8);
        write_usize(state, 0, sh28_platform_word(barrier)); write_usize(state, 8, phase);
        write_usize(state, 16, ordinal); write_usize(state, 24, count);
        usize thread = sh39_content_gate_call(create, 6, 0, 0, start, sh28_platform_word(state), 0, 0);
        if thread == 0 { sh39_content_gate_abort(kernel); return false; }
        write_usize(threads, ordinal * 8, thread); ordinal = ordinal + 1;
    }
    usize started = process.monotonic_milliseconds(); bool ready = false;
    while !ready {
        ready = true; ordinal = 0;
        while ordinal < 16 { if read_usize(states + ordinal * (64 + count * 8), 40) == 0 { ready = false; } ordinal = ordinal + 1; }
        if process.monotonic_milliseconds() - started > 20000 { sh39_content_gate_abort(kernel); return false; }
        if !ready { sh39_content_gate_call(sleep, 1, 1, 0, 0, 0, 0, 0); }
    }
    write_usize(barrier, 0, 1);
    if sh39_content_gate_call(wait, 4, 16, sh28_platform_word(threads), 1, 40000, 0, 0) != 0 { sh39_content_gate_abort(kernel); return false; }
    bool valid = true; ordinal = 0;
    while ordinal < 16 {
        ptr byte state = states + ordinal * (64 + count * 8);
        if read_usize(state, 32) != 1 { valid = false; }
        if phase == 0 {
            usize current = read_usize(state, 48);
            if ordinal == 0 { address = current; }
            if current == 0 || current % 8 != 0 || current != address { valid = false; }
        } else {
            usize id = 0;
            while id < count { usize current = read_usize(state, 64 + id * 8); if current == 0 || current != read_usize(states, 64 + id * 8) { valid = false; } id = id + 1; }
        }
        sh39_content_gate_call(close, 1, read_usize(threads, ordinal * 8), 0, 0, 0, 0, 0); ordinal = ordinal + 1;
    }
    return valid;
}

unsafe i32 sh39_content_gate_cache_worker(text dll) {
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 1; }
    scope sh28_platform_library_close(kernel);
    usize load = sh39_content_gate_export(kernel, "LoadLibraryExW"); usize free = sh39_content_gate_export(kernel, "FreeLibrary");
    ptr byte wide = sh28_platform_utf16(dll); if wide == null || load == 0 || free == 0 { memory.free(wide); return 1; }
    usize library = sh39_content_gate_call(load, 3, sh28_platform_word(wide), 0, 2304, 0, 0, 0); memory.free(wide);
    if library == 0 { return 1; } scope sh39_resources_find_close(free, library);
    usize thread = sh39_content_gate_export(library, "cache_thread"); usize live = sh39_content_gate_export(library, "cache_live_bytes");
    usize sentinel = sh39_content_gate_export(library, "cache_count"); usize resources = sh39_content_gate_export(library, "cache_resource_count");
    usize bytes = sh39_content_gate_export(library, "cache_resource_bytes"); usize fault = sh39_content_gate_export(library, "cache_fault_cycle");
    if thread == 0 || live == 0 || sentinel == 0 || resources == 0 || bytes == 0 || fault == 0 { return 1; }
    usize address = 0;
    bool first = sh39_content_gate_race(kernel, thread, 0, 0, address) &&
        sh39_content_gate_call(sentinel, 0, 0, 0, 0, 0, 0, 0) == 4096 && sh39_content_gate_call(live, 0, 0, 0, 0, 0, 0, 0) == 3072;
    usize count = sh39_content_gate_call(resources, 0, 0, 0, 0, 0, 0, 0); usize decoded = sh39_content_gate_call(bytes, 0, 0, 0, 0, 0, 0, 0);
    if !first || count == 0 || count > 192 || decoded > 3145728 { return 1; }
    bool stable = sh39_content_gate_race(kernel, thread, 1, count, address);
    bool unlocked = sh39_content_gate_call(fault, 0, 0, 0, 0, 0, 0, 0) != 0;
    usize expected = 3072 + decoded + count;
    bool exact = sh39_content_gate_call(live, 0, 0, 0, 0, 0, 0, 0) == expected && sh39_content_gate_call(sentinel, 0, 0, 0, 0, 0, 0, 0) == 4096;
    if !stable || !unlocked || !exact { return 1; }
    io.print("{\"status\":\"PASS\",\"threads\":16,\"first_call_increments\":4096,\"resources\":"); io.print(count);
    io.print(",\"live_payload_bytes\":"); io.print(expected); io.println(",\"stable_views\":true,\"corrupt_cache_releases_lock\":true}"); return 0;
}

unsafe bool sh39_content_gate_cache(ref Sh39ContentGate gate) {
    DBuffer image = d_buffer_create(33554432); bool size = sh39_content_gate_read(gate.compiler, 33554432, image) && sh39_content_gate_pe(image);
    d_buffer_destroy(image); sh39_content_gate_assert(gate, size, "complete compiler PE within independent 32 MiB verifier read cap"); if !size { return false; }
    text source = sh39_resources_join(gate.output, "probe-source");
    bool prepared = sh39_content_gate_probe_project(gate, true, source);
    sh39_content_gate_assert(gate, prepared, "frozen complete cache fixture and every resource source"); if !prepared { return false; }
    text project = sh39_resources_join(source, "openc.project.json"); text dll = sh39_resources_join(gate.output, "cache.dll"); text exe = sh39_resources_join(gate.output, "cache.exe"); text coff = sh39_resources_join(gate.output, "coff-linked.exe");
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " artifact");
    sh39_content_gate_named(command, "--project=", project); d_put(command, " --kind=dll"); sh39_content_gate_named(command, "--output=", dll); d_put(command, " --dll-name=cache.dll");
    bool built = sh39_content_gate_execute(gate, command, gate.output, 0, "");
    command.length = 0; native_put_quoted(command, gate.compiler); d_put(command, " build"); sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", exe); d_put(command, " --no-cache");
    built = sh39_content_gate_execute(gate, command, gate.output, 0, "") && built;
    command.length = 0; native_put_quoted(command, process.executable_path()); d_put(command, " tool content-cache-worker"); sh39_content_gate_argument(command, dll);
    bool raced = built && sh39_content_gate_execute(gate, command, gate.output, 0, "\"stable_views\":true,\"corrupt_cache_releases_lock\":true");
    command.length = 0; native_put_quoted(command, gate.compiler); d_put(command, " artifact"); sh39_content_gate_named(command, "--project=", project);
    d_put(command, " --kind=module-coff-set"); sh39_content_gate_named(command, "--output=", sh39_resources_join(gate.output, "cache-modules")); sh39_content_gate_named(command, "--linked-exe=", coff);
    bool linked = sh39_content_gate_execute(gate, command, gate.output, 0, "");
    text foreign = sh39_resources_join(gate.output, "copied-alone"); status created = sh28_template_create_directory(foreign);
    bool copied = created.ok && sh39_content_gate_copy(exe, sh39_resources_join(foreign, "pe.exe")) && sh39_content_gate_copy(coff, sh39_resources_join(foreign, "coff.exe"));
    sh39_content_gate_assert(gate, copied, "PE and restricted module-COFF images copied without runtime or compiler");
    command.length = 0; native_put_quoted(command, sh39_resources_join(foreign, "pe.exe")); bool ran_pe = copied && sh39_content_gate_execute(gate, command, foreign, 0, "SH28-CACHE PASS");
    command.length = 0; native_put_quoted(command, sh39_resources_join(foreign, "coff.exe")); bool ran_coff = copied && sh39_content_gate_execute(gate, command, foreign, 0, "SH28-CACHE PASS");
    bool only = sh39_content_gate_only(foreign, "coff.exe\npe.exe\n"); sh39_content_gate_assert(gate, only, "only PE/COFF executable files in foreign directory");
    d_buffer_destroy(command); return built && raced && linked && ran_pe && ran_coff && only;
}
