import system.memory;
import system.text;

struct Sh38VmCache {
    ptr byte module_data;
    ptr byte source_data;
    ptr byte type_data;
    ptr byte symbol_data;
    ptr byte detail_data;
    ptr byte sources;
    ptr byte functions;
    usize source_count;
    usize symbol_count;
    usize bytes;
    usize hits;
    usize misses;
    usize source_prepares;
    usize function_lowers;
}

unsafe bool sh38_vm_cache_matches(ptr byte owner, ref IrContext context) {
    if owner == null { return false; }
    ref Sh38VmCache cache = *reinterpret(ptr Sh38VmCache, owner);
    return cache.module_data == context.module_data && cache.source_data == context.source_data &&
        cache.type_data == context.type_data && cache.symbol_data == context.symbol_data &&
        cache.detail_data == context.detail_data && cache.symbol_count == context.symbols.length;
}

unsafe ptr byte sh38_vm_cache_create(ref Sh28Session session, ref IrContext base) {
    if session.modules_state == null { return null; }
    ref Sh28EvalModules modules = *reinterpret(ptr Sh28EvalModules, session.modules_state);
    usize count = modules.source_count + base.symbols.length;
    if count > 1048576 { return null; }
    usize bytes = size_of(Sh38VmCache) + count * size_of(usize);
    if bytes > 16777216 { return null; }
    ptr byte owner = memory.alloc(bytes);
    if owner == null { return null; }
    *reinterpret(ptr Sh38VmCache, owner) = Sh38VmCache{
        module_data = base.module_data, source_data = base.source_data, type_data = base.type_data,
        symbol_data = base.symbol_data, detail_data = base.detail_data,
        sources = ir_pointer_alias(owner) + size_of(Sh38VmCache),
        functions = ir_pointer_alias(owner) + size_of(Sh38VmCache) + modules.source_count * size_of(usize),
        source_count = modules.source_count, symbol_count = base.symbols.length,
        bytes = bytes, hits = 0, misses = 0, source_prepares = 0, function_lowers = 0
    };
    usize index = 0;
    while index < count {
        write_usize(owner + size_of(Sh38VmCache), index * size_of(usize), 0);
        index = index + 1;
    }
    return owner;
}

unsafe void sh38_vm_cache_destroy(ptr byte owner) {
    if owner == null { return; }
    ref Sh38VmCache cache = *reinterpret(ptr Sh38VmCache, owner);
    usize index = 0;
    while index < cache.symbol_count {
        usize address = read_usize(cache.functions, index * size_of(usize));
        if address != 0 { memory.free(resolution_pointer_decode(address)); }
        index = index + 1;
    }
    index = 0;
    while index < cache.source_count {
        usize address = read_usize(cache.sources, index * size_of(usize));
        if address != 0 { memory.free(resolution_pointer_decode(address)); }
        index = index + 1;
    }
    memory.free(owner);
}

unsafe void sh38_vm_cache_reset(ref Sh28Session session) {
    sh38_vm_cache_destroy(session.function_cache);
    session.function_cache = null;
}

unsafe ptr byte sh38_vm_cache_copy(ptr byte owner, ref usize cursor, ptr byte source, usize bytes) {
    if source == null || bytes == 0 { return null; }
    usize offset = cursor;
    cursor = offset + bytes;
    if owner == null { return null; }
    ptr byte destination = owner + offset;
    usize index = 0;
    while index < bytes {
        write_usize(destination, index, read_usize(source, index));
        index = index + size_of(usize);
    }
    return destination;
}

unsafe IrContext sh38_vm_cache_source_copy(ref IrContext source, ptr byte owner, ref usize cursor) {
    IrContext compact = sh28_context_clone(source);
    usize nodes = (source.syntax.length + 1) * size_of(usize);
    usize positions = (text.byte_length(source.source) + 1) * size_of(usize);
    usize symbols = (source.symbols.length + 1) * size_of(usize);
    compact.token_data = sh38_vm_cache_copy(owner, cursor, source.token_data, source.tokens.length * record_stride());
    compact.syntax_data = sh38_vm_cache_copy(owner, cursor, source.syntax_data, source.syntax.length * record_stride());
    compact.name_cache = sh38_vm_cache_copy(owner, cursor, source.name_cache, nodes);
    compact.call_cache = sh38_vm_cache_copy(owner, cursor, source.call_cache, nodes);
    compact.call_argument_first = sh38_vm_cache_copy(owner, cursor, source.call_argument_first, nodes);
    compact.call_argument_last = sh38_vm_cache_copy(owner, cursor, source.call_argument_last, nodes);
    compact.argument_next = sh38_vm_cache_copy(owner, cursor, source.argument_next, nodes);
    compact.type_cache = sh38_vm_cache_copy(owner, cursor, source.type_cache, nodes);
    compact.resolved_type_ref_cache = sh38_vm_cache_copy(owner, cursor, source.resolved_type_ref_cache, nodes);
    compact.left_expression_cache = sh38_vm_cache_copy(owner, cursor, source.left_expression_cache, nodes);
    compact.right_expression_cache = sh38_vm_cache_copy(owner, cursor, source.right_expression_cache, nodes);
    compact.block_parent_cache = sh38_vm_cache_copy(owner, cursor, source.block_parent_cache, nodes);
    compact.control_parent_cache = sh38_vm_cache_copy(owner, cursor, source.control_parent_cache, nodes);
    compact.statement_nodes = sh38_vm_cache_copy(owner, cursor, source.statement_nodes, nodes);
    compact.block_statement_first = sh38_vm_cache_copy(owner, cursor, source.block_statement_first, nodes);
    compact.statement_next = sh38_vm_cache_copy(owner, cursor, source.statement_next, nodes);
    compact.control_block_first = sh38_vm_cache_copy(owner, cursor, source.control_block_first, nodes);
    compact.block_next = sh38_vm_cache_copy(owner, cursor, source.block_next, nodes);
    compact.control_child_first = sh38_vm_cache_copy(owner, cursor, source.control_child_first, nodes);
    compact.control_child_next = sh38_vm_cache_copy(owner, cursor, source.control_child_next, nodes);
    compact.initializer_field_first = sh38_vm_cache_copy(owner, cursor, source.initializer_field_first, nodes);
    compact.initializer_field_next = sh38_vm_cache_copy(owner, cursor, source.initializer_field_next, nodes);
    compact.initializer_field_owner = sh38_vm_cache_copy(owner, cursor, source.initializer_field_owner, nodes);
    compact.array_element_first = sh38_vm_cache_copy(owner, cursor, source.array_element_first, nodes);
    compact.array_element_next = sh38_vm_cache_copy(owner, cursor, source.array_element_next, nodes);
    compact.block_nodes = sh38_vm_cache_copy(owner, cursor, source.block_nodes, nodes);
    compact.control_nodes = sh38_vm_cache_copy(owner, cursor, source.control_nodes, nodes);
    compact.expression_nodes = sh38_vm_cache_copy(owner, cursor, source.expression_nodes, nodes);
    compact.call_nodes = sh38_vm_cache_copy(owner, cursor, source.call_nodes, nodes);
    compact.expression_start_heads = sh38_vm_cache_copy(owner, cursor, source.expression_start_heads, positions);
    compact.expression_start_next = sh38_vm_cache_copy(owner, cursor, source.expression_start_next, nodes);
    compact.expression_next_start = sh38_vm_cache_copy(owner, cursor, source.expression_next_start, positions);
    compact.function_at_position = sh38_vm_cache_copy(owner, cursor, source.function_at_position, positions);
    compact.name_nodes = sh38_vm_cache_copy(owner, cursor, source.name_nodes, nodes);
    compact.type_ref_nodes = sh38_vm_cache_copy(owner, cursor, source.type_ref_nodes, nodes);
    compact.declaration_symbol_cache = sh38_vm_cache_copy(owner, cursor, source.declaration_symbol_cache, nodes);
    compact.top_symbols = sh38_vm_cache_copy(owner, cursor, source.top_symbols, symbols);
    compact.local_values = sh38_vm_cache_copy(owner, cursor, source.local_values, symbols);
    compact.break_data = sh38_vm_cache_copy(owner, cursor, source.break_data, nodes);
    compact.continue_data = sh38_vm_cache_copy(owner, cursor, source.continue_data, nodes);
    compact.spelling_cache = null;
    compact.spelling_cache_capacity = 0;
    compact.profile_type_seen = null;
    compact.profile_type_queries_enabled = false;
    compact.block_data = null;
    compact.instruction_data = null;
    compact.instruction_detail = null;
    compact.operand_data = null;
    compact.blocks = PackedBuffer{length = 0, capacity = 0};
    compact.instructions = PackedBuffer{length = 0, capacity = 0};
    compact.operands = PackedBuffer{length = 0, capacity = 0};
    compact.tokens.capacity = compact.tokens.length;
    compact.syntax.capacity = compact.syntax.length;
    compact.acceptance_diagnostic_sink = null;
    return compact;
}

unsafe bool sh38_vm_cache_source(ref Sh28Session session, ref IrContext base,
    ref Sh38VmCache cache, usize source_record, ref IrContext source) {
    if source_record >= cache.source_count { return false; }
    if source_record == session.context.source_record {
        source = sh28_context_clone(session.context);
        source.types = base.types;
        return true;
    }
    usize address = read_usize(cache.sources, source_record * size_of(usize));
    if address != 0 {
        source = sh28_context_clone(*reinterpret(ptr IrContext, resolution_pointer_decode(address)));
        source.types = base.types;
        return true;
    }
    IrContext prepared = sh28_eval_modules_context(session, base, source_record);
    if prepared.syntax_data == null { return false; }
    usize bytes = size_of(IrContext);
    IrContext measured = sh38_vm_cache_source_copy(prepared, null, bytes);
    if bytes > 16777216 - cache.bytes {
        c_release_source_context(prepared, null); return false;
    }
    ptr byte owner = memory.alloc(bytes);
    if owner == null { c_release_source_context(prepared, null); return false; }
    usize cursor = size_of(IrContext);
    IrContext compact = sh38_vm_cache_source_copy(prepared, owner, cursor);
    *reinterpret(ptr IrContext, owner) = compact;
    c_release_source_context(prepared, null);
    write_usize(cache.sources, source_record * size_of(usize), resolution_pointer_encode(owner));
    cache.bytes = cache.bytes + bytes;
    cache.source_prepares = cache.source_prepares + 1;
    source = sh28_context_clone(compact);
    source.types = base.types;
    return true;
}

unsafe void sh38_vm_cache_free_ir(ref IrContext function) {
    memory.free(function.block_data);
    memory.free(function.instruction_data);
    memory.free(function.instruction_detail);
    memory.free(function.operand_data);
    memory.free(function.local_values);
}

unsafe bool sh38_vm_cache_context(ref Sh28Session session, ref IrContext base,
    usize source_record, ref IrContext source) {
    if !sh38_vm_cache_matches(session.function_cache, base) { return false; }
    ref Sh38VmCache cache = *reinterpret(ptr Sh38VmCache, session.function_cache);
    return sh38_vm_cache_source(session, base, cache, source_record, source);
}

unsafe bool sh38_vm_cache_get(ref Sh28Session session, ref IrContext base,
    usize target, ref IrContext function) {
    if target >= base.symbols.length { return false; }
    if !sh38_vm_cache_matches(session.function_cache, base) {
        if session.function_cache != null || !session.has_context ||
            base.module_data != session.context.module_data || base.symbol_data != session.context.symbol_data ||
            base.source_data != session.context.source_data || base.type_data != session.context.type_data ||
            base.detail_data != session.context.detail_data { return false; }
        session.function_cache = sh38_vm_cache_create(session, base);
        if session.function_cache == null { return false; }
    }
    ref Sh38VmCache cache = *reinterpret(ptr Sh38VmCache, session.function_cache);
    usize address = read_usize(cache.functions, target * size_of(usize));
    if address != 0 {
        function = sh28_context_clone(*reinterpret(ptr IrContext, resolution_pointer_decode(address)));
        function.types = base.types;
        cache.hits = cache.hits + 1;
        return true;
    }
    cache.misses = cache.misses + 1;
    CExternalLinkSpan link = c_external_link_span(base, target);
    if link.found { return false; }
    IrContext source = sh28_context_clone(base);
    usize source_record = read_record_field(base.symbol_data, target, 1);
    if !sh38_vm_cache_source(session, base, cache, source_record, source) { return false; }
    usize node = read_record_field(base.detail_data, target, 1);
    usize body = ir_largest_direct_block(source, node);
    if body >= source.syntax.length || byte_at_or_zero(source.source, read_record_field(source.syntax_data, body, 1)) != 123 { return false; }
    IrContext lowered = sh28_context_clone(source);
    lowered.next_value = 1;
    lowered.blocks = PackedBuffer{length = 0, capacity = source.syntax.length + 32};
    lowered.instructions = PackedBuffer{length = 0, capacity = source.syntax.length * 3 + 64};
    lowered.operands = PackedBuffer{length = 0, capacity = source.syntax.length * 4 + 64};
    lowered.block_data = memory.alloc(lowered.blocks.capacity * record_stride());
    lowered.instruction_data = memory.alloc(lowered.instructions.capacity * record_stride());
    lowered.instruction_detail = memory.alloc(lowered.instructions.capacity * record_stride());
    lowered.operand_data = memory.alloc(lowered.operands.capacity * record_stride());
    lowered.local_values = memory.alloc((base.symbols.length + 1) * size_of(usize));
    if lowered.block_data == null || lowered.instruction_data == null || lowered.instruction_detail == null || lowered.operand_data == null || lowered.local_values == null {
        sh38_vm_cache_free_ir(lowered); return false;
    }
    ir_initialize_local_values(lowered);
    ir_lower_function(lowered, node, target);
    base.types = lowered.types;
    cache.function_lowers = cache.function_lowers + 1;
    if lowered.types.capacity == 0 {
        sh38_vm_cache_free_ir(lowered); return false;
    }
    usize bytes = size_of(IrContext) + (lowered.blocks.length + lowered.instructions.length * 2 + lowered.operands.length) * record_stride();
    if bytes > 16777216 - cache.bytes { sh38_vm_cache_free_ir(lowered); return false; }
    ptr byte owner = memory.alloc(bytes);
    if owner == null { sh38_vm_cache_free_ir(lowered); return false; }
    IrContext compact = sh28_context_clone(lowered);
    usize cursor = size_of(IrContext);
    compact.block_data = sh38_vm_cache_copy(owner, cursor, lowered.block_data, lowered.blocks.length * record_stride());
    compact.instruction_data = sh38_vm_cache_copy(owner, cursor, lowered.instruction_data, lowered.instructions.length * record_stride());
    compact.instruction_detail = sh38_vm_cache_copy(owner, cursor, lowered.instruction_detail, lowered.instructions.length * record_stride());
    compact.operand_data = sh38_vm_cache_copy(owner, cursor, lowered.operand_data, lowered.operands.length * record_stride());
    compact.blocks.capacity = compact.blocks.length;
    compact.instructions.capacity = compact.instructions.length;
    compact.operands.capacity = compact.operands.length;
    compact.local_values = null;
    compact.acceptance_diagnostic_sink = null;
    *reinterpret(ptr IrContext, owner) = compact;
    sh38_vm_cache_free_ir(lowered);
    write_usize(cache.functions, target * size_of(usize), resolution_pointer_encode(owner));
    cache.bytes = cache.bytes + bytes;
    function = sh28_context_clone(compact);
    return true;
}
