import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

unsafe usize ir_lower_node(
    ref IrContext context,
    usize node,
    usize expected,
    usize mode
) {
    if node >= context.syntax.length { return 0; }
    usize kind = read_record_field(context.syntax_data, node, 0);
    usize start = read_record_field(context.syntax_data, node, 1);
    usize length = read_record_field(context.syntax_data, node, 2);
    if mode != 0 {
        return ir_lower_mode(
            context, node, expected, mode, kind, start, length
        );
    }
    usize type_id = ir_node_type(context, node, expected);
    if kind == 36 || (kind == 35 && !flow_node_operator(context.source, context.syntax_data, node, "&") &&
        !flow_node_operator(context.source, context.syntax_data, node, "*")) {
        type_id = resolution_value_read_type(context.type_data, type_id, semantic_type_void());
    }
    usize value = 0;
    if kind <= 35 {
        value = ir_lower_primary(
            context, node, expected, kind, start, length, type_id
        );
    } else if kind <= 37 {
        value = ir_lower_binary(
            context, node, expected, kind, start, length, type_id
        );
    } else if kind <= 41 {
        value = ir_lower_call_range(
            context, node, expected, kind, start, length, type_id
        );
    } else if kind <= 47 {
        value = ir_lower_conversion(
            context, node, expected, kind, start, length, type_id
        );
    } else {
        value = ir_lower_construct(context, node, expected, kind, start, length, type_id);
    }
    // Materialize the referent in explicit value contexts. Address/borrow
    // modes returned above; unknown contexts keep the original identity.
    // Equal types cannot require a ref-to-value conversion. Most arithmetic
    // operands take this path; inspect expected-type metadata only for refs.
    if type_id == expected { return value; }
    if value != 0 && type_id < context.types.length &&
        read_record_field(context.type_data, type_id, 0) == 12 &&
        kind != 51 && expected != semantic_type_error() &&
        expected < context.types.length &&
        read_record_field(context.type_data, expected, 0) != 12 {
        usize element = ir_type_element(context, type_id);
        if !semantic_type_resource(context.type_data, element) {
            usize first = context.operands.length; ir_operand_empty(context, value);
            value = ir_emit_value(context, ir_op_load(), element, node, 0, 0, 0, first, 1);
            if element != expected && resolution_lossless(context.type_data, element, expected) &&
                (read_record_field(context.type_data, element, 0) == 2 || read_record_field(context.type_data, element, 0) == 3 ||
                 read_record_field(context.type_data, element, 0) == 4 || read_record_field(context.type_data, element, 0) == 6) &&
                (read_record_field(context.type_data, expected, 0) == 2 || read_record_field(context.type_data, expected, 0) == 3 ||
                 read_record_field(context.type_data, expected, 0) == 4 || read_record_field(context.type_data, expected, 0) == 6) {
                first = context.operands.length; ir_operand_empty(context, value);
                value = ir_emit_value(context, ir_op_cast(), expected, node, 0, 0, 0, first, 1);
            }
        }
    }
    return value;
}
