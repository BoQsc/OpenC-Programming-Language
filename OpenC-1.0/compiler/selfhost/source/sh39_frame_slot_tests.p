import system.memory;
import system.io;
import system.process;
import system.text;

unsafe void sh39_frame_slot_instruction(ref X64Code code, usize kind, usize base, usize offset) {
    if kind == 0 { x64_mov_r64_memory(code, 10, base, offset); }
    else if kind == 1 { x64_mov_memory_r64(code, base, offset, 11); }
    else if kind == 2 {
        x64_emit_rex(code, true, 10, 0, base); x64_emit_u8(code, 141); x64_emit_memory_modrm(code, 10, base, offset);
    } else { x64_movdqu_xmm_memory(code, 5, base, offset); }
}

unsafe bool sh39_frame_slot_contract() {
    usize[16] offsets = {0, 127, 128, 255, 1535, 1536, 1663, 1664, 1665, 1791, 1792, 4096, 8191, 8192, 8193, 2147483647};
    usize[3] bases = {4, 5, 12}; usize index = 0;
    while index < 192 {
        usize original_base = bases[index / 64]; usize kind = index / 16 % 4; usize original_offset = offsets[index % 16];
        usize expected_base = original_base; usize expected_offset = original_offset;
        if original_base == 4 && original_offset >= 1664 && original_offset < 8192 { expected_base = 5; expected_offset = original_offset - 1664; }
        bool negative = original_base == 4 && original_offset >= 128 && original_offset < 1664;
        usize magnitude = 0;
        if negative { expected_base = 5; magnitude = 1664 - original_offset; expected_offset = 128; if magnitude <= 128 { expected_offset = 1; } }
        X64Code actual = x64_code_create(128, 1); X64Code expected = x64_code_create(128, 1); actual.frame_slot_limit = 8192;
        sh39_frame_slot_instruction(actual, kind, original_base, original_offset); sh39_frame_slot_instruction(expected, kind, expected_base, expected_offset);
        if negative {
            usize width = 4; if magnitude <= 128 { width = 1; }
            usize encoded = 4294967296 - magnitude; usize cursor = 0;
            while cursor < width { *(expected.bytes.data + expected.bytes.length - width + cursor) = cast(byte, (encoded >> (cursor * 8)) & 255); cursor = cursor + 1; }
        }
        bool valid = actual.ok && expected.ok && actual.relocations.length == 0 && expected.relocations.length == 0 && sh39_library_same(actual.bytes, expected.bytes);
        x64_code_destroy(actual); x64_code_destroy(expected); if !valid { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_console_runtime_contract() {
    NativeFunction runtime = sh28_console_runtime(); bool valid = sh28_console_runtime_valid(runtime);
    usize length = runtime.code.bytes.length;
    valid = valid && length <= sh28_console_code_limit() && coff_link_helper_extent(32, 32 + length, 32 + length, 0, 8);
    runtime.code.bytes.length = sh28_console_code_limit() + 1; valid = valid && !sh28_console_runtime_valid(runtime); runtime.code.bytes.length = length;
    runtime.frame_size = 1033; valid = valid && !sh28_console_runtime_valid(runtime); runtime.frame_size = 1032;
    usize constants = runtime.constants.length; runtime.constants.length = 2049; valid = valid && !sh28_console_runtime_valid(runtime); runtime.constants.length = constants;
    usize relocations = runtime.code.relocations.length; runtime.code.relocations.length = 257; valid = valid && !sh28_console_runtime_valid(runtime); runtime.code.relocations.length = relocations;
    valid = valid && sh28_console_runtime_valid(runtime); sh28_console_runtime_destroy(runtime);
    return valid && coff_link_helper_extent(32, 8224, 8224, 0, 8) && !coff_link_helper_extent(32, 8225, 8225, 0, 8) &&
        !coff_link_helper_extent(31, 40, 40, 0, 8) && !coff_link_helper_extent(32, 39, 40, 0, 8) &&
        !coff_link_helper_extent(32, 41, 40, 0, 8) && !coff_link_helper_extent(32, 40, 40, 1, 8) && !coff_link_helper_extent(32, 40, 40, 0, 7);
}

unsafe bool sh39_scalar_forward_case(bool based, usize slot, usize mutation) {
    ptr byte state = memory.alloc(size_of(IrContext) + size_of(NativeFunction)); if state == null { return false; } scope memory.free(state);
    usize cursor = 0; while cursor < size_of(IrContext) + size_of(NativeFunction) { *(state + cursor) = cast(byte, 0); cursor = cursor + 1; }
    ref IrContext context = *reinterpret(ptr IrContext, state); ref NativeFunction function = *reinterpret(ptr NativeFunction, state + size_of(IrContext));
    context.instruction_data = memory.alloc(record_stride()); scope memory.free(context.instruction_data); context.instructions.length = 1; context.next_value = 3;
    cursor = 0; while cursor < record_stride() { *(context.instruction_data + cursor) = cast(byte, 0); cursor = cursor + 1; }
    write_record_field(context.instruction_data, 0, 1, 1); write_record_field(context.instruction_data, 0, 2, ir_op_binary());
    function.code = x64_code_create(128, 1); function.first_value = 1; function.based_frame = based;
    function.value_slots = memory.alloc(16); scope memory.free(function.value_slots); write_usize(function.value_slots, 0, slot); write_usize(function.value_slots, 8, slot + 8);
    usize reg = 0; if mutation == 7 { reg = 10; }
    usize start = function.code.bytes.length; native_store(function, 1, reg); usize store_end = function.code.bytes.length;
    if mutation == 1 { x64_nop(function.code); }
    if mutation == 2 { write_record_field(context.instruction_data, 0, 2, ir_op_nop()); }
    if mutation == 3 { write_record_field(context.instruction_data, 0, 1, 2); }
    if mutation == 4 { start = store_end; }
    native_forward_scalar_store(context, function, 0, start);
    if mutation == 5 { function.forwarded_end = 0; }
    usize before = function.code.bytes.length; usize destination = reg; if mutation == 6 { destination = 11; }
    native_load(function, 1, destination); usize emitted = function.code.bytes.length - before;
    bool forwards = mutation == 0 || mutation == 6 || mutation == 7; bool valid = function.code.ok && store_end > start;
    if mutation == 4 { valid = function.code.ok && store_end == start; }
    if forwards { usize expected = 0; if destination != reg { expected = 3; } valid = valid && emitted == expected; }
    else { valid = valid && emitted >= 4; }
    x64_code_destroy(function.code); return valid;
}

unsafe bool sh39_scalar_forward_contract() {
    usize[6] slots = {40, 128, 1536, 1536, 1664, 8192}; usize index = 0;
    while index < 48 { if !sh39_scalar_forward_case(index / 8 >= 3, slots[index / 8], index % 8) { return false; } index = index + 1; }
    return true;
}

unsafe void sh39_platform_call_emit(ptr byte code, ref usize length, usize value) {
    *(code + length) = cast_unchecked(byte, cast(u8, value)); length = length + 1;
}

unsafe void sh39_platform_call_release(ptr byte owner) {
    usize address = memory.load_usize(owner);
    if address == 0 { return; }
    usize[3] arguments = {address, 0, 32768}; usize returned = 0;
    sh39_host_call("VirtualFree", reinterpret(ptr byte, &arguments), 3, returned);
}

unsafe i32 sh39_platform_call_run(text mode) {
    usize[4] allocate = {0, 4096, 12288, 4}; usize address = 0;
    status allocated = sh39_host_call("VirtualAlloc", reinterpret(ptr byte, &allocate), 4, address);
    if !allocated.ok || address == 0 { return 1; }
    ptr byte address_owner = reinterpret(ptr byte, &address); scope sh39_platform_call_release(address_owner);
    ptr byte code = sh28_platform_pointer(address); usize length = 0;
    sh39_platform_call_emit(code, length, 72); sh39_platform_call_emit(code, length, 49); sh39_platform_call_emit(code, length, 192);
    usize index = 0;
    while index < 16 {
        sh39_platform_call_emit(code, length, 72); sh39_platform_call_emit(code, length, 107); sh39_platform_call_emit(code, length, 192); sh39_platform_call_emit(code, length, 3);
        if index < 4 {
            usize prefix = 72; usize operand = 200;
            if index == 1 { operand = 208; }
            if index == 2 { prefix = 76; operand = 192; }
            if index == 3 { prefix = 76; operand = 200; }
            sh39_platform_call_emit(code, length, prefix); sh39_platform_call_emit(code, length, 1); sh39_platform_call_emit(code, length, operand);
        } else {
            usize offset = 40 + (index - 4) * 8;
            sh39_platform_call_emit(code, length, 72); sh39_platform_call_emit(code, length, 3);
            if offset <= 127 {
                sh39_platform_call_emit(code, length, 68); sh39_platform_call_emit(code, length, 36); sh39_platform_call_emit(code, length, offset);
            } else {
                sh39_platform_call_emit(code, length, 132); sh39_platform_call_emit(code, length, 36); sh39_platform_call_emit(code, length, offset);
                sh39_platform_call_emit(code, length, 0); sh39_platform_call_emit(code, length, 0); sh39_platform_call_emit(code, length, 0);
            }
        }
        index = index + 1;
    }
    sh39_platform_call_emit(code, length, 195);
    usize protection = 0; usize returned = 0;
    usize[4] protect = {address, 4096, 32, sh28_address(reinterpret(ptr byte, &protection))};
    status protected = sh39_host_call("VirtualProtect", reinterpret(ptr byte, &protect), 4, returned);
    if !protected.ok || returned == 0 { return 1; }
    usize[3] flush = {~cast(usize, 0), address, length};
    status flushed = sh39_host_call("FlushInstructionCache", reinterpret(ptr byte, &flush), 3, returned);
    if !flushed.ok || returned == 0 { return 1; }
    usize[16] arguments = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16};
    if mode == "null" { sh28_platform_call(0, null, 0); return 0; }
    if mode == "overflow" { sh28_platform_call(address, reinterpret(ptr byte, &arguments), 17); return 0; }
    if mode != "" { return 64; }
    usize[17] observed = {
        sh28_platform_call(address, null, 0),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 1),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 2),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 3),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 4),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 5),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 6),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 7),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 8),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 9),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 10),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 11),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 12),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 13),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 14),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 15),
        sh28_platform_call(address, reinterpret(ptr byte, &arguments), 16)
    };
    usize count = 0;
    while count <= 16 {
        usize expected = 0; index = 0;
        while index < 16 { expected = expected * 3; if index < count { expected = expected + arguments[index]; } index = index + 1; }
        usize dynamic = sh28_platform_call(address, reinterpret(ptr byte, &arguments), count);
        if observed[count] != expected || dynamic != expected {
            io.print("bridge mismatch count="); io.print(count); io.print(" expected="); io.print(expected);
            io.print(" static="); io.print(observed[count]); io.print(" dynamic="); io.println(dynamic); return 1;
        }
        count = count + 1;
    }
    return 0;
}

unsafe bool sh39_platform_call_contract() {
    if sh39_platform_call_run("") != 0 { return false; }
    text directory = process.current_directory(); scope sh28_platform_release_text(directory);
    text[2] modes = {"null", "overflow"}; usize index = 0;
    while index < 2 {
        DBuffer command = d_buffer_create(32768); sh39_host_quote(command, process.executable_path());
        d_put(command, " tool platform-call-check "); d_put(command, modes[index]);
        Sh39Capture captured = sh39_capture_create(4096);
        bool ran = command.ok && sh39_process_capture(d_buffer_text(command), directory, "", 10000, captured);
        bool valid = ran && sh39_compiler_capture_valid(captured) && captured.exit_code == 70 &&
            captured.output.length == 0 && d_buffer_text(captured.errors) == "OpenC checked failure\n";
        sh39_capture_destroy_owner(reinterpret(ptr byte, &captured)); d_buffer_destroy(command);
        if !valid { return false; } index = index + 1;
    }
    return true;
}

