import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

// Consume already-resolved assignment facts and publish one checked local
// mutation instead of reconstructing four generic IR operations.
unsafe bool ir_try_compact_update(ref IrContext context, usize node,
    usize left_node, usize right_node, usize destination,
    usize expected_type, usize assignment_type, ref usize result) {
    if !context.native_compact_updates || destination == 0 ||
        expected_type != assignment_type || expected_type >= context.types.length ||
        read_record_field(context.syntax_data, left_node, 0) != 27 ||
        read_record_field(context.syntax_data, right_node, 0) != 36 {
        return false;
    }
    usize type_kind = read_record_field(context.type_data, expected_type, 0);
    if type_kind != 2 && type_kind != 3 { return false; }
    usize symbol = ir_resolve_name(context, left_node);
    if symbol >= context.symbols.length { return false; }
    usize symbol_kind = read_record_field(context.symbol_data, symbol, 0);
    if (symbol_kind != resolution_symbol_parameter() &&
        symbol_kind != resolution_symbol_variable()) ||
        read_record_field(context.detail_data, symbol, 3) != 0 ||
        read_record_field(context.symbol_data, symbol, 4) != expected_type {
        return false;
    }
    usize operation = 8;
    if flow_node_operator(context.source, context.syntax_data, right_node, "+") { operation = 0; }
    else if flow_node_operator(context.source, context.syntax_data, right_node, "-") { operation = 5; }
    if operation == 8 { return false; }
    usize operator_start = read_record_field(context.syntax_data, right_node, 3);
    usize operator_length = read_record_field(context.syntax_data, right_node, 4);
    usize input = ir_left_expression(context, right_node, operator_start);
    usize literal = ir_right_expression(context, right_node, operator_start + operator_length);
    if literal >= context.syntax.length || input >= context.syntax.length ||
        read_record_field(context.syntax_data, literal, 0) != 29 { return false; }
    if read_record_field(context.syntax_data, input, 0) == 36 &&
        flow_node_operator(context.source, context.syntax_data, input, "*") &&
        ir_node_type(context, input, semantic_type_error()) == expected_type {
        usize multiply_start = read_record_field(context.syntax_data, input, 3);
        usize multiply_length = read_record_field(context.syntax_data, input, 4);
        usize one_node = ir_right_expression(context, input, multiply_start + multiply_length);
        if one_node < context.syntax.length && read_record_field(context.syntax_data, one_node, 0) == 29 {
            ResolutionInteger one = resolution_parse_integer(context.source,
                read_record_field(context.syntax_data, one_node, 1),
                read_record_field(context.syntax_data, one_node, 2));
            if one.valid && one.value == 1 {
                input = ir_left_expression(context, input, multiply_start);
            }
        }
    }
    if read_record_field(context.syntax_data, input, 0) != 27 ||
        ir_resolve_name(context, input) != symbol ||
        ir_node_type(context, input, semantic_type_error()) != expected_type {
        return false;
    }
    ResolutionInteger amount = resolution_parse_integer(context.source,
        read_record_field(context.syntax_data, literal, 1),
        read_record_field(context.syntax_data, literal, 2));
    if !amount.valid || amount.value < 0 || amount.value > 127 { return false; }
    usize first = context.operands.length;
    ir_operand_empty(context, destination);
    result = ir_emit_value(context, ir_op_local_update_immediate(),
        expected_type, node, 9, operation, cast(usize, amount.value), first, 1);
    return true;
}

unsafe usize ir_lower_binary(
    ref IrContext context,
    usize node,
    usize expected,
    usize kind,
    usize start,
    usize length,
    usize type_id
) {
    if kind == 36 {
        usize operator_start = read_record_field(context.syntax_data, node, 3);
        usize operator_length = read_record_field(context.syntax_data, node, 4);
        usize left_node = ir_left_expression(
            context, node, operator_start
        );
        usize right_node = ir_right_expression(
            context, node, operator_start + operator_length
        );
        usize operand_expected = ir_node_type(
            context, left_node, semantic_type_error()
        );
        operand_expected = resolution_value_read_type(context.type_data, operand_expected, semantic_type_void());
        ResolutionInteger left_integer = acceptance_integer_value(
            context, left_node
        );
        if left_integer.valid {
            ResolutionInteger right_integer = acceptance_integer_value(
                context, right_node
            );
            if !right_integer.valid {
                usize right_type = ir_node_type(
                    context, right_node, semantic_type_error()
                );
                right_type = resolution_value_read_type(context.type_data, right_type, semantic_type_void());
                usize right_node_kind = read_record_field(
                    context.syntax_data, right_node, 0
                );
                if right_node_kind != 29 &&
                    right_type < context.types.length {
                    usize right_type_kind = read_record_field(
                        context.type_data, right_type, 0
                    );
                    if right_type_kind == 2 || right_type_kind == 3 ||
                        right_type_kind == 4 || right_type_kind == 6 ||
                        right_type_kind == 9 {
                        operand_expected = right_type;
                    }
                } else if expected < context.types.length {
                    usize expected_kind = read_record_field(
                        context.type_data, expected, 0
                    );
                    if expected_kind == 2 || expected_kind == 3 ||
                        expected_kind == 4 || expected_kind == 6 ||
                        expected_kind == 9 {
                        operand_expected = expected;
                    }
                }
            }
        }
        usize left = ir_lower_node(
            context, left_node, operand_expected, 0
        );
        // Multiplication by the integer identity cannot overflow and the
        // literal has no effects. Keep the left value instead of emitting a
        // constant, a checked multiply, and another stack-backed SSA value.
        if type_id < context.types.length &&
            ir_node_type(context, left_node, semantic_type_error()) == type_id &&
            (read_record_field(context.type_data, type_id, 0) == 2 ||
             read_record_field(context.type_data, type_id, 0) == 3) &&
            read_record_field(context.syntax_data, right_node, 0) == 29 &&
            flow_node_operator(context.source, context.syntax_data, node, "*") {
            ResolutionInteger identity = resolution_parse_integer(
                context.source,
                read_record_field(context.syntax_data, right_node, 1),
                read_record_field(context.syntax_data, right_node, 2)
            );
            if identity.valid && identity.value == 1 { return left; }
        }
        bool short_circuit = flow_node_operator(
            context.source, context.syntax_data, node, "&&"
        ) || flow_node_operator(
            context.source, context.syntax_data, node, "||"
        );
        if short_circuit {
            usize short_first = context.operands.length;
            ir_operand_empty(context, left);
            usize result = ir_emit_value(
                context, ir_op_short_begin(), semantic_type_bool(), node,
                1, operator_start, operator_length, short_first, 1
            );
            usize short_right = ir_lower_node(
                context, right_node, semantic_type_bool(), 0
            );
            short_first = context.operands.length;
            ir_operand_empty(context, result);
            ir_operand_empty(context, short_right);
            ir_emit_void(
                context, ir_op_short_end(), node,
                1, operator_start, operator_length, short_first, 2
            );
            return result;
        }
        usize right_expected = operand_expected;
        usize right_kind = read_record_field(
            context.syntax_data, right_node, 0
        );
        if right_kind == 30 || right_kind == 33 {
            right_expected = semantic_type_error();
        }
        usize right = ir_lower_node(
            context, right_node, right_expected, 0
        );
        bool pointer_fault = ir_pointer_binary_fault(
            context, node, left_node, right_node
        );
        if pointer_fault {
            ir_emit_void(
                context, ir_op_target_fault(), node,
                2, 11, 0, context.operands.length, 0
            );
            return ir_emit_value(
                context, ir_op_nop(), type_id, node,
                2, 10, 0, context.operands.length, 0
            );
        }
        usize first = context.operands.length;
        ir_operand_empty(context, left);
        ir_operand_empty(context, right);
        usize opcode = ir_op_binary();
        if flow_node_operator(context.source, context.syntax_data, node, "==") ||
            flow_node_operator(context.source, context.syntax_data, node, "!=") ||
            flow_node_operator(context.source, context.syntax_data, node, "<") ||
            flow_node_operator(context.source, context.syntax_data, node, "<=") ||
            flow_node_operator(context.source, context.syntax_data, node, ">") ||
            flow_node_operator(context.source, context.syntax_data, node, ">=") {
            opcode = ir_op_compare();
        }
        return ir_emit_value(
            context, opcode, type_id, node,
            1, operator_start, operator_length, first, 2
        );
    }
    if kind == 37 {
        usize operator_start = read_record_field(context.syntax_data, node, 3);
        usize operator_length = read_record_field(context.syntax_data, node, 4);
        usize left_node = ir_left_expression(
            context, node, operator_start
        );
        usize right_node = ir_right_expression(
            context, node, operator_start + operator_length
        );
        usize destination = ir_lower_node(
            context, left_node, semantic_type_error(), 1
        );
        usize expected_type = ir_node_type(
            context, left_node, semantic_type_error()
        );
        if expected_type < context.types.length && read_record_field(
            context.type_data, expected_type, 0
        ) == 12 { expected_type = ir_type_element(context, expected_type); }
        bool compound = operator_length > 1;
        usize compact_result = 0;
        if !compound && context.native_compact_updates && ir_try_compact_update(
            context, node, left_node, right_node, destination,
            expected_type, type_id, compact_result
        ) {
            return compact_result;
        }
        usize previous = 0;
        if compound {
            // The address is already evaluated. Snapshot its old value before
            // the RHS, which may call functions or mutate the same binding.
            usize left_kind = read_record_field(context.syntax_data, left_node, 0);
            if left_kind == 35 && flow_node_operator(
                context.source, context.syntax_data, left_node, "*"
            ) {
                usize child = ir_right_expression(
                    context, left_node,
                    read_record_field(context.syntax_data, left_node, 3) +
                    read_record_field(context.syntax_data, left_node, 4)
                );
                // This may emit an alignment branch using the pointer SSA
                // value. Finish that guard before publishing load operands.
                if ir_pointer_deref_fault(context, child) {
                    ir_emit_void(
                        context, ir_op_target_fault(), left_node,
                        2, 12, 0, context.operands.length, 0
                    );
                }
                // A raw pointer value denotes the storage; a normal load
                // copies the pointer itself, so use the existing deref op.
                usize load_first = context.operands.length;
                ir_operand_empty(context, destination);
                previous = ir_emit_value(
                    context, ir_op_unary(), expected_type, left_node,
                    1, read_record_field(context.syntax_data, left_node, 3),
                    1, load_first, 1
                );
            } else {
                usize load_first = context.operands.length;
                ir_operand_empty(context, destination);
                previous = ir_emit_value(
                    context, ir_op_load(), expected_type, left_node,
                    0, 0, 0, load_first, 1
                );
            }
        }
        // The explicit value context also materializes a ref RHS exactly
        // once; loading again here would dereference the scalar result.
        usize value = ir_lower_node(context, right_node, expected_type, 0);
        if compound {
            usize operation_first = context.operands.length;
            ir_operand_empty(context, previous);
            ir_operand_empty(context, value);
            // Every grammar operator is the corresponding binary operator
            // followed by '=' (including the three-byte shift assignments).
            value = ir_emit_value(
                context, ir_op_binary(), expected_type, node,
                1, operator_start, operator_length - 1, operation_first, 2
            );
        }
        usize first = context.operands.length;
        usize immediate = 0;
        if read_record_field(context.syntax_data, left_node, 0) == 39 ||
            read_record_field(context.syntax_data, left_node, 0) == 40 ||
            (read_record_field(context.syntax_data, left_node, 0) == 35 &&
             flow_node_operator(
                context.source, context.syntax_data, left_node, "*"
             )) || flow_span_has_byte(
                context.source,
                read_record_field(context.syntax_data, left_node, 1),
                read_record_field(context.syntax_data, left_node, 2), 46
             ) { immediate = 3; }
        if immediate == 3 { immediate = 4; }
        ir_add_operand(context, destination, immediate, 0, 0);
        ir_operand_empty(context, value);
        ir_emit_void(context, ir_op_store(), node, 0, 0, 0, first, 2);
        return value;
    }
    return 0;
}
