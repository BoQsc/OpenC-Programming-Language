import system.io;
import system.memory;
import system.process;
import system.text;

text sh39_cc_context_source() {
    return "unsafe bool cli_cache_sha256_runtime(ptr byte data, usize length, ptr byte digest) { return false; }\nexport unsafe i32 hash_bytes(ptr byte data, usize length, ptr byte digest) { if cli_cache_sha256_runtime(data,length,digest) { return 1; } return 0; }\ni32 main(){return 0;}\n";
}

text sh39_cc_context_thread_source() {
    return "import hash_context;\nunsafe usize sh28_platform_call(usize function,ptr byte arguments,usize count){return 0;}\nunsafe ptr byte sh28_platform_pointer(usize value){return null;}\nexport unsafe u32 context_thread(ptr byte task) {\nusize[2] arguments={*reinterpret(ptr usize,task),0};\nif sh28_platform_call(*reinterpret(ptr usize,task+48),reinterpret(ptr byte,&arguments),1) == 0 { return 1; }\narguments[0]=*reinterpret(ptr usize,task+8);arguments[1]=15000;\nif sh28_platform_call(*reinterpret(ptr usize,task+56),reinterpret(ptr byte,&arguments),2) != 0 { return 2; }\nptr byte payload=sh28_platform_pointer(*reinterpret(ptr usize,task+16));\nptr byte expected=sh28_platform_pointer(*reinterpret(ptr usize,task+24));\nusize[10] lengths={0,1,55,56,63,64,65,4095,4096,65536};\nusize[4] digest={0,0,0,0};usize repeat=0;\nwhile repeat<8 { usize selected=0;while selected<10 {\nif hash_context.hash_bytes(payload,lengths[selected],reinterpret(ptr byte,&digest)) != 1 { return 3; }\nusize octet=0;while octet<32 { byte actual=*(reinterpret(ptr byte,&digest)+octet);usize expected_offset=selected*32+octet;byte wanted=*(expected+expected_offset);if actual != wanted { return 4; } octet=octet+1; }\n*reinterpret(ptr usize,task+32)=*reinterpret(ptr usize,task+32)+1;selected=selected+1; }repeat=repeat+1; }return 0; }\n";
}

unsafe i32 sh39_compiler_cache_context_worker(text dll) {
    DBuffer identity = d_buffer_create(65); bool accepted_image = sh39_cc_image_hash(dll, identity); d_buffer_destroy(identity); if !accepted_image { return 1; }
    usize library; status loaded = sh28_platform_library_open(dll, out library); if !loaded.ok { return 1; }
    scope sh28_platform_library_close(library);
    usize entry = sh39_content_gate_export(library, "context_thread");
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { return 1; }
    scope sh28_platform_library_close(kernel);
    usize create_event = sh39_content_gate_export(kernel, "CreateEventW"); usize set_event = sh39_content_gate_export(kernel, "SetEvent");
    usize create_thread = sh39_content_gate_export(kernel, "CreateThread"); usize wait_all = sh39_content_gate_export(kernel, "WaitForMultipleObjects");
    usize wait_single = sh39_content_gate_export(kernel, "WaitForSingleObject");
    usize thread_exit = sh39_content_gate_export(kernel, "GetExitCodeThread");
    if entry == 0 || create_event == 0 || set_event == 0 || create_thread == 0 || wait_all == 0 || wait_single == 0 || thread_exit == 0 { return 1; }
    ptr byte tasks = memory.alloc(16 * 64); ptr byte payloads = memory.alloc(16 * 65536); ptr byte digests = memory.alloc(16 * 320);
    ptr byte ready_events = memory.alloc(128); ptr byte threads = memory.alloc(128);
    if tasks == null || payloads == null || digests == null || ready_events == null || threads == null {
        memory.free(tasks); memory.free(payloads); memory.free(digests); memory.free(ready_events); memory.free(threads); return 1;
    }
    scope memory.free(tasks); scope memory.free(payloads); scope memory.free(digests); scope memory.free(ready_events); scope memory.free(threads);
    usize start = sh39_content_gate_call(create_event, 4, 0, 1, 0, 0, 0, 0); if start == 0 { return 1; }
    usize[10] lengths = {0,1,55,56,63,64,65,4095,4096,65536};
    usize ordinal = 0;
    while ordinal < 16 {
        ptr byte payload = payloads + ordinal * 65536; usize offset = 0;
        while offset < 65536 { *(payload + offset) = cast(byte, cast(u8, (offset * 29 + ordinal) & 255)); offset = offset + 1; }
        usize selected = 0;
        while selected < 10 {
            DBuffer expected = d_buffer_create(65); winmd_sha256_hex(payload, lengths[selected], expected);
            if !expected.ok || expected.length != 64 { sh39_content_gate_abort(kernel); return 1; }
            offset = 0;
            while offset < 32 {
                usize value = lsp_hex_value(byte_at_or_zero(d_buffer_text(expected), offset * 2)) * 16 + lsp_hex_value(byte_at_or_zero(d_buffer_text(expected), offset * 2 + 1));
                *(digests + ordinal * 320 + selected * 32 + offset) = cast(byte, cast(u8, value)); offset = offset + 1;
            }
            d_buffer_destroy(expected); selected = selected + 1;
        }
        usize event = sh39_content_gate_call(create_event, 4, 0, 1, 0, 0, 0, 0); if event == 0 { sh39_content_gate_abort(kernel); return 1; }
        write_usize(ready_events, ordinal * 8, event);
        ptr byte task = tasks + ordinal * 64;
        write_usize(task, 0, event); write_usize(task, 8, start); write_usize(task, 16, sh28_platform_word(payload));
        write_usize(task, 24, sh28_platform_word(digests + ordinal * 320)); write_usize(task, 32, 0);
        write_usize(task, 48, set_event); write_usize(task, 56, wait_single);
        usize thread = sh39_content_gate_call(create_thread, 6, 0, 0, entry, sh28_platform_word(task), 0, 0);
        if thread == 0 { sh39_content_gate_abort(kernel); return 1; }
        write_usize(threads, ordinal * 8, thread); ordinal = ordinal + 1;
    }
    if sh39_content_gate_call(wait_all, 4, 16, sh28_platform_word(ready_events), 1, 15000, 0, 0) != 0 ||
        sh39_content_gate_call(set_event, 1, start, 0, 0, 0, 0, 0) == 0 ||
        sh39_content_gate_call(wait_all, 4, 16, sh28_platform_word(threads), 1, 40000, 0, 0) != 0 {
        sh39_content_gate_abort(kernel); return 1;
    }
    bool passed = true; usize hashes = 0; ordinal = 0;
    while ordinal < 16 {
        u32 code = 1;
        bool observed = sh39_content_gate_call(thread_exit, 2, read_usize(threads, ordinal * 8), sh28_platform_word(reinterpret(ptr byte, &code)), 0, 0, 0, 0) != 0;
        usize calls = read_usize(tasks + ordinal * 64, 32); passed = passed && observed && code == 0 && calls == 80; hashes = hashes + calls;
        bool thread_closed = sh39_capture_close(read_usize(threads, ordinal * 8)) != 0;
        bool event_closed = sh39_capture_close(read_usize(ready_events, ordinal * 8)) != 0;
        passed = passed && thread_closed && event_closed; ordinal = ordinal + 1;
    }
    bool start_closed = sh39_capture_close(start) != 0;
    if !passed || hashes != 1280 || !start_closed { return 1; }
    io.println("{\"passed\":true,\"threads\":16,\"hashes\":1280,\"oracle\":\"OpenC-SHA256-compression\",\"owned_handles_closed\":33}"); return 0;
}

unsafe bool sh39_cc_hash_context(ref Sh39ContentGate gate) {
    text project = sh39_resources_join(gate.output, "context.project.json"); text library = sh39_resources_join(gate.output, "hash1.dll");
    DBuffer fixture = d_buffer_create(65536); DBuffer callback_fixture = d_buffer_create(65536);
    bool prepared = sh39_content_gate_read(sh39_resources_join(gate.root, "tests/sh39/compiler-cache/hash-context.p"), 65536, fixture) && d_buffer_text(fixture) == sh39_cc_context_source() &&
        sh39_content_gate_read(sh39_resources_join(gate.root, "tests/sh39/compiler-cache/hash-context-thread.p"), 65536, callback_fixture) && d_buffer_text(callback_fixture) == sh39_cc_context_thread_source() &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "context.p"), sh39_cc_context_source()) &&
        sh39_content_gate_write(sh39_resources_join(gate.output, "context-thread.p"), sh39_cc_context_thread_source()) &&
        sh39_content_gate_write(project, "{\"name\":\"hash-context\",\"version\":\"1.0.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":{\"hash_context\":[\"context.p\"],\"openc.selfhost.main\":[\"context-thread.p\"]}}\n");
    d_buffer_destroy(fixture); d_buffer_destroy(callback_fixture); sh39_content_gate_assert(gate, prepared, "maintained native SHA race fixtures equal embedded producers exactly; original hash probe module preserved");
    DBuffer command = d_buffer_create(65536); native_put_quoted(command, gate.compiler); d_put(command, " artifact --kind=dll --dll-name=hash.dll --source-chunks=1");
    sh39_content_gate_named(command, "--project=", project); sh39_content_gate_named(command, "--output=", library);
    bool valid = prepared && sh39_cc_execute(gate, command, 0, 120000, "", false); DBuffer before = d_buffer_create(65); valid = valid && sh39_cc_image_hash(library, before);
    usize repeat = 0;
    while valid && repeat < 3 {
        command.length = 0; native_put_quoted(command, process.executable_path()); d_put(command, " tool compiler-cache-context-worker"); sh39_content_gate_argument(command, library);
        DBuffer stdout = d_buffer_create(1048576); DBuffer stderr = d_buffer_create(1048576);
        bool ran = sh39_cc_run(gate, command, 0, 120000, 268435456, stdout, stderr); text result = d_buffer_text(stdout);
        valid = ran && stderr.length == 0 && sh39_json_valid(result) && sh39_json_field(result, "passed") == "true" &&
            sh39_json_field(result, "threads") == "16" && sh39_json_field(result, "hashes") == "1280" && sh39_json_field(result, "owned_handles_closed") == "33";
        sh39_content_gate_assert(gate, valid, "fresh native DLL resolver first-use race: sixteen barrier-synchronized threads, 1280 exact independent OpenC SHA256 comparisons and all 33 owned handles closed");
        d_buffer_destroy(stdout); d_buffer_destroy(stderr); repeat = repeat + 1;
    }
    DBuffer after = d_buffer_create(65); bool unchanged = sh39_cc_hash(library, 33554432, after) && sh39_cc_same(before, after);
    sh39_content_gate_assert(gate, valid && repeat == 3 && unchanged, "all three fresh-process SHA resolver races completed with unchanged accepted DLL");
    d_buffer_destroy(command); d_buffer_destroy(before); d_buffer_destroy(after); return valid && repeat == 3 && unchanged;
}
