import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe usize sh28_block_first(ref IrContext context, usize block) {
    usize instruction = 0;
    while instruction < context.instructions.length {
        if read_record_field(context.instruction_data, instruction, 0) == block { return instruction; }
        instruction = instruction + 1;
    }
    return context.instructions.length;
}
unsafe bool sh28_eval_ir(ref Sh28Session session, ref IrContext context, usize start, ptr byte returned) {
    usize pc = 0;
    while pc < context.instructions.length && session.valid {
        usize instruction = pc; pc = pc + 1;
        usize span = read_record_field(context.instruction_data, instruction, 4);
        usize position = resolution_span_start(span);
        // Accumulated source is checked again, never executed again. All old
        // persistent local slots retain their stable SSA IDs in this entry.
        if position < start && start != 0 { continue; }
        session.steps = session.steps + 1;
        if session.steps > 10000000 { sh28_error(session, "error[SH28-STEPS]: evaluation instruction budget exceeded"); return false; }
        usize result = read_record_field(context.instruction_data, instruction, 1);
        usize type_id = read_record_field(context.instruction_data, instruction, 3);
        usize opcode = read_record_field(context.instruction_data, instruction, 2);
        ptr byte destination = sh28_value(session, result);
        usize count = d_operand_count(context, instruction);
        ptr byte left = sh28_value(session, 0); ptr byte right = sh28_value(session, 0);
        if count > 0 { left = sh28_value(session, d_operand_value(context, instruction, 0)); }
        if count > 1 { right = sh28_value(session, d_operand_value(context, instruction, 1)); }
        if result != 0 { write_usize(session.origins, result * size_of(usize), 0); }
        if result != 0 && !(opcode == ir_op_local_alloc() && c_local_parameter(context, instruction) < context.symbols.length) {
            bool managed = opcode == ir_op_load() || opcode == ir_op_local_alloc() || opcode == ir_op_array_create() ||
                opcode == ir_op_aggregate_create() || opcode == ir_op_optional_some() || opcode == ir_op_aggregate_field() ||
                opcode == ir_op_unary() || opcode == ir_op_call();
            usize managed_type = native_representation_type(context, type_id);
            usize managed_kind = read_record_field(context.type_data, managed_type, 0);
            managed = managed && (managed_kind == 10 || managed_kind == 14 || (managed_kind == 9 && !native_scalar_type(context, managed_type)));
            usize previous_type = read_record_field(destination, 0, 2);
            if !managed || previous_type >= context.types.length || read_record_field(destination, 0, 3) != 0 ||
                native_representation_type(context, previous_type) != native_representation_type(context, type_id) { sh28_zero(destination, type_id); }
            else { write_record_field(destination, 0, 2, type_id); }
        }
        bool ok = true;
        if opcode == ir_op_nop() || opcode == ir_op_local_alloc() || opcode == ir_op_optional_none() { }
        else if opcode == ir_op_const_integer() || opcode == ir_op_const_bool() || opcode == ir_op_const_float() || opcode == ir_op_const_text() {
            usize literal_length = read_record_field(context.instruction_detail, instruction, 2);
            DBuffer literal = d_buffer_create(literal_length + 128);
            d_put_instruction_text(context, literal, instruction);
            if opcode == ir_op_const_integer() {
                NativeInteger integer = native_integer_bits(d_buffer_text(literal));
                ok = integer.valid; write_record_field(destination, 0, 0, cast(usize, integer.value));
            } else if opcode == ir_op_const_bool() {
                if d_buffer_text(literal) == "true" { write_record_field(destination, 0, 0, 1); }
            } else if opcode == ir_op_const_float() {
                NativeFloat floating = native_float_bits(d_buffer_text(literal), read_record_field(context.type_data, type_id, 3));
                ok = floating.valid; write_record_field(destination, 0, 0, cast(usize, floating.value));
            } else {
                DBuffer decoded = d_buffer_create(literal_length + 8);
                ok = native_decode_text(decoded, d_buffer_text(literal));
                if ok { sh28_set_text(session, destination, d_buffer_text(decoded)); }
                d_buffer_destroy(decoded);
            }
            d_buffer_destroy(literal);
            if ok && read_record_field(context.type_data, type_id, 0) == 14 {
                ptr byte payload = sh28_allocate(session, record_stride()); if payload == null { return false; }
                sh28_copy(payload, destination); write_record_field(payload, 0, 2, read_record_field(context.type_data, type_id, 1));
                write_record_field(destination, 0, 0, 1); write_record_field(destination, 0, 1, resolution_pointer_encode(payload));
            }
        } else if opcode == ir_op_load() {
            ptr byte source = sh28_deref(left);
            usize left_type = read_record_field(left, 0, 2);
            usize source_kind = read_record_field(context.type_data, left_type, 0);
            usize target_kind = read_record_field(context.type_data, type_id, 0);
            if (source_kind == 13 && target_kind == 13) || (source_kind == 12 && target_kind == 12) { source = left; }
            sh28_clone_value(session, context, destination, source, 0); write_record_field(destination, 0, 2, type_id);
            write_usize(session.origins, result * size_of(usize), resolution_pointer_encode(source));
        }
        else if opcode == ir_op_store() {
            usize left_type = read_record_field(left, 0, 2);
            usize left_kind = read_record_field(context.type_data, left_type, 0);
            bool dereference = d_operand_immediate_is(context, instruction, 0, "deref");
            if dereference && left_kind == 13 && read_record_field(left, 0, 3) == 0 {
                ok = sh28_store_raw(session, context, resolution_pointer_decode(read_record_field(left, 0, 0)), right, read_record_field(context.type_data, left_type, 1), 0);
            } else {
                ptr byte target = sh28_deref(left);
                if d_operand_immediate_is(context, instruction, 0, "bind") || (left_kind == 13 && !dereference) { target = left; }
                usize target_type = read_record_field(target, 0, 2); usize key = read_record_field(target, 0, 4);
                usize target_kind = read_record_field(context.type_data, target_type, 0);
                usize right_kind = read_record_field(context.type_data, read_record_field(right, 0, 2), 0);
                if target_kind == 14 {
                    ptr byte optional_source = sh28_deref(right);
                    usize optional_source_type = native_representation_type(context, read_record_field(optional_source, 0, 2));
                    if read_record_field(context.type_data, optional_source_type, 0) == 14 { sh28_clone_value(session, context, target, optional_source, 0); }
                    else { ok = sh28_set_optional_value(session, context, target, optional_source); }
                } else if target_kind == 11 && right_kind == 10 {
                    ptr byte backing = right;
                    usize origin = read_usize(session.origins, d_operand_value(context, instruction, 1) * size_of(usize));
                    if origin != 0 { backing = resolution_pointer_decode(origin); }
                    sh28_copy(target, backing);
                } else { sh28_clone_value(session, context, target, right, 0); }
                write_record_field(target, 0, 2, target_type); write_record_field(target, 0, 4, key);
            }
        } else if opcode == ir_op_address() {
            ptr byte target = left;
            if read_record_field(context.type_data, read_record_field(left, 0, 2), 0) == 12 { target = sh28_deref(left); }
            write_record_field(destination, 0, 0, resolution_pointer_encode(target));
            write_record_field(destination, 0, 3, resolution_pointer_encode(target));
        } else if opcode == ir_op_binary() || opcode == ir_op_compare() { ok = sh28_numeric(session, context, instruction, destination, left, right); }
        else if opcode == ir_op_unary() {
            usize value = sh28_word(left);
            if d_instruction_text_is(context, instruction, "!") { if value == 0 { write_record_field(destination, 0, 0, 1); } }
            else if d_instruction_text_is(context, instruction, "~") {
                usize bits = read_record_field(context.type_data, type_id, 3); if bits == 0 { bits = 64; }
                usize mask = ~cast(usize, 0); if bits < 64 { mask = (cast(usize, 1) << bits) - 1; }
                usize complemented = (~value) & mask;
                if read_record_field(context.type_data, type_id, 0) == 2 && bits < 64 && complemented >= (cast(usize, 1) << (bits - 1)) { complemented = complemented | ~mask; }
                write_record_field(destination, 0, 0, complemented);
            } else if d_instruction_text_is(context, instruction, "-") {
                if read_record_field(context.type_data, type_id, 0) == 4 {
                    usize width = read_record_field(context.type_data, type_id, 3);
                    write_record_field(destination, 0, 0, value ^ (cast(usize, 1) << (width - 1)));
                } else {
                    i64 number = sh28_signed(value);
                    if number == -9223372036854775807 - 1 { ok = false; }
                    else { write_record_field(destination, 0, 0, sh28_bits(-number)); ok = sh28_integer_fits(context, type_id, sh28_bits(-number)); }
                }
            } else if d_instruction_text_is(context, instruction, "*") {
                usize address = read_record_field(left, 0, 0);
                if address == 0 { ok = false; }
                else if read_record_field(left, 0, 3) != 0 { sh28_clone_value(session, context, destination, sh28_deref(left), 0); }
                else { ok = sh28_load_raw(session, context, destination, resolution_pointer_decode(address), type_id, 0); }
            } else if d_instruction_text_is(context, instruction, "+") { sh28_copy(destination, left); }
            else { ok = false; }
        } else if opcode == ir_op_cast() || opcode == ir_op_reinterpret() {
            ok = sh28_cast_value(session, context, instruction, destination, left);
        } else if opcode == ir_op_short_begin() {
            sh28_copy(destination, left);
            bool skip = (d_instruction_text_is(context, instruction, "&&") && sh28_word(left) == 0) ||
                (d_instruction_text_is(context, instruction, "||") && sh28_word(left) != 0);
            if skip {
                while pc < context.instructions.length {
                    if read_record_field(context.instruction_data, pc, 2) == ir_op_short_end() &&
                        d_operand_value(context, pc, 0) == result { pc = pc + 1; break; }
                    pc = pc + 1;
                }
            }
        } else if opcode == ir_op_short_end() { sh28_copy(left, right); }
        else if opcode == ir_op_branch() || opcode == ir_op_branch_conditional() {
            usize argument = 0;
            if opcode == ir_op_branch_conditional() { argument = 2; if sh28_word(left) != 0 { argument = 1; } }
            usize target = read_record_field(context.operand_data, d_operand_first(context, instruction) + argument, 2);
            pc = sh28_block_first(context, target);
        } else if opcode == ir_op_call() {
            if read_record_field(context.instruction_detail, instruction, 0) == 9 {
                ok = sh38_eval_call(session, context, instruction, destination);
            } else if native_call_name_is(context, instruction, "saturating_add") || native_call_name_is(context, instruction, "saturating_sub") || native_call_name_is(context, instruction, "saturating_mul") {
                ok = sh28_eval_saturating(session, context, instruction, destination);
            } else if read_record_field(context.instruction_detail, instruction, 0) == 3 {
                ok = sh28_call_function(session, context, instruction, destination);
            } else { ok = sh28_hosted_call(session, context, instruction, destination); }
        }
        else if opcode == ir_op_scope_register() { ok = sh28_register_cleanup(session, context, instruction); }
        else if opcode == ir_op_return() {
            usize declared_result = native_representation_type(context, context.function_result);
            usize source_type = native_representation_type(context, read_record_field(left, 0, 2));
            ptr byte source = left;
            if read_record_field(context.type_data, declared_result, 0) != 12 && read_record_field(context.type_data, source_type, 0) != 13 { source = sh28_deref(left); }
            sh28_clone_value(session, context, returned, source, 0); write_record_field(returned, 0, 2, context.function_result); return session.valid;
        }
        else if opcode == ir_op_return_void() { return true; }
        else if opcode == ir_op_local_update_immediate() {
            usize operation = read_record_field(context.instruction_detail, instruction, 1);
            usize amount = read_record_field(context.instruction_detail, instruction, 2);
            usize kind = read_record_field(context.type_data, type_id, 0); usize word = sh28_word(left);
            if operation != 0 && operation != 5 { ok = false; }
            else if kind == 2 {
                i64 number = sh28_signed(word); i64 delta = cast(i64, amount);
                i64 maximum = 9223372036854775807; i64 minimum = -maximum - 1;
                if (operation == 0 && number > maximum - delta) || (operation == 5 && number < minimum + delta) { ok = false; }
                else { if operation == 0 { word = sh28_bits(number + delta); } else { word = sh28_bits(number - delta); } }
            } else {
                if (operation == 0 && word > ~cast(usize, 0) - amount) || (operation == 5 && word < amount) { ok = false; }
                else { if operation == 0 { word = word + amount; } else { word = word - amount; } }
            }
            if ok { ok = sh28_integer_fits(context, type_id, word); }
            if ok { write_record_field(sh28_deref(left), 0, 0, word); write_record_field(destination, 0, 0, word); }
        }
        else if opcode == ir_op_target_fault() { ok = false; }
        else { ok = sh28_eval_composite(session, context, instruction, destination, left, right); }
        if !ok || !session.valid || !session.output.ok {
            if session.diagnostic.length == 0 {
                d_put(session.diagnostic, "error[SH28-RUNTIME]: operation failed: ");
                d_put(session.diagnostic, ir_opcode_text(opcode));
                sh28_eval_diagnostic_position(session,context,context.source_record,position,resolution_span_length(span));
            } else if opcode == ir_op_call() && read_record_field(context.instruction_detail, instruction, 0) == 3 {
                d_put(session.diagnostic, "\ncalled from");
                sh28_eval_diagnostic_position(session, context, context.source_record, position, resolution_span_length(span));
            }
            return false;
        }
        if session.depth == 0 && session.expression_start != 0 && position >= session.expression_start {
            if result != 0 && type_id != semantic_type_void() {
                session.result_value = result; session.result_type = type_id;
            } else if opcode == ir_op_call() {
                session.result_value = 0; session.result_type = semantic_type_void();
            }
        }
    }
    return session.valid;
}
unsafe bool sh28_session_execute(ref Sh28Session session) {
    if !session.ready || !session.valid { return false; }
    session.ready = false; session.steps = 0; session.result_value = 0; session.result_type = 0;
    ptr byte returned = sh28_value(session, 0);
    bool ok = sh28_eval_ir(session, session.context, session.cell_start, returned);
    if !ok { session.valid = false; sh28_session_cleanup(session, 0); return false; }
    session.value_high_water = session.context.next_value;
    session.committed_end = session.source.length - 2;
    d_put(session.declarations, d_buffer_text(session.pending_declarations));
    d_put(session.statements, d_buffer_text(session.pending_statements));
    return true;
}
