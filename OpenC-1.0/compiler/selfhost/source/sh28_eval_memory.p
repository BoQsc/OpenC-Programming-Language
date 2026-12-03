import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

// Raw Core pointer access uses the native backend's type layouts. Abstract
// session references remain value-record addresses and never enter this path.
unsafe bool sh28_load_raw(ref Sh28Session session, ref IrContext context,
    ptr byte destination, ptr byte address, usize type_id, usize depth) {
    if address == null || depth > 32 { return false; }
    usize declared_type = type_id;
    type_id = native_representation_type(context, type_id);
    NativeLayout layout = native_layout(context, type_id, 0);
    if !layout.valid || layout.size > 1048576 || layout.alignment == 0 { return false; }
    if resolution_pointer_encode(address) % layout.alignment != 0 { return false; }
    sh28_zero(destination, declared_type);
    usize kind = read_record_field(context.type_data, type_id, 0);
    if native_scalar_type(context, type_id) {
        usize word = 0; usize index = 0;
        while index < layout.size { word = word | (cast(usize, cast(u8, *(address + index))) << (index * 8)); index = index + 1; }
        if kind == 2 && layout.size < 8 {
            usize bits = layout.size * 8; usize mask = (cast(usize, 1) << bits) - 1;
            if word >= (cast(usize, 1) << (bits - 1)) { word = word | ~mask; }
        }
        write_record_field(destination, 0, 0, word); return true;
    }
    if kind == 7 || kind == 11 {
        write_record_field(destination, 0, 0, read_usize(address, 0));
        write_record_field(destination, 0, 1, read_usize(address, 8));
        return true;
    }
    if kind == 8 {
        i32 code = *reinterpret(ptr i32, address);
        write_record_field(destination, 0, 0, sh28_bits(cast(i64, code)));
        ptr byte message = sh28_allocate(session, record_stride()); if message == null { return false; }
        sh28_zero(message, semantic_type_text());
        write_record_field(message, 0, 0, read_usize(address, 8)); write_record_field(message, 0, 1, read_usize(address, 16));
        write_record_field(destination, 0, 1, resolution_pointer_encode(message)); return true;
    }
    if kind == 14 {
        if cast(u8, *address) == 0 { return true; }
        usize element_type = read_record_field(context.type_data, type_id, 1);
        NativeLayout element = native_layout(context, element_type, 0);
        ptr byte value = sh28_allocate(session, record_stride()); if value == null { return false; }
        if !sh28_load_raw(session, context, value, address + x64_align_up(1, element.alignment), element_type, depth + 1) { return false; }
        write_record_field(destination, 0, 0, 1); write_record_field(destination, 0, 1, resolution_pointer_encode(value)); return true;
    }
    if kind == 10 || kind == 9 {
        usize count = 0; usize owner = context.symbols.length;
        if kind == 10 { count = read_record_field(context.type_data, type_id, 2); }
        else {
            owner = c_named_type_symbol(context, type_id); usize count_field = ir_first_aggregate_field(context, owner);
            while count_field < context.symbols.length { count = count + 1; count_field = ir_next_aggregate_field(context, count_field); }
        }
        if count > 32768 { return false; }
        ptr byte fields = sh28_allocate(session, (count + 1) * record_stride()); if fields == null { return false; }
        usize index = 0; usize offset = 0; usize field = ir_first_aggregate_field(context, owner);
        while index < count {
            usize member_type = read_record_field(context.type_data, type_id, 1);
            if kind == 9 { member_type = read_record_field(context.symbol_data, field, 4); }
            NativeLayout member = native_layout(context, member_type, 0); offset = x64_align_up(offset, member.alignment);
            ptr byte value = fields + index * record_stride();
            if !sh28_load_raw(session, context, value, address + offset, member_type, depth + 1) { return false; }
            if kind == 9 { write_record_field(value, 0, 4, field + 1); field = ir_next_aggregate_field(context, field); }
            offset = offset + member.size; index = index + 1;
        }
        write_record_field(destination, 0, 0, resolution_pointer_encode(fields)); write_record_field(destination, 0, 1, count); return true;
    }
    return false;
}
unsafe bool sh28_store_raw(ref Sh28Session session, ref IrContext context,
    ptr byte address, ptr byte value, usize type_id, usize depth) {
    if address == null || depth > 32 { return false; }
    usize declared_type = type_id;
    type_id = native_representation_type(context, type_id);
    NativeLayout layout = native_layout(context, type_id, 0);
    if !layout.valid || layout.size > 1048576 || layout.alignment == 0 { return false; }
    if resolution_pointer_encode(address) % layout.alignment != 0 { return false; }
    usize kind = read_record_field(context.type_data, type_id, 0);
    if native_scalar_type(context, type_id) {
        usize word = sh28_word(value); usize index = 0;
        while index < layout.size { *(address + index) = cast_unchecked(byte, word & 255); word = word >> 8; index = index + 1; }
        return true;
    }
    if kind == 7 || kind == 11 {
        write_usize(address, 0, sh28_word(value)); write_usize(address, 8, read_record_field(sh28_deref(value), 0, 1)); return true;
    }
    if kind == 8 {
        *reinterpret(ptr i32, address) = cast(i32, sh28_signed(sh28_word(value)));
        usize message = read_record_field(value, 0, 1);
        write_usize(address, 8, 0); write_usize(address, 16, 0);
        if message != 0 {
            ptr byte text_value = resolution_pointer_decode(message);
            write_usize(address, 8, sh28_word(text_value)); write_usize(address, 16, read_record_field(text_value, 0, 1));
        } return true;
    }
    if kind == 10 || kind == 9 {
        ptr byte fields = resolution_pointer_decode(sh28_word(value));
        usize count = read_record_field(sh28_deref(value), 0, 1);
        usize index = 0; usize offset = 0;
        while index < count {
            ptr byte field = fields + index * record_stride(); usize member_type = read_record_field(field, 0, 2);
            if kind == 9 {
                usize symbol = read_record_field(field, 0, 4); if symbol == 0 { return false; }
                DBuffer name = d_buffer_create(256); d_put_symbol_name(context, name, symbol - 1);
                offset = native_field_offset(context, type_id, d_buffer_text(name)); d_buffer_destroy(name);
            }
            NativeLayout member = native_layout(context, member_type, 0);
            if !sh28_store_raw(session, context, address + offset, field, member_type, depth + 1) { return false; }
            offset = offset + member.size; index = index + 1;
        } return true;
    }
    if kind == 14 {
        usize present = sh28_word(value); *address = cast_unchecked(byte, present);
        if present == 0 { return true; }
        usize element_type = read_record_field(context.type_data, type_id, 1); NativeLayout element = native_layout(context, element_type, 0);
        return sh28_store_raw(session, context, address + x64_align_up(1, element.alignment), resolution_pointer_decode(read_record_field(value, 0, 1)), element_type, depth + 1);
    }
    return false;
}
