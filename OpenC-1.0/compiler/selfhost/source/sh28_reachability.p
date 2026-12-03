import system.io;
import system.text;

struct Sh28Reachability {
    bool terminal;
    usize exits; // return=2, break=4, continue=8; fallthrough is !terminal
    usize errors;
}

// Read only the top-level policy, never a similarly named nested property.
unsafe text sh28_project_profile(text manifest) {
    JsonState state = JsonState{cursor=0,failed=false};
    if !project_json_take(manifest,state,123) { return "standard"; }
    while !state.failed {
        project_json_skip_space(manifest,state);
        if byte_at_or_zero(manifest,state.cursor)==125 { break; }
        TextSpan key=project_json_string(manifest,state);
        if !project_json_take(manifest,state,58) { break; }
        if span_equals_ascii(manifest,key.start,key.length,"profile") {
            TextSpan value=project_json_string(manifest,state);
            if !state.failed { return project_slice(manifest,value.start,value.length); }
            break;
        }
        project_json_skip_value(manifest,state);
        project_json_skip_space(manifest,state);
        if byte_at_or_zero(manifest,state.cursor)!=44 { break; }
        state.cursor=state.cursor+1;
    }
    return "standard";
}

unsafe usize sh28_unreachable_diagnostic(ref IrContext context,usize statement) {
    text rule="OPENC-STMT-UNREACHABLE-001";
    if sh28_project_profile(context.project_source)=="critical" {
        acceptance_report_node(context,"functions",rule,statement);
        return 1;
    }
    if context.acceptance_diagnostic_sink!=null {
        acceptance_capture_record(*reinterpret(ptr DBuffer,context.acceptance_diagnostic_sink),context,"flow-warning",rule,statement);
    } else if !context.suppress_acceptance_diagnostics {
        DBuffer warning = d_buffer_create(8192);
        d_put(warning,"warning[OPENC-STMT-UNREACHABLE-001] source=");
        d_put(warning,project_source_record_path(context.project_source,context.project_root,context.source_data,context.source_record));
        d_put(warning," byte=");d_put_usize(warning,read_record_field(context.syntax_data,statement,1));
        d_put(warning," length=");d_put_usize(warning,read_record_field(context.syntax_data,statement,2));d_put(warning,"\n");
        io.error(d_buffer_text(warning));d_buffer_destroy(warning);
    }
    return 0;
}

// Follow parsed block/control edges. Text in comments and literals cannot
// terminate a path. Type validation independently visits unreachable source.
unsafe Sh28Reachability sh28_reachable_block(ref IrContext context,usize block) {
    Sh28Reachability result=Sh28Reachability{terminal=false,exits=0,errors=0};
    usize statement=ir_next_direct_statement(context,block,0,0);
    while statement<context.syntax.length {
        // Case/default labels are control edges, not ordinary statements. A
        // parser label marker can share the previous block's closing brace.
        usize kind=read_record_field(context.syntax_data,statement,0);
        if kind==18 || kind==19 {
            statement=ir_next_direct_statement(context,block,read_record_field(context.syntax_data,statement,1),statement);
            continue;
        }
        if result.terminal {
            result.errors=result.errors+sh28_unreachable_diagnostic(context,statement);
        } else if kind!=12 && kind!=13 && kind!=23 {
            // Declarations, expression statements and scope registrations do
            // not transfer control. Their semantic checks run independently;
            // avoid constructing and returning an empty flow record for each.
            Sh28Reachability current=sh28_reachable_statement(context,statement);
            result.errors=result.errors+current.errors;
            result.terminal=current.terminal;
            result.exits=result.exits | current.exits;
        }
        statement=ir_next_direct_statement(context,block,read_record_field(context.syntax_data,statement,1),statement);
    }
    return result;
}

unsafe Sh28Reachability sh28_reachable_statement(ref IrContext context,usize statement) {
    Sh28Reachability result=Sh28Reachability{terminal=false,exits=0,errors=0};
    usize kind=read_record_field(context.syntax_data,statement,0);
    if kind==22 || kind==20 || kind==21 {
        result.terminal=true;result.exits=2;
        if kind==20 { result.exits=4; }
        if kind==21 { result.exits=8; }
        return result;
    }
    if kind==11 { return sh28_reachable_block(context,statement); }
    if kind==14 {
        usize then_block=ir_direct_block(context,statement,0);
        usize else_block=ir_direct_block(context,statement,1);
        Sh28Reachability left=result;Sh28Reachability right=result;
        if then_block<context.syntax.length { left=sh28_reachable_block(context,then_block); }
        if else_block<context.syntax.length { right=sh28_reachable_block(context,else_block); }
        else {
            usize nested=ir_direct_else_if(context,statement);
            if nested<context.syntax.length { right=sh28_reachable_statement(context,nested); }
        }
        result.errors=left.errors+right.errors;
        result.terminal=left.terminal && right.terminal;
        result.exits=left.exits | right.exits;return result;
    }
    if kind==15 || kind==16 || kind==24 || kind==25 {
        usize body=ir_largest_direct_block(context,statement);
        if body<context.syntax.length {
            result=sh28_reachable_block(context,body);
            // A loop may execute zero times. Its internal transfers do not
            // prove that execution after the loop is unreachable.
            if kind==15 || kind==16 { result.terminal=false;result.exits=result.exits & 2; }
        }
        return result;
    }
    if kind==17 {
        usize subject=ir_switch_subject(context,statement);
        usize subject_type=ir_node_type(context,subject,semantic_type_error());
        usize expected=0;
        if subject_type==semantic_type_bool() { expected=2; }
        usize owner=ir_aggregate_for_type(context,subject_type);
        if owner<context.symbols.length && read_record_field(context.symbol_data,owner,0)==resolution_symbol_enum() {
            usize symbol=0;
            while symbol<context.symbols.length {
                if read_record_field(context.symbol_data,symbol,0)==resolution_symbol_enum_item() &&
                    read_record_field(context.detail_data,symbol,2)==owner+1 { expected=expected+1; }
                symbol=symbol+1;
            }
        }
        bool all_terminal=true;bool has_default=false;usize cases=0;
        usize index=0;usize item=ir_switch_item(context,statement,index);
        while item<context.syntax.length {
            if read_record_field(context.syntax_data,item,0)==19 { has_default=true; }
            else { cases=cases+1; }
            usize body=ir_direct_block(context,statement,index);
            if body<context.syntax.length {
                Sh28Reachability branch=sh28_reachable_block(context,body);
                result.errors=result.errors+branch.errors;
                result.exits=result.exits | branch.exits;
                if !branch.terminal { all_terminal=false; }
            } else { all_terminal=false; }
            index=index+1;item=ir_switch_item(context,statement,index);
        }
        // A switch consumes its own break. Return and an enclosing loop's
        // continue do terminate the path after an exhaustive switch.
        result.terminal=(has_default || (expected!=0 && cases==expected)) &&
            all_terminal && (result.exits & 4)==0;
        result.exits=result.exits & 10;
    }
    return result;
}
