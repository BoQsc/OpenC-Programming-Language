import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

unsafe usize ir_token_before_block(
    ref IrContext context,
    usize block,
    text expected
) {
    usize block_start = read_record_field(context.syntax_data, block, 1);
    usize selected = context.tokens.length;
    usize token = 0;
    while token < context.tokens.length {
        usize start = read_record_field(context.token_data, token, 1);
        usize length = read_record_field(context.token_data, token, 2);
        if start < block_start && span_equals_ascii(
            context.source, start, length, expected
        ) { selected = token; }
        token = token + 1;
    }
    return selected;
}

unsafe usize ir_switch_subject(
    ref IrContext context,
    usize switch_node
) {
    usize start = read_record_field(context.syntax_data, switch_node, 1);
    usize token = semantic_token_at_or_after(
        context.token_data, context.tokens, start
    );
    while token < context.tokens.length && !span_equals_ascii(
        context.source,
        read_record_field(context.token_data, token, 1),
        read_record_field(context.token_data, token, 2), "{"
    ) { token = token + 1; }
    if token >= context.tokens.length { return context.syntax.length; }
    return ir_root_in_bounds(
        context, start,
        read_record_field(context.token_data, token, 1)
    );
}

unsafe usize ir_switch_case_expression(
    ref IrContext context,
    usize block
) {
    usize token = ir_token_before_block(context, block, "case");
    if token >= context.tokens.length { return context.syntax.length; }
    usize after = read_record_field(context.token_data, token, 1) +
        read_record_field(context.token_data, token, 2);
    return ir_root_in_bounds(
        context, after,
        read_record_field(context.syntax_data, block, 1)
    );
}

unsafe usize ir_local_symbol(ref IrContext context, usize declaration) {
    usize found = ir_owner_symbol(
        context, declaration,
        resolution_symbol_variable(), resolution_symbol_parameter()
    );
    if found == 0 { return context.symbols.length; }
    return found - 1;
}

unsafe usize ir_type_element(ref IrContext context, usize type_id) {
    if type_id >= context.types.length { return semantic_type_error(); }
    return read_record_field(context.type_data, type_id, 1);
}

unsafe usize ir_keyword_length(
    ref IrContext context,
    usize node
) {
    usize start = read_record_field(context.syntax_data, node, 1);
    usize length = read_record_field(context.syntax_data, node, 2);
    usize cursor = 0;
    while cursor < length && byte_at_or_zero(
        context.source, start + cursor
    ) != 40 { cursor = cursor + 1; }
    return cursor;
}

bool ir_intrinsic_call(text source, usize start, usize length) {
    return span_equals_ascii(source, start, length, "saturating_add") ||
        span_equals_ascii(source, start, length, "saturating_sub") ||
        span_equals_ascii(source, start, length, "saturating_mul");
}

bool ir_builtin_call(text source, usize start, usize length) {
    return starts_with_ascii(source, start, "io.") ||
        starts_with_ascii(source, start, "memory.") ||
        starts_with_ascii(source, start, "text.") ||
        starts_with_ascii(source, start, "process.") ||
        starts_with_ascii(source, start, "path.") ||
        starts_with_ascii(source, start, "file.");
}

// Initializer-derived facts cease to be definite after any earlier write.
// A conditional write is enough to invalidate a static target-fault proof;
// runtime pointer validity still belongs to the actual unsafe execution.
unsafe bool ir_pointer_reassigned_before(ref IrContext context, usize symbol, usize position) {
    usize count = context.syntax.length;
    if context.expression_nodes != null { count = context.expression_count; }
    usize index = 0;
    while index < count {
        usize node = index;
        if context.expression_nodes != null { node = read_usize(context.expression_nodes, index * size_of(usize)); }
        // The enclosing assignment has not written yet while its RHS is
        // evaluated. Only a completed earlier assignment invalidates facts.
        if read_record_field(context.syntax_data, node, 0) == 37 &&
            read_record_field(context.syntax_data, node, 1) +
                read_record_field(context.syntax_data, node, 2) <= position {
            usize left = ir_left_expression(context, node, read_record_field(context.syntax_data, node, 3));
            if left < context.syntax.length && read_record_field(context.syntax_data, left, 0) == 27 &&
                ir_resolve_name(context, left) == symbol { return true; }
        }
        index = index + 1;
    }
    return false;
}

// Facts describe an origin and a byte offset, never the spelling of an
// initializer. Unknown facts cannot justify an unconditional target fault.
// kind: 0 unknown, 1 null, 2 typed object, 3 byte allocation, 4 invalid.
struct IrPointerFact {
    usize kind;
    usize origin;
    usize extent;
    usize offset;
    bool bounded;
}
unsafe IrPointerFact ir_pointer_unknown() {
    return IrPointerFact{kind=0,origin=0,extent=0,offset=0,bounded=false};
}
unsafe usize ir_pointer_representation(ref IrContext context, usize type_id) {
    usize depth=0;
    while type_id < context.types.length && (read_record_field(context.type_data,type_id,4)/8)%2==1 && depth<32 {
        type_id=read_record_field(context.type_data,type_id,1); depth=depth+1;
    }
    return type_id;
}
unsafe bool ir_pointer_allocation_call(ref IrContext context, usize node) {
    if node >= context.syntax.length || read_record_field(context.syntax_data,node,0)!=38 {return false;}
    usize callee=read_record_field(context.syntax_data,node,3);
    if callee >= context.syntax.length {return false;}
    usize start=read_record_field(context.syntax_data,callee,1);
    usize length=read_record_field(context.syntax_data,callee,2);
    return span_equals_ascii(context.source,start,length,"memory.alloc") ||
        span_equals_ascii(context.source,start,length,"system.memory.alloc");
}
unsafe IrPointerFact ir_pointer_fact(ref IrContext context, usize node, usize position, usize depth) {
    IrPointerFact unknown=ir_pointer_unknown();
    if node >= context.syntax.length || depth>32 {return unknown;}
    usize kind=read_record_field(context.syntax_data,node,0);
    if kind==33 {return IrPointerFact{kind=1,origin=0,extent=0,offset=0,bounded=true};}
    if kind==27 {
        // A field value is not the initializer of its containing local.
        if flow_span_has_byte(context.source,read_record_field(context.syntax_data,node,1),read_record_field(context.syntax_data,node,2),46) {return unknown;}
        usize symbol=ir_resolve_name(context,node);
        if symbol>=context.symbols.length || read_record_field(context.symbol_data,symbol,0)!=resolution_symbol_variable() ||
            ir_pointer_reassigned_before(context,symbol,position) {return unknown;}
        usize declaration=read_record_field(context.detail_data,symbol,1);
        usize initializer=ir_local_initializer_root(context,declaration);
        if initializer>=context.syntax.length || read_record_field(context.syntax_data,initializer,1)>=position {return unknown;}
        // Aliases capture the source pointer at initialization, rather than
        // inheriting facts from later writes to that source pointer.
        return ir_pointer_fact(context,initializer,read_record_field(context.syntax_data,initializer,1),depth+1);
    }
    if kind==43 {
        usize value=acceptance_typed_value(context,node);
        usize source_type=ir_pointer_representation(context,ir_node_type(context,value,semantic_type_error()));
        if source_type>=context.types.length || read_record_field(context.type_data,source_type,0)!=13 {return unknown;}
        return ir_pointer_fact(context,value,position,depth+1);
    }
    if kind==35 && flow_node_operator(context.source,context.syntax_data,node,"&") {
        usize child=ir_right_expression(context,node,read_record_field(context.syntax_data,node,3)+read_record_field(context.syntax_data,node,4));
        if child>=context.syntax.length || read_record_field(context.syntax_data,child,0)!=27 ||
            flow_span_has_byte(context.source,read_record_field(context.syntax_data,child,1),read_record_field(context.syntax_data,child,2),46) {return unknown;}
        usize symbol=ir_resolve_name(context,child);
        if symbol>=context.symbols.length {return unknown;}
        usize symbol_kind=read_record_field(context.symbol_data,symbol,0);
        if symbol_kind!=resolution_symbol_variable() && symbol_kind!=resolution_symbol_parameter() {return unknown;}
        usize object_type=ir_pointer_representation(context,read_record_field(context.symbol_data,symbol,4));
        usize size=acceptance_type_size(context,object_type);
        return IrPointerFact{kind=2,origin=symbol+1,extent=size,offset=0,bounded=size!=0};
    }
    if ir_pointer_allocation_call(context,node) {
        IrBounds bounds=ir_argument_bounds(context,node,0);
        if !bounds.valid {return unknown;}
        usize value=ir_root_in_bounds(context,bounds.start,bounds.end);
        ResolutionInteger capacity=acceptance_integer_value(context,value);
        if !capacity.valid || capacity.value<0 {return unknown;}
        return IrPointerFact{kind=3,origin=node+1,extent=cast(usize,capacity.value),offset=0,bounded=true};
    }
    if kind==36 {
        bool subtract=flow_node_operator(context.source,context.syntax_data,node,"-");
        if !subtract && !flow_node_operator(context.source,context.syntax_data,node,"+") {return unknown;}
        usize operator_start=read_record_field(context.syntax_data,node,3);
        usize left=ir_left_expression(context,node,operator_start);
        usize right=ir_right_expression(context,node,operator_start+read_record_field(context.syntax_data,node,4));
        usize pointer_type=ir_pointer_representation(context,ir_node_type(context,left,semantic_type_error()));
        if pointer_type>=context.types.length || read_record_field(context.type_data,pointer_type,0)!=13 {return unknown;}
        IrPointerFact fact=ir_pointer_fact(context,left,position,depth+1);
        if fact.kind==0 || fact.kind==4 {return fact;}
        if fact.kind==1 {fact.kind=4;return fact;}
        ResolutionInteger amount=acceptance_integer_value(context,right);
        if !amount.valid {return unknown;}
        usize element=ir_pointer_representation(context,ir_type_element(context,pointer_type));
        usize scale=acceptance_type_size(context,element);
        if scale==0 {return unknown;}
        usize magnitude=0;
        if amount.value<0 {magnitude=cast(usize,-(amount.value+1))+1;subtract=!subtract;}
        else {magnitude=cast(usize,amount.value);}
        if magnitude>~cast(usize,0)/scale {fact.kind=4;return fact;}
        usize delta=magnitude*scale;
        if subtract {
            if delta>fact.offset {fact.kind=4;return fact;}
            fact.offset=fact.offset-delta;
        } else {
            if delta>~cast(usize,0)-fact.offset {fact.kind=4;return fact;}
            fact.offset=fact.offset+delta;
        }
        if fact.bounded && fact.offset>fact.extent {fact.kind=4;}
        return fact;
    }
    return unknown;
}
// Lowering has just published this operand. Reuse its SSA value so an
// alignment check never reevaluates a call, allocation, or pointer expression.
unsafe void ir_pointer_alignment_guard(ref IrContext context, usize operand, usize alignment) {
    if alignment<=1 || alignment>8 || (alignment & (alignment-1))!=0 || context.instructions.length==0 {return;}
    usize instruction=context.instructions.length-1;
    usize packed=read_record_field(context.instruction_data,instruction,4);
    if resolution_span_start(packed)!=read_record_field(context.syntax_data,operand,1) ||
        resolution_span_length(packed)!=read_record_field(context.syntax_data,operand,2) {return;}
    usize pointer=read_record_field(context.instruction_data,instruction,1);
    if pointer==0 {return;}
    usize word_type=semantic_builtin_type("usize",0,5);
    usize first=context.operands.length; ir_operand_empty(context,pointer);
    usize address=ir_emit_value(context,ir_op_reinterpret(),word_type,operand,0,0,0,first,1);
    usize mask=ir_emit_value(context,ir_op_const_integer(),word_type,operand,4,alignment-1,0,context.operands.length,0);
    first=context.operands.length; ir_operand_empty(context,address); ir_operand_empty(context,mask);
    usize low_bits=ir_emit_value(context,ir_op_binary(),word_type,operand,2,2,0,first,2);
    usize zero=ir_emit_value(context,ir_op_const_integer(),word_type,operand,4,0,0,context.operands.length,0);
    first=context.operands.length; ir_operand_empty(context,low_bits); ir_operand_empty(context,zero);
    usize aligned=ir_emit_value(context,ir_op_compare(),semantic_type_bool(),operand,2,13,0,first,2);
    usize fault_block=ir_add_block(context,3); usize continue_block=ir_add_block(context,4);
    first=context.operands.length; ir_operand_empty(context,aligned);
    ir_operand_block(context,continue_block); ir_operand_block(context,fault_block);
    ir_emit_void(context,ir_op_branch_conditional(),operand,0,0,0,first,3);
    context.current_block=fault_block;
    ir_emit_void(context,ir_op_target_fault(),operand,2,12,0,context.operands.length,0);
    first=context.operands.length; ir_operand_block(context,continue_block);
    ir_emit_void(context,ir_op_branch(),operand,0,0,0,first,1);
    context.current_block=continue_block;
}
unsafe bool ir_pointer_deref_fault(ref IrContext context, usize operand) {
    if operand>=context.syntax.length {return false;}
    IrPointerFact fact=ir_pointer_fact(context,operand,read_record_field(context.syntax_data,operand,1),0);
    if fact.kind==1 || fact.kind==4 {return true;}
    usize pointer_type=ir_pointer_representation(context,ir_node_type(context,operand,semantic_type_error()));
    if pointer_type>=context.types.length || read_record_field(context.type_data,pointer_type,0)!=13 {return false;}
    usize element=ir_pointer_representation(context,ir_type_element(context,pointer_type));
    // Raw byte allocation has byte lifetimes; a cast does not construct an
    // unrelated typed object. Casts through byte views of typed owners retain
    // the original typed origin and therefore remain valid.
    if fact.kind==3 && element!=semantic_type_byte() {return true;}
    usize size=acceptance_type_size(context,element);
    if fact.kind==0 {ir_pointer_alignment_guard(context,operand,size);return false;}
    if fact.bounded && (fact.offset>=fact.extent || (size!=0 && size>fact.extent-fact.offset)) {return true;}
    if size!=0 && fact.offset%size!=0 {return true;}
    if !fact.bounded {ir_pointer_alignment_guard(context,operand,size);}
    return false;
}
unsafe bool ir_pointer_binary_fault(ref IrContext context, usize node, usize left_node, usize right_node) {
    bool subtract=flow_node_operator(context.source,context.syntax_data,node,"-");
    bool add=flow_node_operator(context.source,context.syntax_data,node,"+");
    if !subtract && !add {return false;}
    usize left_type=ir_pointer_representation(context,ir_node_type(context,left_node,semantic_type_error()));
    if left_type>=context.types.length || read_record_field(context.type_data,left_type,0)!=13 {return false;}
    usize right_type=ir_pointer_representation(context,ir_node_type(context,right_node,semantic_type_error()));
    usize position=read_record_field(context.syntax_data,node,1);
    if right_type<context.types.length && read_record_field(context.type_data,right_type,0)==13 {
        if !subtract {return false;}
        IrPointerFact left=ir_pointer_fact(context,left_node,position,0);
        IrPointerFact right=ir_pointer_fact(context,right_node,position,0);
        if left.kind==0 || right.kind==0 {return false;}
        if left.kind==1 || right.kind==1 || left.kind==4 || right.kind==4 {return true;}
        // Distinct names can be aliases; only distinct proven origins fault.
        return left.kind!=right.kind || left.origin!=right.origin;
    }
    IrPointerFact result=ir_pointer_fact(context,node,position,0);
    return result.kind==4;
}
