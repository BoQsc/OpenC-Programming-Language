import system.memory;

unsafe usize native_branch_saving(ref NativeFunction function, usize index) {
    if read_record_field(function.branch_patches, index, 3) == 0 { return 0; }
    if read_record_field(function.branch_patches, index, 2) == 16 { return 3; }
    return 4;
}

unsafe usize native_branch_position(ref NativeFunction function, usize original) {
    usize first = 0; usize last = function.branch_count;
    while first < last {
        usize middle = first + (last - first) / 2;
        usize end = read_record_field(function.branch_patches, middle, 0) + 4;
        if end <= original { first = middle + 1; } else { last = middle; }
    }
    if first == 0 { return original; }
    return original - read_record_field(function.branch_patches, first - 1, 4);
}

unsafe bool native_branch_layout(ref IrContext context, ref NativeFunction function) {
    if !function.code.ok || function.branch_count == 0 { return function.code.ok; }
    usize original_length = function.code.bytes.length; usize index = 0; usize previous_end = 0;
    usize block_count = context.blocks.length; if function.shared_cleanup || function.shared_return { block_count = block_count + 1; }
    while index < function.branch_count {
        usize patch = read_record_field(function.branch_patches, index, 0);
        usize condition = read_record_field(function.branch_patches, index, 2); usize prefix = 2; if condition == 16 { prefix = 1; }
        if condition > 16 || patch < prefix || patch + 4 > original_length || patch - prefix < previous_end ||
            read_record_field(function.branch_patches, index, 1) >= block_count { return false; }
        previous_end = patch + 4; index = index + 1;
    }
    bool changed = true; usize iteration = 0; usize saved = 0;
    while changed && iteration < 16 {
        changed = false; iteration = iteration + 1; index = 0;
        while index < function.branch_count {
            if read_record_field(function.branch_patches, index, 3) == 0 {
                usize patch = read_record_field(function.branch_patches, index, 0);
                usize condition = read_record_field(function.branch_patches, index, 2); usize prefix = 2; if condition == 16 { prefix = 1; }
                usize target = read_usize(function.blocks, read_record_field(function.branch_patches, index, 1) * size_of(usize));
                i64 delta = cast(i64, native_branch_position(function, target)) - cast(i64, native_branch_position(function, patch - prefix) + 2);
                if target >= patch + 4 { delta = delta - cast(i64, prefix + 2); }
                if delta >= -128 && delta <= 127 { write_record_field(function.branch_patches, index, 3, 1); changed = true; }
            }
            index = index + 1;
        }
        saved = 0; index = 0;
        while index < function.branch_count {
            saved = saved + native_branch_saving(function, index);
            write_record_field(function.branch_patches, index, 4, saved); index = index + 1;
        }
    }
    if saved == 0 { return true; }
    index = 0;
    while index < function.code.relocations.length {
        usize offset = read_record_field(function.code.relocation_data, index, 0);
        if offset > original_length || original_length - offset < 4 { return false; }
        write_record_field(function.code.relocation_data, index, 0, native_branch_position(function, offset)); index = index + 1;
    }
    index = 0;
    while index < context.instructions.length {
        if read_record_field(context.instruction_data, index, 2) == ir_op_short_begin() {
            usize result = read_record_field(context.instruction_data, index, 1);
            if result < function.first_value || result >= context.next_value { return false; }
            usize offset = read_usize(function.short_patches, (result - function.first_value) * size_of(usize));
            if offset > original_length || original_length - offset < 4 { return false; }
            u32 encoded = cast(u32, native_read_u32(function.code.bytes, offset));
            i64 target = cast(i64, offset + 4) + cast(i64, reinterpret(i32, encoded));
            if target < 0 || target > cast(i64, original_length) { return false; }
            i64 delta = cast(i64, native_branch_position(function, cast(usize, target))) - cast(i64, native_branch_position(function, offset) + 4);
            if delta < -2147483648 || delta > 2147483647 { return false; }
            x64_patch_u32(function.code, offset, cast(u32, reinterpret(u64, delta) & 4294967295));
        }
        index = index + 1;
    }
    if original_length >= 16 && memory.load_usize(function.code.bytes.data + original_length - 16) == 1329812814 {
        usize landing = memory.load_usize(function.code.bytes.data + original_length - 8);
        if landing >= original_length - 16 { return false; }
        memory.store_usize(function.code.bytes.data + original_length - 8, native_branch_position(function, landing));
    }
    usize source = 0; usize destination = 0; index = 0;
    while index < function.branch_count {
        usize patch = read_record_field(function.branch_patches, index, 0);
        usize condition = read_record_field(function.branch_patches, index, 2); usize prefix = 2; if condition == 16 { prefix = 1; }
        usize start = patch - prefix;
        while source < start { *(function.code.bytes.data + destination) = *(function.code.bytes.data + source); source = source + 1; destination = destination + 1; }
        if native_branch_saving(function, index) != 0 {
            usize opcode = 112 + condition; if condition == 16 { opcode = 235; }
            *(function.code.bytes.data + destination) = cast_unchecked(byte, opcode);
            *(function.code.bytes.data + destination + 1) = cast(byte, 0); destination = destination + 2; source = patch + 4;
        } else {
            while source < patch + 4 { *(function.code.bytes.data + destination) = *(function.code.bytes.data + source); source = source + 1; destination = destination + 1; }
        }
        index = index + 1;
    }
    while source < original_length { *(function.code.bytes.data + destination) = *(function.code.bytes.data + source); source = source + 1; destination = destination + 1; }
    if destination != original_length - saved { return false; }
    function.code.bytes.length = destination; index = 0;
    while index < function.branch_count {
        usize patch = read_record_field(function.branch_patches, index, 0);
        usize target = read_usize(function.blocks, read_record_field(function.branch_patches, index, 1) * size_of(usize));
        if native_branch_saving(function, index) != 0 {
            usize condition = read_record_field(function.branch_patches, index, 2); usize prefix = 2; if condition == 16 { prefix = 1; }
            usize location = native_branch_position(function, patch - prefix) + 1;
            i64 delta = cast(i64, native_branch_position(function, target)) - cast(i64, location + 1);
            if delta < -128 || delta > 127 { return false; }
            *(function.code.bytes.data + location) = cast_unchecked(byte, reinterpret(u64, delta) & 255);
        } else {
            usize location = native_branch_position(function, patch);
            i64 delta = cast(i64, native_branch_position(function, target)) - cast(i64, location + 4);
            if delta < -2147483648 || delta > 2147483647 { return false; }
            x64_patch_u32(function.code, location, cast(u32, reinterpret(u64, delta) & 4294967295));
        }
        index = index + 1;
    }
    index = 0;
    while index < block_count {
        write_usize(function.blocks, index * size_of(usize), native_branch_position(function, read_usize(function.blocks, index * size_of(usize))));
        index = index + 1;
    }
    return function.code.ok;
}
