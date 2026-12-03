import system.memory;
import system.text;

// Propagate the shared frontend's error type without quadratic parent scans.
// This pass does not resolve or type names independently of ir_node_type.
unsafe usize sh28_validate_typed_names(ref IrContext context) {
    usize length = text.byte_length(context.source);
    ptr byte spans = memory.alloc(length + 1);
    ptr byte callees = memory.alloc(context.syntax.length + 1);
    if spans == null || callees == null { memory.free(spans); memory.free(callees); return 1; }
    usize index = 0;
    while index <= length { *(spans + index) = cast(byte, 0); index = index + 1; }
    index = 0;
    while index <= context.syntax.length { *(callees + index) = cast(byte, 0); index = index + 1; }
    index = 0;
    while index < context.syntax.length {
        usize kind = read_record_field(context.syntax_data, index, 0);
        usize start = read_record_field(context.syntax_data, index, 1);
        if kind == 1 || kind == 26 {
            usize end = start + read_record_field(context.syntax_data, index, 2);
            while start < end && start <= length { *(spans + start) = cast(byte, 1); start = start + 1; }
        } else if kind == 38 {
            usize callee = read_record_field(context.syntax_data, index, 3);
            if callee < context.syntax.length { *(callees + callee) = cast(byte, 1); }
        } else if kind == 48 && start <= length { *(spans + start) = cast(byte, 1); }
        index = index + 1;
    }
    usize errors = 0; index = 0;
    while index < context.name_count {
        usize node = read_usize(context.name_nodes, index * size_of(usize));
        usize start = read_record_field(context.syntax_data, node, 1);
        if read_record_field(context.syntax_data, node, 0) == 27 && start <= length && cast(u8, *(spans + start)) == 0 && cast(u8, *(callees + node)) == 0 &&
            ir_node_type(context, node, semantic_type_error()) == semantic_type_error() { errors = errors + 1; }
        index = index + 1;
    }
    memory.free(spans); memory.free(callees); return errors;
}
