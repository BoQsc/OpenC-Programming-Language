import system.memory;
import system.text;

// Retain immutable symbol/detail rows and bounded writable type slack rather
// than carrying source-sized spare semantic arenas between cells.
unsafe void sh28_compact_semantics(ref IrContext context) {
    usize type_capacity = context.types.length * 2 + 64;
    if type_capacity >= context.types.capacity { return; }
    ptr byte types = memory.alloc(type_capacity * record_stride());
    ptr byte symbols = memory.alloc((context.symbols.length + 1) * record_stride());
    ptr byte details = memory.alloc((context.symbols.length + 1) * record_stride());
    ptr byte aggregates = memory.alloc((type_capacity + 1) * size_of(usize));
    ptr byte sizes = memory.alloc((type_capacity + 1) * size_of(usize));
    ptr byte alignments = memory.alloc((type_capacity + 1) * size_of(usize));
    ptr byte states = memory.alloc((type_capacity + 1) * size_of(usize));
    if types == null || symbols == null || details == null || aggregates == null || sizes == null || alignments == null || states == null {
        memory.free(types); memory.free(symbols); memory.free(details); memory.free(aggregates);
        memory.free(sizes); memory.free(alignments); memory.free(states); return;
    }
    resolution_copy_records(types, context.type_data, context.types.length);
    resolution_copy_records(symbols, context.symbol_data, context.symbols.length);
    resolution_copy_records(details, context.detail_data, context.symbols.length);
    usize index = 0;
    while index <= type_capacity {
        usize aggregate = 0; usize size = 0; usize alignment = 0; usize state = 0;
        if index < context.types.length {
            aggregate = read_usize(context.type_aggregate_symbols, index * size_of(usize));
            size = read_usize(context.native_layout_size_cache, index * size_of(usize));
            alignment = read_usize(context.native_layout_alignment_cache, index * size_of(usize));
            state = read_usize(context.native_layout_state_cache, index * size_of(usize));
        }
        write_usize(aggregates, index * size_of(usize), aggregate); write_usize(sizes, index * size_of(usize), size);
        write_usize(alignments, index * size_of(usize), alignment); write_usize(states, index * size_of(usize), state);
        index = index + 1;
    }
    memory.free(context.type_data); memory.free(context.symbol_data); memory.free(context.detail_data);
    memory.free(context.type_aggregate_symbols); memory.free(context.native_layout_size_cache);
    memory.free(context.native_layout_alignment_cache); memory.free(context.native_layout_state_cache);
    context.type_data = ir_pointer_alias(types); context.types.capacity = type_capacity;
    context.symbol_data = ir_pointer_alias(symbols); context.detail_data = ir_pointer_alias(details);
    context.symbols.capacity = context.symbols.length;
    context.type_aggregate_symbols = ir_pointer_alias(aggregates);
    context.native_layout_size_cache = ir_pointer_alias(sizes); context.native_layout_alignment_cache = ir_pointer_alias(alignments);
    context.native_layout_state_cache = ir_pointer_alias(states);
}
