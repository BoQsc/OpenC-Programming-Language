import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

void acceptance_report_count(
    text category,
    usize source_record,
    usize count
) {
    if count == 0 { return; }
    io.print("ACCEPTANCE_ERROR ");
    io.print(category);
    io.print(" ");
    io.print(source_record);
    io.print(" ");
    io.println(count);
}

unsafe void acceptance_report_source_count(
    ref IrContext context,
    text category,
    usize count
) {
    if context.suppress_acceptance_diagnostics { return; }
    acceptance_report_count(category, context.source_record, count);
}

unsafe void acceptance_report_node(
    ref IrContext context,
    text category,
    text reason,
    usize node
) {
    usize start = 0; usize length = 0;
    if node < context.syntax.length {
        start = read_record_field(context.syntax_data, node, 1);
        length = read_record_field(context.syntax_data, node, 2);
    }
    acceptance_report_span(context, category, reason, context.source_record, start, length);
}

// Some project-wide checks compare declarations from different source units.
// Their symbol records retain the actual source/name span, independently of
// the current source context's syntax arena.
unsafe void acceptance_report_span(ref IrContext context, text category, text reason,
    usize source_record, usize start, usize length) {
    if context.acceptance_diagnostic_sink != null {
        acceptance_capture_span(*reinterpret(ptr DBuffer, context.acceptance_diagnostic_sink), source_record, start, length, category, reason);
        return;
    }
    if context.suppress_acceptance_diagnostics { return; }
    io.print("ACCEPTANCE_DETAIL ");
    io.print(category);
    io.print(" ");
    io.print(reason);
    io.print(" ");
    io.print(source_record);
    io.print(" ");
    io.print(start);
    io.print(" ");
    io.println(length);
}

unsafe void acceptance_mask_external_declarations(ref IrContext context) {
    usize declaration = 0;
    while declaration < context.syntax.length {
        if read_record_field(context.syntax_data, declaration, 0) == 2 {
            usize start = read_record_field(
                context.syntax_data, declaration, 1
            );
            if starts_with_ascii(context.source, start, "external") {
                usize child = 0;
                while child < context.syntax.length {
                    if child == declaration || semantic_node_contains(
                        context.syntax_data, declaration, child
                    ) {
                        write_record_field(
                            context.syntax_data, child, 0, 0
                        );
                    }
                    child = child + 1;
                }
            }
        }
        declaration = declaration + 1;
    }
}

unsafe void acceptance_capture_record(ref DBuffer destination, ref IrContext context, text category, text reason, usize node) {
    usize start = 0; usize length = 0;
    if node < context.syntax.length { start = read_record_field(context.syntax_data,node,1); length = read_record_field(context.syntax_data,node,2); }
    acceptance_capture_span(destination, context.source_record, start, length, category, reason);
}

unsafe void acceptance_capture_span(ref DBuffer destination, usize source_record,
    usize start, usize length, text category, text reason) {
    if destination.length + 56 > destination.capacity { destination.ok = false; return; }
    pe32_put_u64(destination, cast(u64, source_record));
    pe32_put_u64(destination, cast(u64, start)); pe32_put_u64(destination, cast(u64, length));
    ptr byte category_bits = reinterpret(ptr byte, &category); ptr byte reason_bits = reinterpret(ptr byte, &reason);
    pe32_put_u64(destination, cast(u64, read_usize(category_bits,0))); pe32_put_u64(destination, cast(u64, read_usize(category_bits,8)));
    pe32_put_u64(destination, cast(u64, read_usize(reason_bits,0))); pe32_put_u64(destination, cast(u64, read_usize(reason_bits,8)));
}
