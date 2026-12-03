import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool sh28_eval_composite(ref Sh28Session session, ref IrContext context,
    usize instruction, ptr byte destination, ptr byte left, ptr byte right) {
    usize opcode = read_record_field(context.instruction_data, instruction, 2);
    usize type_id = native_representation_type(context,read_record_field(destination, 0, 2));
    usize count = d_operand_count(context, instruction);
    if opcode == ir_op_status_create() {
        usize index = 0;
        while index < count {
            DBuffer name = d_buffer_create(64);
            d_put_operand_immediate(context, name, instruction, index);
            ptr byte value = sh28_value(session, d_operand_value(context, instruction, index));
            if d_buffer_text(name) == "message" {
                ptr byte message = sh28_allocate(session, record_stride());
                if message == null { d_buffer_destroy(name); return false; }
                sh28_copy(message, value); write_record_field(destination, 0, 1, resolution_pointer_encode(message));
            } else { write_record_field(destination, 0, 0, sh28_word(value)); }
            d_buffer_destroy(name); index = index + 1;
        }
        return true;
    }
    if opcode == ir_op_optional_some() {
        ptr byte payload = sh28_allocate(session, record_stride()); if payload == null { return false; }
        sh28_copy(payload, left); write_record_field(destination, 0, 0, 1);
        write_record_field(destination, 0, 1, resolution_pointer_encode(payload)); return true;
    }
    if opcode == ir_op_array_create() || opcode == ir_op_aggregate_create() {
        ptr byte fields = sh28_allocate(session, (count + 1) * record_stride()); if fields == null { return false; }
        usize index = 0;
        while index < count {
            ptr byte item = fields + index * record_stride();
            sh28_copy(item, sh28_value(session, d_operand_value(context, instruction, index)));
            if opcode == ir_op_aggregate_create() {
                DBuffer name = d_buffer_create(256);
                d_put_operand_immediate(context, name, instruction, index);
                usize owner = c_named_type_symbol(context, type_id);
                usize field = ir_first_aggregate_field(context, owner);
                while field < context.symbols.length && !d_symbol_name_is(context, field, d_buffer_text(name)) { field = ir_next_aggregate_field(context, field); }
                d_buffer_destroy(name);
                if field >= context.symbols.length { return false; }
                write_record_field(item, 0, 4, field + 1);
            }
            index = index + 1;
        }
        write_record_field(destination, 0, 0, resolution_pointer_encode(fields));
        write_record_field(destination, 0, 1, count); return true;
    }
    if opcode == ir_op_bounds() { return sh28_word(right) < read_record_field(sh28_deref(left), 0, 1); }
    if opcode == ir_op_slice_create() {
        if count != 3 { return false; }
        ptr byte source = sh28_deref(left);
        usize origin = read_usize(session.origins, d_operand_value(context, instruction, 0) * size_of(usize));
        if origin != 0 { source = sh28_deref(resolution_pointer_decode(origin)); }
        usize begin = sh28_word(right);
        usize end = sh28_word(sh28_value(session, d_operand_value(context, instruction, 2)));
        usize length = read_record_field(source, 0, 1);
        if begin > end || end > length { return false; }
        write_record_field(destination, 0, 0, read_record_field(source, 0, 0) + begin * record_stride());
        write_record_field(destination, 0, 1, end - begin); return true;
    }
    if opcode == ir_op_aggregate_field() {
        ptr byte source = sh28_deref(left);
        usize base_type = native_representation_type(context,read_record_field(source, 0, 2));
        usize kind = read_record_field(context.type_data, base_type, 0);
        if kind == 12 { base_type = native_representation_type(context,read_record_field(context.type_data, base_type, 1)); kind = read_record_field(context.type_data, base_type, 0); }
        if (kind == 7 || kind == 10 || kind == 11) && d_instruction_text_is(context, instruction, "length") {
            write_record_field(destination, 0, 0, read_record_field(source, 0, 1)); return true;
        }
        if kind == 8 {
            usize code = sh28_word(source);
            if d_instruction_text_is(context, instruction, "ok") { if code == 0 { write_record_field(destination, 0, 0, 1); } }
            else if d_instruction_text_is(context, instruction, "code") { write_record_field(destination, 0, 0, code); }
            else if d_instruction_text_is(context, instruction, "message") {
                usize message = read_record_field(source, 0, 1);
                if message != 0 { sh28_copy(destination, resolution_pointer_decode(message)); }
            } else { return false; } return true;
        }
        if kind == 14 {
            usize present = sh28_word(source);
            if d_instruction_text_is(context, instruction, "present") { write_record_field(destination, 0, 0, present); return true; }
            if present == 0 { return false; }
            ptr byte payload = resolution_pointer_decode(read_record_field(source, 0, 1));
            DBuffer member = d_buffer_create(256); d_put_instruction_text(context, member, instruction);
            text name = d_buffer_text(member); ptr byte item = payload;
            if starts_with_ascii(name, 0, "value.") { item = sh28_find_field(context, payload, project_slice(name, 6, text.byte_length(name) - 6), 0); }
            if item == null { d_buffer_destroy(member); return false; }
            sh28_clone_value(session, context, destination, item, 0); d_buffer_destroy(member); return true;
        }
        if kind == 10 || kind == 11 {
            usize index = sh28_word(right);
            if index >= read_record_field(source, 0, 1) { return false; }
            ptr byte item = resolution_pointer_decode(sh28_word(source)) + index * record_stride();
            if d_instruction_address_field(context, instruction) {
                write_record_field(destination, 0, 0, resolution_pointer_encode(item));
                write_record_field(destination, 0, 3, resolution_pointer_encode(item));
            } else { sh28_copy(destination, item); }
            return true;
        }
        if kind == 9 {
            DBuffer name = d_buffer_create(256); ptr byte name_cleanup_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_cleanup_owner);
            if read_record_field(context.instruction_detail, instruction, 0) == 5 {
                d_put_slice(name, context.source, read_record_field(context.instruction_detail, instruction, 1), read_record_field(context.instruction_detail, instruction, 2));
            } else { d_put_instruction_text(context, name, instruction); }
            ptr byte item = sh28_find_field(context, source, d_buffer_text(name), 0);
            if item == null { return false; }
            if d_instruction_address_field(context, instruction) {
                write_record_field(destination, 0, 0, resolution_pointer_encode(item));
                write_record_field(destination, 0, 3, resolution_pointer_encode(item));
            } else { sh28_clone_value(session, context, destination, item, 0); }
            return true;
        }
        return false;
    }
    if opcode == ir_op_object_construct() {
        sh28_clone_value(session, context, sh28_deref(left), right, 0);
        write_record_field(destination, 0, 0, resolution_pointer_encode(sh28_deref(left)));
        write_record_field(destination, 0, 3, resolution_pointer_encode(sh28_deref(left))); return true;
    }
    if opcode == ir_op_object_destroy() { sh28_zero(sh28_deref(left), type_id); return true; }
    // Resource guards require explicit registration, never eager invocation.
    // Until the retained cleanup stack is attached, reject before effects.
    return false;
}

unsafe ptr byte sh28_find_field(ref IrContext context, ptr byte source, text name, usize depth) {
    if depth > 32 { return null; }
    usize dot = 0;
    while dot < text.byte_length(name) && byte_at_or_zero(name, dot) != 46 { dot = dot + 1; }
    text first = project_slice(name, 0, dot);
    ptr byte fields = resolution_pointer_decode(sh28_word(source));
    usize count = read_record_field(sh28_deref(source), 0, 1);
    usize index = 0;
    while index < count {
        ptr byte field = fields + index * record_stride();
        usize symbol = read_record_field(field, 0, 4);
        if symbol != 0 && symbol <= context.symbols.length && d_symbol_name_is(context, symbol - 1, first) {
            if dot == text.byte_length(name) { return field; }
            return sh28_find_field(context, field, project_slice(name, dot + 1, text.byte_length(name) - dot - 1), depth + 1);
        }
        index = index + 1;
    }
    return null;
}
unsafe void sh28_clone_value(ref Sh28Session session, ref IrContext context, ptr byte destination, ptr byte source, usize depth) {
    sh28_copy(destination, source);
    if depth > 32 { session.valid = false; return; }
    if read_record_field(source, 0, 3) != 0 { return; }
    usize type_id = native_representation_type(context,read_record_field(source, 0, 2));
    usize kind = read_record_field(context.type_data, type_id, 0);
    if kind == 10 || kind == 9 {
        if kind == 9 {
            usize symbol = c_named_type_symbol(context, type_id);
            if symbol >= context.symbols.length || read_record_field(context.symbol_data, symbol, 0) == resolution_symbol_enum() { return; }
        }
        usize count = read_record_field(source, 0, 1);
        ptr byte fields = sh28_allocate(session, (count + 1) * record_stride()); if fields == null { return; }
        ptr byte original = resolution_pointer_decode(sh28_word(source));
        usize index = 0;
        while index < count { sh28_clone_value(session, context, fields + index * record_stride(), original + index * record_stride(), depth + 1); index = index + 1; }
        write_record_field(destination, 0, 0, resolution_pointer_encode(fields));
    } else if kind == 14 && sh28_word(source) != 0 {
        ptr byte payload = sh28_allocate(session, record_stride()); if payload == null { return; }
        sh28_clone_value(session, context, payload, resolution_pointer_decode(read_record_field(source, 0, 1)), depth + 1);
        write_record_field(destination, 0, 1, resolution_pointer_encode(payload));
    }
}
