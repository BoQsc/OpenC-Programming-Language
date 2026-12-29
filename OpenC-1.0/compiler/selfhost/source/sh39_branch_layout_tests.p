import system.io;
import system.memory;
import system.text;

unsafe bool sh39_branch_layout_case(usize distance, bool backward, usize condition, usize mutation) {
    ptr byte state_bytes = memory.alloc(size_of(IrContext) + size_of(NativeFunction));
    if state_bytes == null { return false; } scope memory.free(state_bytes);
    usize cursor = 0;
    while cursor < size_of(IrContext) + size_of(NativeFunction) { *(state_bytes + cursor) = cast(byte, 0); cursor = cursor + 1; }
    ref IrContext context = *reinterpret(ptr IrContext, state_bytes);
    ref NativeFunction function = *reinterpret(ptr NativeFunction, state_bytes + size_of(IrContext));
    context.blocks.length = 1;
    function.code = x64_code_create(1024, 4);
    function.blocks = memory.alloc(16); scope memory.free(function.blocks);
    function.branch_patches = memory.alloc(4 * record_stride()); scope memory.free(function.branch_patches);
    function.short_patches = memory.alloc(16); scope memory.free(function.short_patches);
    usize prefix = 2; if condition == 16 { prefix = 1; }
    usize target = 0;
    if backward { while function.code.bytes.length < distance { x64_nop(function.code); } }
    native_branch(function, 0, condition);
    if !backward {
        cursor = 0; while cursor < distance { x64_nop(function.code); cursor = cursor + 1; }
        target = function.code.bytes.length;
    }
    write_usize(function.blocks, 0, target);
    usize initial_patch = read_record_field(function.branch_patches, 0, 0);
    i64 initial_delta = cast(i64, target) - cast(i64, initial_patch + 4);
    x64_patch_u32(function.code, initial_patch, cast(u32, reinterpret(u64, initial_delta) & 4294967295));
    x64_ret(function.code); x64_call_symbol(function.code, 777, 0);
    usize relocation = read_record_field(function.code.relocation_data, 0, 0);
    usize marker = 1329812814; usize payload = target;
    if mutation == 5 { marker = 1329812815; payload = 2056 + cast(usize, 1536) * 4294967296; }
    x64_emit_u64(function.code, cast(u64, marker)); x64_emit_u64(function.code, cast(u64, payload));
    usize original_length = function.code.bytes.length;
    if mutation == 1 { write_record_field(function.branch_patches, 0, 1, 1); }
    if mutation == 2 { write_record_field(function.branch_patches, 0, 0, original_length); }
    if mutation == 3 { write_record_field(function.code.relocation_data, 0, 0, original_length); }
    if mutation == 4 { memory.store_usize(function.code.bytes.data + original_length - 8, original_length); }
    bool actual = native_branch_layout(context, function); bool valid = !actual;
    if mutation == 0 || mutation == 5 {
        bool short_branch = distance <= 127; if backward { short_branch = distance <= 126; }
        usize saving = 0; if short_branch { saving = prefix + 2; }
        usize start = 0; if backward { start = distance; }
        usize destination = target; if !backward { destination = destination - saving; }
        usize patch = start + prefix; if short_branch { patch = start + 1; }
        i64 delta = 0;
        if short_branch {
            u8 bits = byte_at_or_zero(d_buffer_text(function.code.bytes), patch);
            delta = cast(i64, bits); if bits > 127 { delta = delta - 256; }
        } else {
            u32 bits = cast(u32, native_read_u32(function.code.bytes, patch)); delta = cast(i64, reinterpret(i32, bits));
        }
        usize end = patch + 4; if short_branch { end = patch + 1; }
        usize expected_payload = destination; if mutation == 5 { expected_payload = payload; }
        valid = actual && function.code.bytes.length == original_length - saving && cast(i64, end) + delta == cast(i64, destination) &&
            read_usize(function.blocks, 0) == destination && read_record_field(function.code.relocation_data, 0, 0) == relocation - saving &&
            byte_at_or_zero(d_buffer_text(function.code.bytes), relocation - saving - 1) == 232 &&
            memory.load_usize(function.code.bytes.data + function.code.bytes.length - 16) == marker &&
            memory.load_usize(function.code.bytes.data + function.code.bytes.length - 8) == expected_payload;
        if short_branch {
            usize opcode = 112 + condition; if condition == 16 { opcode = 235; }
            valid = valid && byte_at_or_zero(d_buffer_text(function.code.bytes), start) == opcode;
        }
        if !valid {
            io.print("branch-layout actual="); io.print(actual); io.print(" length="); io.print(function.code.bytes.length); io.print(" expected-length="); io.print(original_length - saving);
            io.print(" target="); io.print(read_usize(function.blocks, 0)); io.print(" expected-target="); io.print(destination); io.print(" delta="); io.print(delta);
            io.print(" relocation="); io.print(read_record_field(function.code.relocation_data, 0, 0)); io.print(" expected-relocation="); io.print(relocation - saving);
            io.print(" footer="); io.println(memory.load_usize(function.code.bytes.data + function.code.bytes.length - 8));
        }
    }
    x64_code_destroy(function.code); return valid;
}

unsafe i32 sh39_branch_layout_check() {
    usize[6] distances = {0, 1, 126, 127, 128, 255}; usize index = 0;
    while index < 24 {
        usize condition = 5; if index % 2 == 1 { condition = 16; }
        bool valid = sh39_branch_layout_case(distances[index / 4], (index / 2) % 2 == 1, condition, 0);
        valid = sh39_branch_layout_case(distances[index / 4], (index / 2) % 2 == 1, condition, 5) && valid;
        if !valid { io.print("branch-layout case="); io.println(index); io.error("native branch boundary/relocation/footer contract failed\n"); return 1; }
        index = index + 1;
    }
    usize mutation = 1;
    while mutation <= 4 {
        if !sh39_branch_layout_case(1, false, 5, mutation) { io.error("native branch malformed-layout contract failed\n"); return 1; }
        mutation = mutation + 1;
    }
    if !sh39_diagnostic_sink_contract() { io.error("diagnostic count-only sink contract failed\n"); return 1; }
    if !sh39_lexer_storage_contract() { io.error("exact lexer storage contract failed\n"); return 1; }
    io.println("native-branch-layout-52-diagnostic-sink-2-lexer-count-6-ok"); return 0;
}

unsafe bool sh39_lexer_storage_contract() {
    text[5] samples = {"", "i32 main(){return 0;}", "{}[]()+-*/;,:?", "import system.io; io.println(\"hello_世界\");", "\"unterminated"};
    usize index = 0;
    while index < 6 {
        DBuffer large = d_buffer_create(32768); text source = "";
        if index < 5 { source = samples[index]; }
        else { d_put(large, "/*"); while large.length < 32700 { d_put_byte(large, 120); } d_put(large, "*/ i32 main(){return 0;}"); source = d_buffer_text(large); }
        usize capacity = lexer_token_capacity(source);
        PackedBuffer precise = PackedBuffer{length = 0, capacity = capacity};
        PackedBuffer reference = PackedBuffer{length = 0, capacity = text.byte_length(source) + 2};
        PackedBuffer precise_errors = PackedBuffer{length = 0, capacity = 0}; PackedBuffer reference_errors = PackedBuffer{length = 0, capacity = 0};
        ptr byte precise_data = memory.alloc((capacity + 2) * record_stride()); ptr byte reference_data = memory.alloc(reference.capacity * record_stride());
        if precise_data == null || reference_data == null { memory.free(precise_data); memory.free(reference_data); d_buffer_destroy(large); return false; }
        usize cursor = 0; while cursor < (capacity + 2) * record_stride() { *(precise_data + cursor) = cast(byte, 165); cursor = cursor + 1; }
        lex_source(source, precise_data + record_stride(), precise, null, precise_errors);
        lex_source(source, reference_data, reference, null, reference_errors);
        bool valid = capacity == precise.length && precise.length == reference.length && precise_errors.length == reference_errors.length;
        cursor = 0;
        while valid && cursor < precise.length * record_stride() { valid = *(precise_data + record_stride() + cursor) == *(reference_data + cursor); cursor = cursor + 1; }
        cursor = 0;
        while valid && cursor < record_stride() { valid = *(precise_data + cursor) == cast(byte, 165) && *(precise_data + (capacity + 1) * record_stride() + cursor) == cast(byte, 165); cursor = cursor + 1; }
        if index == 5 { valid = valid && capacity < 20; }
        memory.free(precise_data); memory.free(reference_data); d_buffer_destroy(large);
        if !valid { return false; } index = index + 1;
    }
    return true;
}

unsafe bool sh39_diagnostic_sink_contract() {
    PackedBuffer counted = PackedBuffer{length = 0, capacity = 0};
    ptr byte guarded = memory.alloc(3 * record_stride()); if guarded == null { return false; } scope memory.free(guarded);
    usize index = 0; while index < 3 * record_stride() { *(guarded + index) = cast(byte, 165); index = index + 1; }
    PackedBuffer bounded = PackedBuffer{length = 0, capacity = 1}; index = 0;
    while index < 64 {
        report_error(null, counted, 7, index, 1); report_error(guarded + record_stride(), bounded, 7, index, 1); index = index + 1;
    }
    if counted.length != 64 || bounded.length != 64 || read_record_field(guarded + record_stride(), 0, 0) != 7 || read_record_field(guarded + record_stride(), 0, 1) != 0 { return false; }
    index = 0;
    while index < record_stride() {
        if *(guarded + index) != cast(byte, 165) || *(guarded + 2 * record_stride() + index) != cast(byte, 165) { return false; }
        index = index + 1;
    }
    return true;
}
