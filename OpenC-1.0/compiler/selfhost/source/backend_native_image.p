import system.file;
import system.io;
import system.memory;
import system.text;

unsafe usize native_read_u32(ref DBuffer bytes, usize offset) {
    if offset > bytes.length || bytes.length - offset < 4 { bytes.ok = false; return 0; }
    usize result = 0;
    usize index = 0;
    while index < 4 {
        result = result | (cast(usize, cast(u8, *(bytes.data + offset + index))) << (index * 8));
        index = index + 1;
    }
    return result;
}

unsafe void native_copy_range(ref DBuffer output, ref DBuffer input, usize start, usize length) {
    if start > input.length || length > input.length - start {
        output.ok = false; return;
    }
    d_put_raw(output, input.data + start, length);
}

unsafe bool native_consume_buffer_prefix(ref DBuffer objects, ref usize cursor, usize threshold) {
    if threshold == 0 || cursor < threshold || cursor >= objects.length || objects.data == null || !objects.ok ||
        compiler_native_allocation_size(objects.data) != objects.capacity { return false; }
    usize remaining = objects.length - cursor;
    text.copy_utf8_unchecked(objects.data, text.from_utf8(objects.data + cursor, remaining));
    objects.length = remaining; cursor = 0;
    usize capacity = remaining + 65536;
    if capacity >= objects.capacity { return true; }
    usize heap = 0;
    usize[4] arguments = {0, 0, 0, 0};
    status found = sh39_host_call("GetProcessHeap", reinterpret(ptr byte, &arguments), 0, heap);
    if !found.ok || heap == 0 { return true; }
    arguments[0] = heap; arguments[1] = 16;
    arguments[2] = sh28_address(objects.data - 16); arguments[3] = capacity + 16;
    usize resized = 0;
    status reallocated = sh39_host_call("HeapReAlloc", reinterpret(ptr byte, &arguments), 4, resized);
    if reallocated.ok && resized != 0 {
        if resized != sh28_address(objects.data - 16) {
            objects.data = sh28_pointer(resized) + 16; objects.capacity = capacity; objects.ok = false; return false;
        }
        objects.ok = compiler_native_commit_allocation_shrink(objects.data, capacity);
        objects.capacity = capacity;
    }
    return objects.ok;
}

unsafe bool native_consume_objects_prefix(ref DBuffer objects, ref usize cursor) {
    usize threshold = objects.capacity / 4;
    if threshold < 4194304 { threshold = 4194304; }
    return native_consume_buffer_prefix(objects, cursor, threshold);
}

Pe32Section native_section(text name, usize size, usize rva, usize raw, usize flags) {
    return Pe32Section{ name = name, virtual_size = size, virtual_address = rva,
        raw_size = x64_align_up(size, 512), raw_pointer = raw, characteristics = flags };
}

unsafe usize native_fault_stub(
    ref X64Code code,
    ref Pe32RuntimeLayout layout,
    usize message_offset,
    usize message_length
) {
    x64_sub_rsp(code, 40);
    x64_mov_r64_imm64(code, 1, pe32_u64_minus_eleven() - cast(u64, 1));
    pe32_runtime_call_import(code, layout, 8);
    x64_mov_r64_r64(code, 1, 0);
    pe32_runtime_lea_rip(
        code, layout, 2, layout.rdata_rva + message_offset
    );
    x64_mov_r64_imm64(code, 8, cast(u64, message_length));
    pe32_runtime_lea_rip(code, layout, 9, layout.data_rva + 88);
    pe32_runtime_stack_zero(code, 32);
    pe32_runtime_call_import(code, layout, 14);
    x64_mov_r64_imm64(code, 1, cast(u64, 70));
    pe32_runtime_call_import(code, layout, 2);
    return code.bytes.length;
}

// R10 is the return PC identifying a generated frame; RSP is that frame's
// original base. The standard PE function table bounds the search, so reaching
// a foreign caller or the image entry stub terminates the pending failure.
unsafe void native_checked_dispatch(
    ref X64Code code, ref Pe32RuntimeLayout layout, usize function_count,
    usize first_record
) {
    usize dispatch_start = code.bytes.length;
    pe32_runtime_lea_rip(code, layout, 11, 0);
    x64_binary_r64_r64(code, 41, 10, 11);
    pe32_runtime_lea_rip(code, layout, 8, layout.pdata_rva + first_record * 12);
    x64_mov_r64_imm64(code, 9, cast(u64, function_count));
    usize loop = code.bytes.length;
    x64_emit_u8(code, 77); x64_emit_u8(code, 133); x64_emit_u8(code, 201);
    usize exhausted = native_skip(code, 4);
    // Load the table's 32-bit image RVAs with zero extension.
    x64_emit_rex(code, false, 0, 0, 8); x64_emit_u8(code, 139);
    x64_emit_memory_modrm(code, 0, 8, 0);
    x64_cmp_r64_r64(code, 10, 0);
    usize before = native_skip(code, 2);
    x64_emit_rex(code, false, 2, 0, 8); x64_emit_u8(code, 139);
    x64_emit_memory_modrm(code, 2, 8, 4);
    x64_cmp_r64_r64(code, 10, 2);
    usize after = native_skip(code, 3);
    x64_add_r64_r64(code, 2, 11);
    x64_mov_r64_imm64(code, 1, cast(u64, 16));
    x64_binary_r64_r64(code, 41, 2, 1);
    x64_mov_r64_memory(code, 1, 2, 0);
    x64_mov_r64_imm64(code, 8, cast(u64, 1329812814));
    x64_cmp_r64_r64(code, 1, 8);
    usize legacy = native_skip(code, 4);
    x64_mov_r64_imm64(code, 8, cast(u64, 1329812815)); x64_cmp_r64_r64(code, 1, 8);
    usize foreign = native_skip(code, 5);
    x64_emit_u8(code, 139); x64_emit_memory_modrm(code, 0, 2, 8);
    x64_emit_u8(code, 139); x64_emit_memory_modrm(code, 2, 2, 12);
    x64_alu_r64_imm8(code, 7, 0, 40); usize frame_small = native_skip(code, 2);
    x64_alu_r64_imm32(code, 7, 0, 16777216); usize frame_large = native_skip(code, 7);
    x64_mov_r64_r64(code, 9, 0); x64_alu_r64_imm8(code, 4, 9, 15);
    x64_alu_r64_imm8(code, 7, 9, 8); usize frame_alignment = native_skip(code, 5);
    x64_mov_r64_imm64(code, 11, cast(u64, 0)); x64_cmp_r64_r64(code, 2, 11);
    usize no_base = native_skip(code, 4);
    x64_mov_r64_r64(code, 9, 0); x64_alu_r64_imm8(code, 5, 9, 8); x64_cmp_r64_r64(code, 2, 9);
    usize saved_range = native_skip(code, 7);
    x64_mov_r64_r64(code, 9, 2); x64_alu_r64_imm8(code, 4, 9, 7); x64_cmp_r64_r64(code, 9, 11);
    usize saved_alignment = native_skip(code, 5);
    x64_mov_r64_r64(code, 11, 4); x64_add_r64_r64(code, 11, 2); x64_mov_r64_memory(code, 5, 11, 0);
    native_skip_end(code, no_base);
    x64_mov_r64_r64(code, 11, 4); x64_add_r64_r64(code, 11, 0); x64_mov_r64_memory(code, 10, 11, 0);
    x64_emit_rex(code, true, 4, 0, 11); x64_emit_u8(code, 141); x64_emit_memory_modrm(code, 4, 11, 8);
    x64_emit_u8(code, 233); usize retry = code.bytes.length; x64_emit_u32(code, 0);
    x64_patch_u32(code, retry, cast(u32, cast(u64, 4294967296) - cast(u64, retry + 4 - dispatch_start)));
    native_skip_end(code, legacy);
    x64_mov_r64_memory(code, 2, 2, 8);
    x64_add_r64_r64(code, 0, 11);
    x64_add_r64_r64(code, 0, 2);
    // Tail-enter the frame cleanup without adding another return address.
    x64_emit_u8(code, 255); x64_emit_u8(code, 224);
    native_skip_end(code, before);
    native_skip_end(code, after);
    x64_add_r64_imm8(code, 8, 12);
    x64_alu_r64_imm8(code, 5, 9, 1);
    x64_emit_u8(code, 233);
    usize back = code.bytes.length; x64_emit_u32(code, 0);
    x64_patch_u32(code, back,
        cast(u32, cast(u64, 4294967296) - cast(u64, back + 4 - loop)));
    native_skip_end(code, exhausted);
    native_skip_end(code, foreign);
    native_skip_end(code, frame_small); native_skip_end(code, frame_large); native_skip_end(code, frame_alignment);
    native_skip_end(code, saved_range); native_skip_end(code, saved_alignment);
    // native_fault_stub expects the Win64 stack alignment of a called function.
    x64_sub_rsp(code, 8);
}

unsafe status native_write_image_options(
    ref IrContext context,
    ref DBuffer objects,
    text path,
    ref NativeArtifactOptions options
) {
    if options.cache_write_event != 0 { native_cache_wait_for_write(options.cache_write_event); }
    return native_write_image_options_mode(context, objects, path, options, false);
}

unsafe status native_write_image_options_consuming(
    ref IrContext context, ref DBuffer objects, text path, ref NativeArtifactOptions options
) {
    if options.cache_write_event != 0 { native_cache_wait_for_write(options.cache_write_event); }
    return native_write_image_options_mode(context, objects, path, options, true);
}

unsafe status native_write_image_options_mode(
    ref IrContext context, ref DBuffer objects, text path, ref NativeArtifactOptions options, bool consume_input
) {
    DBuffer canonical = d_buffer_create(1); ptr byte canonical_owner = reinterpret(ptr byte, &canonical); scope d_buffer_destroy_owner(canonical_owner); bool reordered = false;
    if !native_object_order(context, objects, canonical, reordered) { return status{code = 1}; }
    if reordered { return native_write_image_options_mode(context, canonical, path, options, true); }
    if options.kind == native_artifact_dll() || objects.length > 268435455 {
        return native_write_selected_image_options(context, objects, path, options, null, consume_input);
    }
    ptr byte reached = memory.alloc(context.symbols.length + 1);
    if reached == null { return status{code = 1}; }
    scope memory.free(reached);
    if !native_live_reached(context, objects, reached) {
        return native_write_selected_image_options(context, objects, path, options, null, consume_input);
    }
    return native_write_selected_image_options(context, objects, path, options, reached, consume_input);
}

unsafe status native_write_selected_image_options(
    ref IrContext context,
    ref DBuffer objects,
    text path,
    ref NativeArtifactOptions options,
    ptr byte reached,
    bool consume_input
) {
    if objects.length > 536870912 {
        io.error("error[OPENC-NATIVE-BUDGET]: native object stream exceeds 512 MiB\n");
        return status{ code = 1 };
    }
    bool trace_memory = backend_memory_trace_enabled();
    bool consume_objects = consume_input;
    if trace_memory { backend_memory_trace_checkpoint("link-start", objects.length, objects.capacity); }
    NativeFunction console = sh28_console_runtime();
    ptr byte console_cleanup_owner = reinterpret(ptr byte, &console);
    scope sh28_console_runtime_destroy_owner(console_cleanup_owner);
    if !sh28_console_runtime_valid(console) { return status{ code = 1 }; }
    usize console_unwind = x64_unwind_allocation_size(7, console.frame_size);
    ptr byte addresses = memory.alloc((context.symbols.length + 1) * size_of(usize));
    scope memory.free(addresses);
    usize index = 0;
    while index <= context.symbols.length {
        write_usize(addresses, index * size_of(usize), 0); index = index + 1;
    }
    usize cursor = 0;
    usize code_size = 512 + console.code.bytes.length;
    usize unwind_size = 24 + console_unwind;
    usize constant_size = console.constants.length;
    usize function_count = 0;
    usize entry = context.symbols.length;
    while cursor < objects.length && objects.ok {
        usize symbol = native_read_u32(objects, cursor);
        usize entry_flag = native_read_u32(objects, cursor + 4);
        usize size = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        if symbol >= context.symbols.length || (entry_flag != 0 && entry != context.symbols.length) {
            objects.ok = false; break;
        }
        if reached != null && *(reached + symbol) == cast(byte, 0) {
            cursor = cursor + 24 + size + unwind + relocations * 8 + constants;
            continue;
        }
        if entry_flag != 0 { entry = symbol; }
        code_size = x64_align_up(code_size, 16);
        write_usize(addresses, symbol * size_of(usize), code_size);
        code_size = code_size + size;
        unwind_size = unwind_size + x64_align_up(unwind, 4);
        constant_size = constant_size + constants;
        if code_size > 268435456 || unwind_size > 134217728 ||
            constant_size > 268435456 || function_count > 1048576 {
            io.error("error[OPENC-NATIVE-BUDGET]: linked native image exceeds section budget\n");
            objects.ok = false;
            break;
        }
        cursor = cursor + 24 + size + unwind + relocations * 8 + constants;
        function_count = function_count + 1;
    }
    bool dll = options.kind == native_artifact_dll();
    if !objects.ok || cursor != objects.length ||
        (!dll && entry >= context.symbols.length) {
        return status{ code = 1 };
    }
    ptr byte constant_offsets = memory.alloc((function_count + 1) * size_of(usize));
    if constant_offsets == null { return status{code = 1}; }
    scope memory.free(constant_offsets);
    DBuffer constant_data = d_buffer_create(constant_size + 512);
    ptr byte constant_owner = reinterpret(ptr byte, &constant_data);
    scope d_buffer_destroy_owner(constant_owner);
    native_copy_range(constant_data, console.constants, 0, console.constants.length);
    if !native_intern_constant_pools(objects, constant_data, constant_offsets, function_count, reached) {
        return status{code = 1};
    }
    constant_size = constant_data.length;
    if trace_memory { backend_memory_trace_checkpoint("constants-interned", constant_data.length, constant_data.capacity); }
    Pe32RuntimeLayout layout = pe32_runtime_layout();
    layout.rdata_rva = x64_align_up(layout.text_rva + code_size, 4096);
    layout.data_rva = x64_align_up(layout.rdata_rva + 1536 + constant_size, 4096);
    layout.pdata_rva = layout.data_rva + 4096;
    layout.xdata_rva = x64_align_up(layout.pdata_rva + (function_count + 4) * 12, 4096);
    layout.tls_rva = x64_align_up(layout.xdata_rva + unwind_size, 4096);
    layout.reloc_rva = layout.tls_rva + 4096;
    usize edata_rva = 0;
    if dll { edata_rva = layout.reloc_rva + 4096; }
    usize export_count = 0;
    DBuffer edata = d_buffer_create(1);
    if dll {
        d_buffer_destroy(edata);
        edata = pe32_build_exports(
            context, addresses, edata_rva, options.dll_name, export_count
        );
    }
    usize next_rva = layout.reloc_rva + 4096;
    if dll {
        next_rva = x64_align_up(edata_rva + edata.length, 4096);
    }
    bool has_rsrc = text.byte_length(options.manifest_path) != 0 ||
        text.byte_length(options.resource_path) != 0;
    usize rsrc_rva = 0;
    DBuffer rsrc = d_buffer_create(1);
    if has_rsrc {
        rsrc_rva = next_rva;
        d_buffer_destroy(rsrc);
        rsrc = pe32_build_resources(
            rsrc_rva, options.manifest_path, options.resource_path
        );
        next_rva = x64_align_up(rsrc_rva + rsrc.length, 4096);
    }
    layout.image_size = next_rva;
    usize image_bytes = 1024 + x64_align_up(code_size, 512) + x64_align_up(1536 + constant_size, 512) +
        512 + x64_align_up((function_count + 4) * 12, 512) + x64_align_up(unwind_size, 512) + 512 + 512;
    if dll { image_bytes = image_bytes + x64_align_up(edata.length, 512); }
    if has_rsrc { image_bytes = image_bytes + x64_align_up(rsrc.length, 512); }
    DBuffer image = d_buffer_create(image_bytes);
    usize constant_raw = 1024 + x64_align_up(code_size, 512) + 1536;
    if image.data == null || constant_raw > image.capacity || constant_size > image.capacity - constant_raw {
        d_buffer_destroy(image); d_buffer_destroy(rsrc); d_buffer_destroy(edata);
        return status{code = 1};
    }
    DBuffer constant_view = DBuffer{data = image.data + constant_raw, length = 0, capacity = constant_size, ok = true};
    d_put_raw(constant_view, constant_data.data, constant_size);
    d_buffer_destroy(constant_data);
    image.ok = image.ok && constant_view.ok;
    if trace_memory { backend_memory_trace_checkpoint("image-allocated", image.capacity, objects.length); }
    X64Code code = x64_code_create(1, 1);
    d_buffer_destroy(code.bytes);
    code.bytes = DBuffer{data = image.data + 1024, length = 0, capacity = code_size, ok = image.ok};
    code.byte_limit = code_size;
    if dll {
        x64_mov_r64_imm64(code, 0, cast(u64, 1));
        x64_ret(code);
    } else {
        x64_sub_rsp(code, 40);
        x64_call_symbol(code, entry, 0);
        x64_mov_r64_r64(code, 1, 0);
        pe32_runtime_call_import(code, layout, 2);
    }
    usize entry_end = code.bytes.length;
    while code.bytes.length < 32 && code.ok { x64_nop(code); }
    usize checked_start = code.bytes.length;
    x64_pop_r64(code, 10);
    native_checked_dispatch(code, layout, function_count, 4);
    usize checked_end = native_fault_stub(
        code, layout, layout.checked_message_offset, 22
    );
    while code.bytes.length % 16 != 0 && code.ok { x64_nop(code); }
    usize target_start = code.bytes.length;
    usize target_end = native_fault_stub(
        code, layout, layout.target_message_offset, 19
    );
    if code.bytes.length > 512 { code.ok = false; }
    while code.bytes.length < 512 && code.ok { x64_nop(code); }
    native_copy_range(code.bytes, console.code.bytes, 0, console.code.bytes.length);
    DBuffer pdata = d_buffer_create((function_count + 4) * 12 + 512);
    DBuffer xdata = d_buffer_create(unwind_size + 512);
    usize stub = 0;
    while stub < 3 {
        usize start = 0;
        usize end = entry_end;
        if stub == 1 { start = checked_start; end = checked_end; }
        if stub == 2 { start = target_start; end = target_end; }
        pe32_put_u32(pdata, layout.text_rva + start);
        pe32_put_u32(pdata, layout.text_rva + end);
        pe32_put_u32(pdata, layout.xdata_rva + xdata.length);
        d_put_byte(xdata, 1); d_put_byte(xdata, 4);
        d_put_byte(xdata, 1); d_put_byte(xdata, 0);
        d_put_byte(xdata, 4); d_put_byte(xdata, 66);
        pe32_put_u16(xdata, 0);
        stub = stub + 1;
    }
    pe32_put_u32(pdata, layout.text_rva + 512);
    pe32_put_u32(pdata, layout.text_rva + 512 + console.code.bytes.length);
    pe32_put_u32(pdata, layout.xdata_rva + xdata.length);
    bool linked = x64_put_unwind_allocation(xdata, 7, console.frame_size);
    if linked { linked = sh28_console_patch_pe(console, code, layout, 512, checked_start); }
    if !dll {
        linked = linked && x64_apply_relative32(
            code, 0, read_usize(addresses, entry * size_of(usize))
        );
    }
    cursor = 0;
    usize constant_ordinal = 0;
    while cursor < objects.length && linked {
        usize symbol = native_read_u32(objects, cursor);
        usize size = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        if reached != null && *(reached + symbol) == cast(byte, 0) {
            cursor = cursor + 24 + size + unwind + relocations * 8 + constants;
            if consume_objects {
                bool consumed = native_consume_objects_prefix(objects, cursor);
                linked = linked && objects.ok;
                if consumed && trace_memory { backend_memory_trace_checkpoint("objects-consumed", objects.length, objects.capacity); }
            }
            continue;
        }
        usize start = read_usize(addresses, symbol * size_of(usize));
        while code.bytes.length < start && code.ok { x64_nop(code); }
        native_copy_range(code.bytes, objects, cursor + 24, size);
        pe32_put_u32(pdata, layout.text_rva + start);
        pe32_put_u32(pdata, layout.text_rva + start + size);
        pe32_put_u32(pdata, layout.xdata_rva + xdata.length);
        native_copy_range(xdata, objects, cursor + 24 + size, unwind);
        pe32_pad_to(xdata, x64_align_up(xdata.length, 4));
        usize relocation = cursor + 24 + size + unwind;
        index = 0;
        while index < relocations {
            usize offset = native_read_u32(objects, relocation + index * 8);
            usize target = native_read_u32(objects, relocation + index * 8 + 4);
            usize destination = 0;
            if target == cast(usize, 4294967295) {
                destination = checked_start;
            }
            else if target == cast(usize, 4294967294) {
                destination = target_start;
            }
            else if target == cast(usize, 4294967293) {
                destination = 512;
            }
            else if target >= cast(usize, 3221225472) {
                if target - cast(usize, 3221225472) >= 512 { linked = false; break; }
                destination = layout.data_rva - layout.text_rva +
                    target - cast(usize, 3221225472);
            }
            else if target >= cast(usize, 2147483648) {
                usize constant_offset = target - cast(usize, 2147483648);
                if constant_offset >= constants { linked = false; break; }
                destination = layout.rdata_rva - layout.text_rva + 1536 +
                    read_usize(constant_offsets, constant_ordinal * size_of(usize)) + constant_offset;
            }
            else if target >= cast(usize, 1073741824) {
                usize imported = target - cast(usize, 1073741824);
                if imported >= pe32_import_count() { linked = false; break; }
                destination = pe32_import_iat_rva(layout, imported) - layout.text_rva;
            }
            else if target < context.symbols.length {
                destination = read_usize(addresses, target * size_of(usize));
            }
            if destination == 0 || offset + 4 > size {
                if destination == 0 && target < context.symbols.length {
                    sh38_native_unresolved_target(context, target);
                }
                DBuffer detail = d_buffer_create(8192);
                d_put(detail, "error[OPENC-NATIVE-LINK-DETAIL]: source-symbol="); d_put_usize(detail, symbol);
                text failed_source = d_symbol_source(context, symbol);
                d_put(detail, " name="); d_put(detail, project_slice(failed_source, read_record_field(context.symbol_data, symbol, 2), read_record_field(context.symbol_data, symbol, 3)));
                d_put(detail, " target="); d_put_usize(detail, target);
                if target < context.symbols.length { text target_source = d_symbol_source(context, target); d_put(detail, " name="); d_put(detail, project_slice(target_source, read_record_field(context.symbol_data, target, 2), read_record_field(context.symbol_data, target, 3))); }
                d_put(detail, " relocation-offset="); d_put_usize(detail, offset); d_put(detail, " function-bytes="); d_put_usize(detail, size); d_put(detail, "\n");
                if detail.ok { io.error(d_buffer_text(detail)); }
                d_buffer_destroy(detail);
                linked = false; break;
            }
            i64 delta = cast(i64, destination) - cast(i64, start + offset + 4);
            u32 encoded = 0;
            if delta < 0 { encoded = cast(u32, cast(u64, 4294967296) - cast(u64, 0 - delta)); }
            else { encoded = cast(u32, delta); }
            x64_patch_u32(code, start + offset, encoded);
            index = index + 1;
        }
        cursor = relocation + relocations * 8 + constants;
        constant_ordinal = constant_ordinal + 1;
        if consume_objects {
            bool consumed = native_consume_objects_prefix(objects, cursor);
            linked = linked && objects.ok;
            if consumed && trace_memory { backend_memory_trace_checkpoint("objects-consumed", objects.length, objects.capacity); }
        }
    }
    if trace_memory { backend_memory_trace_checkpoint("code-complete", image.capacity, objects.length); }
    d_buffer_destroy(objects);
    objects = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    if trace_memory { backend_memory_trace_checkpoint("objects-released", image.capacity, 0); }
    Pe32Section text_section = native_section(".text", code.bytes.length, layout.text_rva, 1024, pe32_section_code());
    Pe32Section rdata_section = native_section(".rdata", 1536 + constant_size, layout.rdata_rva, text_section.raw_pointer + text_section.raw_size, pe32_section_read_only_data());
    Pe32Section data_section = native_section(".data", 512, layout.data_rva, rdata_section.raw_pointer + rdata_section.raw_size, pe32_section_read_write_data());
    Pe32Section pdata_section = native_section(".pdata", pdata.length, layout.pdata_rva, data_section.raw_pointer + data_section.raw_size, pe32_section_read_only_data());
    Pe32Section xdata_section = native_section(".xdata", xdata.length, layout.xdata_rva, pdata_section.raw_pointer + pdata_section.raw_size, pe32_section_read_only_data());
    Pe32Section tls_section = native_section(".tls", 8, layout.tls_rva, xdata_section.raw_pointer + xdata_section.raw_size, pe32_section_read_write_data());
    Pe32Section reloc_section = native_section(".reloc", 28, layout.reloc_rva, tls_section.raw_pointer + tls_section.raw_size, 1107296320);
    Pe32Section edata_section = Pe32Section{
        name = ".edata", virtual_size = 0, virtual_address = 0,
        raw_size = 0, raw_pointer = 0,
        characteristics = pe32_section_read_only_data()
    };
    Pe32Section rsrc_section = Pe32Section{
        name = ".rsrc", virtual_size = 0, virtual_address = 0,
        raw_size = 0, raw_pointer = 0,
        characteristics = pe32_section_read_only_data()
    };
    usize raw_end = reloc_section.raw_pointer + reloc_section.raw_size;
    if dll {
        edata_section = native_section(
            ".edata", edata.length, edata_rva, raw_end,
            pe32_section_read_only_data()
        );
        raw_end = edata_section.raw_pointer + edata_section.raw_size;
    }
    if has_rsrc {
        rsrc_section = native_section(
            ".rsrc", rsrc.length, rsrc_rva, raw_end,
            pe32_section_read_only_data()
        );
        raw_end = rsrc_section.raw_pointer + rsrc_section.raw_size;
    }
    DBuffer headers = pe32_build_artifact_headers(
        layout, options.subsystem, dll,
        text_section, rdata_section, data_section, pdata_section,
        xdata_section, tls_section, reloc_section,
        dll, edata_section, edata.length,
        has_rsrc, rsrc_section, rsrc.length, pdata.length
    );
    DBuffer rdata = pe32_build_rdata(layout);
    DBuffer data = pe32_build_data(layout);
    pe32_pad_to(data, 512);
    DBuffer tls = pe32_build_tls();
    DBuffer reloc = pe32_build_relocations(layout);
    if raw_end != image.capacity || headers.length != 1024 { image.ok = false; }
    x64_copy_bytes(image, headers);
    image.length = 1024 + code.bytes.length;
    pe32_pad_to(image, rdata_section.raw_pointer); x64_copy_bytes(image, rdata);
    if image.length != constant_raw { image.ok = false; }
    else { image.length = image.length + constant_size; }
    pe32_pad_to(image, data_section.raw_pointer);
    x64_copy_bytes(image, data);
    pe32_pad_to(image, pdata_section.raw_pointer); x64_copy_bytes(image, pdata);
    pe32_pad_to(image, xdata_section.raw_pointer); x64_copy_bytes(image, xdata);
    pe32_pad_to(image, tls_section.raw_pointer); x64_copy_bytes(image, tls);
    pe32_pad_to(image, reloc_section.raw_pointer); x64_copy_bytes(image, reloc);
    if dll {
        pe32_pad_to(image, edata_section.raw_pointer);
        x64_copy_bytes(image, edata);
    }
    if has_rsrc {
        pe32_pad_to(image, rsrc_section.raw_pointer);
        x64_copy_bytes(image, rsrc);
    }
    pe32_pad_to(image, raw_end);
    status written = status{ code = 1 };
    if trace_memory { backend_memory_trace_checkpoint("publication-start", image.length, image.capacity); }
    if linked && code.ok && image.ok && headers.ok && pdata.ok && xdata.ok &&
        edata.ok && rsrc.ok && (!dll || export_count != 0) {
        written = file.write_bytes(path, image.data, image.length);
    } else { io.error("error[OPENC-NATIVE-LINK]: unresolved or invalid native relocation\n"); }
    code.bytes = DBuffer{data = null, length = 0, capacity = 0, ok = false};
    d_buffer_destroy(image); d_buffer_destroy(reloc); d_buffer_destroy(tls);
    d_buffer_destroy(data); d_buffer_destroy(rdata); d_buffer_destroy(headers);
    d_buffer_destroy(xdata); d_buffer_destroy(pdata); x64_code_destroy(code);
    d_buffer_destroy(rsrc); d_buffer_destroy(edata);
    return written;
}

unsafe status native_write_image(
    ref IrContext context,
    ref DBuffer objects,
    text path
) {
    NativeArtifactOptions options = native_artifact_default_options();
    return native_write_image_options(context, objects, path, options);
}
