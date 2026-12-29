import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize sh39_library_find_bytes(ptr byte source, usize length, ref DBuffer wanted) {
    if wanted.length > length || wanted.length == 0 { return length; } usize offset = 0;
    while offset <= length - wanted.length { usize index = 0; while index < wanted.length && *(source + offset + index) == *(wanted.data + index) { index = index + 1; } if index == wanted.length { return offset; } offset = offset + 1; } return length;
}

unsafe void sh39_library_u64(ref DBuffer target, usize value) {
    usize index = 0; while index < 8 { d_put_byte(target, cast(u8, (value >> (index * 8)) & 255)); index = index + 1; }
}

unsafe void sh39_library_virtual_release(usize address) {
    if address == 0 { return; } usize returned = 0; usize[3] arguments = {address, 0, 32768}; sh39_host_call("VirtualFree", reinterpret(ptr byte, &arguments), 3, returned);
}

unsafe usize sh39_library_executable(ref DBuffer code) {
    usize address = 0; usize[4] arguments = {0, code.length, 12288, 4}; status allocated = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &arguments), 4, address);
    if !allocated.ok || address == 0 { return 0; } ptr byte data = sh28_platform_pointer(address); usize index = 0;
    while index < code.length { *(data + index) = *(code.data + index); index = index + 1; }
    usize old = 0; usize returned = 0; arguments[0] = address; arguments[1] = code.length; arguments[2] = 32; arguments[3] = sh28_platform_word(reinterpret(ptr byte, &old));
    status protected = sh39_host_call("VirtualProtect", reinterpret(ptr byte, &arguments), 4, returned);
    if !protected.ok || returned == 0 { sh39_library_virtual_release(address); return 0; }
    arguments[0] = ~cast(usize, 0); arguments[1] = address; arguments[2] = code.length;
    status flushed = sh39_host_call("FlushInstructionCache", reinterpret(ptr byte, &arguments), 3, returned);
    if !flushed.ok || returned == 0 { sh39_library_virtual_release(address); return 0; } return address;
}

unsafe bool sh39_library_abi_case(ref DBuffer sequence, usize size, bool simd) {
    DBuffer callee = d_buffer_create(sequence.length + 32);
    sh39_library_unhex("488da424f8f9ffff", callee); d_put_raw(callee, sequence.data, sequence.length); sh39_library_unhex("488da42408060000c3", callee);
    usize target = sh39_library_executable(callee); d_buffer_destroy(callee); if target == 0 { return false; } scope sh39_library_virtual_release(target);
    usize saved_rdi = (cast(usize, 4275878552) << 32) | cast(usize, 1985229328);
    usize saved_r9 = (cast(usize, 2882400001) << 32) | cast(usize, 591751049);
    DBuffer caller = d_buffer_create(256);
    sh39_library_unhex("4883ec58488974242048897c24284989ca4989d348be", caller); sh39_library_u64(caller, 1311768467463790320);
    sh39_library_unhex("48bf", caller); sh39_library_u64(caller, saved_rdi);
    sh39_library_unhex("48b9", caller); sh39_library_u64(caller, 3771334343958392850);
    sh39_library_unhex("66490f6ec14839c0f99c5849890048b8", caller); sh39_library_u64(caller, target);
    sh39_library_unhex("ffd04989480849897010498978184d8950204d895828498940309c58498940384989504066410fd640484d894850488b742420488b7c24284883c458c3", caller);
    usize function = sh39_library_executable(caller); d_buffer_destroy(caller); if function == 0 { return false; } scope sh39_library_virtual_release(function);
    i32[8] shifts = {0, 1, -1, 7, -7, 15, -15, cast(i32, size + 17)}; usize trial = 0;
    while trial < 8 {
        usize source_offset = size + 35; usize destination_offset = source_offset;
        if shifts[trial] < 0 { destination_offset = source_offset - cast(usize, -shifts[trial]); } else { destination_offset = source_offset + cast(usize, shifts[trial]); }
        usize length = source_offset; if destination_offset > length { length = destination_offset; } length = length + size + 37;
        ptr byte actual = memory.alloc(length); ptr byte expected = memory.alloc(length); ptr byte snapshot = memory.alloc(16); ptr byte state = memory.alloc(88);
        if actual == null || expected == null || snapshot == null || state == null { memory.free(actual); memory.free(expected); memory.free(snapshot); memory.free(state); return false; }
        usize index = 0; while index < length { *(actual + index) = cast(byte, cast(u8, (index * 37 + 19) % 256)); *(expected + index) = *(actual + index); index = index + 1; }
        index = 0; while index < 88 { *(state + index) = cast(byte, 0); index = index + 1; }
        usize offset = 0; usize payload = target; usize width = 8; if simd { width = 16; }
        while offset + width <= size {
            index = 0; while index < width { *(snapshot + index) = *(expected + source_offset + offset + index); index = index + 1; }
            if width == 8 { payload = memory.load_usize(snapshot); }
            index = 0; while index < width { *(expected + destination_offset + offset + index) = *(snapshot + index); index = index + 1; } offset = offset + width;
        }
        if simd && offset + 8 <= size {
            index = 0; while index < 8 { *(snapshot + index) = *(expected + source_offset + offset + index); index = index + 1; }
            payload = memory.load_usize(snapshot); index = 0; while index < 8 { *(expected + destination_offset + offset + index) = *(snapshot + index); index = index + 1; } offset = offset + 8;
        }
        while offset < size { payload = cast(usize, cast(u8, *(expected + source_offset + offset))); *(expected + destination_offset + offset) = cast(byte, cast(u8, payload)); offset = offset + 1; }
        usize destination = sh28_platform_word(actual + destination_offset); usize source = sh28_platform_word(actual + source_offset);
        usize[4] arguments = {destination, source, sh28_platform_word(state), saved_r9}; sh28_platform_call(function, reinterpret(ptr byte, &arguments), 4);
        bool okay = memory.load_usize(state) == memory.load_usize(state + 56) && memory.load_usize(state + 8) == 3771334343958392850 &&
            memory.load_usize(state + 16) == 1311768467463790320 && memory.load_usize(state + 24) == saved_rdi &&
            memory.load_usize(state + 32) == destination && memory.load_usize(state + 40) == source && memory.load_usize(state + 48) == payload &&
            memory.load_usize(state + 64) == source && memory.load_usize(state + 72) == saved_r9 && memory.load_usize(state + 80) == saved_r9;
        index = 0; while okay && index < length { if *(actual + index) != *(expected + index) { okay = false; } index = index + 1; }
        memory.free(actual); memory.free(expected); memory.free(snapshot); memory.free(state); if !okay { return false; }
        io.print("copy-size="); io.print(size); io.print(" shift="); io.print(shifts[trial]); io.println(""); trial = trial + 1;
    }
    return true;
}

unsafe bool sh39_library_abi_core(text image_path) {
    DBuffer image = sh39_library_read(image_path, 20971520); ptr byte owner = reinterpret(ptr byte, &image); scope d_buffer_destroy_owner(owner);
    if !image.ok || image.length < 64 { return false; } usize signature = sh39_host_number(image.data, 60, 4);
    if signature > image.length || image.length - signature < 24 { return false; }
    usize sections = sh39_host_number(image.data, signature + 6, 2); usize table = signature + 24 + sh39_host_number(image.data, signature + 20, 2);
    if sections == 0 || sections > 96 || table > image.length || sections * 40 > image.length - table { return false; }
    usize text_offset = 0; usize text_length = 0; usize section = 0;
    while section < sections {
        usize record = table + section * 40;
        if sh39_host_number(image.data, record, 4) == 2019914798 && *(image.data + record + 4) == cast(byte, 116) {
            text_length = sh39_host_number(image.data, record + 8, 4); text_offset = sh39_host_number(image.data, record + 20, 4);
        }
        section = section + 1;
    }
    if text_offset == 0 || text_offset > image.length || text_length > image.length - text_offset { return false; }
    usize index = 0;
    while index < 8 {
        usize size = sh39_library_copy_size(index); DBuffer sequence = d_buffer_create(4096);
        bool simd = true; sh39_library_unhex(sh39_library_copy_hex(index, true), sequence);
        if sh39_library_find_bytes(image.data + text_offset, text_length, sequence) == text_length {
            sequence.length = 0; simd = false; sh39_library_unhex(sh39_library_copy_hex(index, false), sequence);
            if sh39_library_find_bytes(image.data + text_offset, text_length, sequence) == text_length { d_buffer_destroy(sequence); return false; }
        }
        bool passed = sh39_library_abi_case(sequence, size, simd); d_buffer_destroy(sequence); if !passed { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_library_abi(text compiler, text root, text output, text image, ref DBuffer report) {
    text directory = sh39_library_join(output, "abi-probe"); bool okay = true;
    if sh39_library_attributes(sh39_library_join(directory, "program.exe")) == 4294967295 {
        okay = sh39_library_mkdir(directory); DBuffer source = d_buffer_create(512);
        d_put(source, "import system.io; import system.process; unsafe i32 main() { if process.argument_count()!=1 {return 64;} if !sh39_library_abi_core(process.argument(0)) {return 1;} io.println(\"copy-abi-64-ok\"); return 0; }");
        okay = sh39_library_internal_project(root, directory, source, report) && okay; d_buffer_destroy(source);
        d_put(report, ",\"abi_probe_build\":{"); if okay { okay = sh39_library_build(compiler, root, directory, false, report); } d_put(report, "}");
    }
    DBuffer digest = d_buffer_create(65); okay = cli_workflow_sha256(image, digest) && okay;
    DBuffer command = d_buffer_create(32768); sh39_host_quote(command, sh39_library_join(directory, "program.exe")); sh39_library_arg(command, image);
    Sh39Capture captured = sh39_capture_create(1048576); ptr byte capture_owner = reinterpret(ptr byte, &captured); scope sh39_capture_destroy_owner(capture_owner);
    bool ran = okay && command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 120000, captured);
    DBuffer expected = d_buffer_create(8192); usize index = 0;
    while index < 8 {
        usize size = sh39_library_copy_size(index); i32[8] shifts = {0, 1, -1, 7, -7, 15, -15, cast(i32, size + 17)}; usize trial = 0;
        while trial < 8 { d_put(expected, "copy-size="); d_put_usize(expected, size); d_put(expected, " shift="); if shifts[trial] < 0 { d_put(expected, "-"); d_put_usize(expected, cast(usize, -shifts[trial])); } else { d_put_usize(expected, cast(usize, shifts[trial])); } d_put_byte(expected, 10); trial = trial + 1; } index = index + 1;
    }
    d_put(expected, "copy-abi-64-ok\n");
    okay = ran && sh39_library_capture_ok(captured, 67108864, 1048576) && captured.exit_code == 0 && captured.errors.length == 0 && sh39_library_same(captured.output, expected) && sh39_library_hash(image, d_buffer_text(digest)) && okay;
    d_put(report, ",\"abi_cases_required\":64,\"actual_emitted_copy_probe\":"); sh39_library_capture_json(report, captured);
    d_buffer_destroy(command); d_buffer_destroy(expected); d_buffer_destroy(digest); return okay;
}
