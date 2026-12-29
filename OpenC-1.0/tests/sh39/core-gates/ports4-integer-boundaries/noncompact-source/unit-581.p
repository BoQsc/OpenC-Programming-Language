import system.text;

struct Sh28InitContext {
    text project_source; text project_root; text source;
    ptr byte module_data; PackedBuffer modules; ptr byte source_data;
    ptr byte type_data; ptr byte symbol_data; ptr byte detail_data; PackedBuffer symbols;
    ptr byte syntax_data; PackedBuffer syntax;
    usize module_index; usize source_record; usize symbol; usize before;
}
struct Sh28InitProof { bool initialized; usize exit_kind; }

unsafe bool sh28_init_contains(ref Sh28InitContext c,usize node) {
    usize start=read_record_field(c.syntax_data,node,1);
    return c.before>=start && c.before-start<read_record_field(c.syntax_data,node,2);
}
unsafe usize sh28_init_block_at(ref Sh28InitContext c,usize parent,usize ordinal) {
    usize after=0;usize chosen=c.syntax.length;usize count=0;
    while true {
        usize selected=c.syntax.length;usize start=cast(usize,4294967295);usize node=0;
        while node<c.syntax.length {
            usize at=read_record_field(c.syntax_data,node,1);
            if read_record_field(c.syntax_data,node,0)==11 && at>=after && at<start &&
                semantic_node_contains(c.syntax_data,parent,node) &&
                flow_control_parent(c.syntax_data,c.syntax,node)==parent {
                selected=node;start=at;
            }
            node=node+1;
        }
        if selected>=c.syntax.length { return selected; }
        if count==ordinal { return selected; }
        count=count+1;after=start+1;chosen=selected;
    }
    return chosen;
}
unsafe usize sh28_init_name_symbol(ref Sh28InitContext c,usize name) {
    return flow_name_symbol(c.project_source,c.project_root,c.module_data,c.modules,c.source_data,
        c.symbol_data,c.detail_data,c.symbols,c.syntax_data,c.syntax,c.module_index,c.source_record,name,c.source);
}
unsafe Sh28InitProof sh28_init_merge(Sh28InitProof a,Sh28InitProof b) {
    if a.exit_kind!=0 { return b; }
    if b.exit_kind!=0 { return a; }
    return Sh28InitProof{initialized=a.initialized && b.initialized,exit_kind=0};
}
unsafe Sh28InitProof sh28_init_block(ref Sh28InitContext c,usize block,bool initialized,usize depth) {
    Sh28InitProof state=Sh28InitProof{initialized=initialized,exit_kind=0};
    if depth>64 { state.initialized=false;return state; }
    usize after=0;usize previous=0;
    while state.exit_kind==0 {
        usize node=flow_next_direct_statement(c.syntax_data,c.syntax,block,after,previous);
        if node>=c.syntax.length || read_record_field(c.syntax_data,node,1)>=c.before { break; }
        state=sh28_init_statement(c,node,state.initialized,depth+1);
        if sh28_init_contains(c,node) { return state; }
        after=read_record_field(c.syntax_data,node,1);previous=node;
    }
    return state;
}
unsafe Sh28InitProof sh28_init_statement(ref Sh28InitContext c,usize node,bool initialized,usize depth) {
    Sh28InitProof state=Sh28InitProof{initialized=initialized,exit_kind=0};
    if depth>64 { state.initialized=false;return state; }
    usize kind=read_record_field(c.syntax_data,node,0);
    if kind==11 { return sh28_init_block(c,node,initialized,depth+1); }
    if kind==22 || kind==20 || kind==21 {
        if !sh28_init_contains(c,node) { state.exit_kind=kind; }
        return state;
    }
    if kind==14 {
        usize left=sh28_init_block_at(c,node,0);usize right=sh28_init_block_at(c,node,1);
        usize nested=c.syntax.length;usize scan=0;
        while scan<c.syntax.length {
            if read_record_field(c.syntax_data,scan,0)==14 && flow_control_parent(c.syntax_data,c.syntax,scan)==node {
                nested=scan;break;
            }
            scan=scan+1;
        }
        if sh28_init_contains(c,node) {
            if left<c.syntax.length && sh28_init_contains(c,left) { return sh28_init_block(c,left,initialized,depth+1); }
            if right<c.syntax.length && sh28_init_contains(c,right) { return sh28_init_block(c,right,initialized,depth+1); }
            if nested<c.syntax.length && sh28_init_contains(c,nested) { return sh28_init_statement(c,nested,initialized,depth+1); }
            return state;
        }
        Sh28InitProof a=state;Sh28InitProof b=state;
        if left<c.syntax.length { a=sh28_init_block(c,left,initialized,depth+1); }
        if right<c.syntax.length { b=sh28_init_block(c,right,initialized,depth+1); }
        else if nested<c.syntax.length { b=sh28_init_statement(c,nested,initialized,depth+1); }
        return sh28_init_merge(a,b);
    }
    if kind==15 || kind==16 || kind==24 || kind==25 {
        usize body=flow_largest_direct_block(c.syntax_data,c.syntax,node);
        if body<c.syntax.length && (sh28_init_contains(c,body) || kind==24 || kind==25) {
            return sh28_init_block(c,body,initialized,depth+1);
        }
        // Loops may run zero times; a body write cannot initialize an exit.
        return state;
    }
    if kind==17 {
        usize count=0;bool has_default=false;bool any=false;
        Sh28InitProof merged=Sh28InitProof{initialized=true,exit_kind=22};
        usize scan=0;
        while scan<c.syntax.length {
            usize label_kind=read_record_field(c.syntax_data,scan,0);
            if (label_kind==18 || label_kind==19) && flow_control_parent(c.syntax_data,c.syntax,scan)==node {
                if label_kind==19 { has_default=true; } else { count=count+1; }
                usize body=flow_largest_direct_block(c.syntax_data,c.syntax,scan);
                if body<c.syntax.length {
                    if sh28_init_contains(c,body) { return sh28_init_block(c,body,initialized,depth+1); }
                    Sh28InitProof branch=sh28_init_block(c,body,initialized,depth+1);
                    if branch.exit_kind==20 { branch.exit_kind=0; }
                    merged=sh28_init_merge(merged,branch);any=true;
                }
            }
            scan=scan+1;
        }
        if sh28_init_contains(c,node) { return state; }
        usize name=flow_event_first_name(c.syntax_data,c.syntax,node);
        usize owner=c.symbols.length;usize expected=0;
        if name<c.syntax.length {
            usize subject=sh28_init_name_symbol(c,name);
            if subject<c.symbols.length {
                usize type_id=read_record_field(c.symbol_data,subject,4);
                if type_id==semantic_type_bool() { expected=2; }
                usize item=0;
                while item<c.symbols.length {
                    if read_record_field(c.symbol_data,item,0)==resolution_symbol_enum() &&
                        read_record_field(c.symbol_data,item,4)==type_id { owner=item;break; }
                    item=item+1;
                }
            }
        }
        if owner<c.symbols.length && read_record_field(c.symbol_data,owner,0)==resolution_symbol_enum() {
            scan=0;
            while scan<c.symbols.length {
                if read_record_field(c.symbol_data,scan,0)==resolution_symbol_enum_item() &&
                    read_record_field(c.detail_data,scan,2)==owner+1 { expected=expected+1; }
                scan=scan+1;
            }
        }
        if any && (has_default || (expected!=0 && count==expected)) { return merged; }
        return sh28_init_merge(merged,state);
    }
    if !sh28_init_contains(c,node) && kind==13 {
        usize expression=flow_root_expression(c.syntax_data,c.syntax,node);
        if expression<c.syntax.length && read_record_field(c.syntax_data,expression,0)==37 &&
            flow_node_operator(c.source,c.syntax_data,expression,"=") {
            usize name=flow_event_first_name(c.syntax_data,c.syntax,expression);
            if name<c.syntax.length && sh28_init_name_symbol(c,name)==c.symbol { state.initialized=true; }
        }
    }
    return state;
}
