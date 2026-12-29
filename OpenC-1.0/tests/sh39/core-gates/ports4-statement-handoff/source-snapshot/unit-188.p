import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

bool flow_span_contains_ascii(
    text source,
    usize start,
    usize length,
    text expected
) {
    usize cursor = start;
    while cursor + text.byte_length(expected) <= start + length {
        if starts_with_ascii(source, cursor, expected) { return true; }
        cursor = cursor + 1;
    }
    return false;
}

unsafe usize flow_init_repeat(
    ptr byte syntax_data,
    ref PackedBuffer syntax,
    usize assignment
) {
    if assignment >= syntax.length { return 1; }
    usize loop_node = resolution_smallest_parent(
        syntax_data, syntax, assignment, 15, 16, 999
    );
    if loop_node >= syntax.length { return 1; }
    usize assignment_start = read_record_field(
        syntax_data, assignment, 1
    );
    usize record = 0;
    bool has_break = false;
    bool early_continue = false;
    while record < syntax.length {
        if semantic_node_contains(syntax_data, loop_node, record) {
            usize kind = read_record_field(syntax_data, record, 0);
            if kind == 20 { has_break = true; }
            if kind == 21 && read_record_field(
                syntax_data, record, 1
            ) < assignment_start { early_continue = true; }
        }
        record = record + 1;
    }
    if early_continue { return 1; }
    if has_break { return 4; }
    return 2;
}

unsafe void flow_analyze_initialization(
    text project_source,
    text project_root,
    ptr byte module_data,
    ref PackedBuffer modules,
    ptr byte source_data,
    ptr byte type_data,
    ptr byte symbol_data,
    ptr byte detail_data,
    ref PackedBuffer symbols,
    ptr byte token_data,
    ref PackedBuffer tokens,
    ptr byte syntax_data,
    ref PackedBuffer syntax,
    usize module_index,
    usize source_record,
    usize function_node,
    usize known_function_owner,
    usize source_symbol_first,
    usize source_symbol_end,
    text source,
    ptr byte error_data,
    ref PackedBuffer errors
) {
    usize owner = known_function_owner;
    if owner == 0 {
        owner = resolution_find_owner_symbol(
            symbol_data, detail_data, symbols,
            source_record, function_node,
            resolution_symbol_function(), 0
        );
    }
    if owner == 0 { return; }
    ptr byte output_proofs = memory.alloc((syntax.length + 1) * 8); scope memory.free(output_proofs);
    usize proof_index = 0;
    while proof_index <= syntax.length { write_usize(output_proofs, proof_index * 8, 0); proof_index = proof_index + 1; }
    bool output_proofs_ready = false;
    usize symbol = source_symbol_first;
    while symbol < source_symbol_end {
        if read_record_field(symbol_data, symbol, 0) ==
                resolution_symbol_variable() &&
            read_record_field(detail_data, symbol, 2) == owner {
            usize declaration = read_record_field(
                detail_data, symbol, 1
            );
            bool initialized = flow_span_has_byte(
                source,
                read_record_field(syntax_data, declaration, 1),
                read_record_field(syntax_data, declaration, 2), 61
            );
            if !initialized {
                usize declaration_end = read_record_field(
                    syntax_data, declaration, 1
                ) + read_record_field(syntax_data, declaration, 2);
                usize name = 0;
                while name < syntax.length {
                    if read_record_field(syntax_data, name, 0) == 27 &&
                        read_record_field(syntax_data, name, 1) >=
                            declaration_end &&
                        semantic_spans_equal(
                            source,
                            read_record_field(syntax_data, name, 1),
                            read_record_field(syntax_data, name, 2),
                            source,
                            read_record_field(symbol_data, symbol, 2),
                            read_record_field(symbol_data, symbol, 3)
                        ) &&
                        semantic_node_contains(
                            syntax_data, function_node, name
                        ) && !resolution_name_excluded(
                            syntax_data, syntax, name
                        ) && !flow_name_assignment_lhs(
                            syntax_data, syntax, name
                        ) && !flow_name_construct_target(
                            syntax_data, syntax, name
                        ) && !flow_inside_kind(
                            syntax_data, syntax, name, 51
                        ) {
                        usize found = flow_name_symbol(
                            project_source, project_root,
                            module_data, modules, source_data,
                            symbol_data, detail_data, symbols,
                            syntax_data, syntax, module_index, source_record,
                            name, source
                        );
                        if found == symbol {
                            usize assignment = flow_assignment_for_symbol(
                                project_source, project_root,
                                module_data, modules, source_data,
                                symbol_data, detail_data, symbols,
                                syntax_data, syntax,
                                module_index, source_record, symbol,
                                read_record_field(syntax_data, name, 1), source
                            );
                            Sh28InitContext proof_context=Sh28InitContext{
                                project_source=project_source,project_root=project_root,source=source,
                                module_data=module_data,modules=modules,source_data=source_data,
                                type_data=type_data,symbol_data=symbol_data,detail_data=detail_data,symbols=symbols,
                                syntax_data=syntax_data,syntax=syntax,module_index=module_index,
                                source_record=source_record,symbol=symbol,before=read_record_field(syntax_data,name,1)
                            };
                            bool definite=assignment<syntax.length &&
                                flow_control_parent(syntax_data,syntax,assignment)>=syntax.length;
                            if !definite {
                                if !output_proofs_ready {
                                    flow_ownership_status_initialization(project_source, project_root, module_data, modules,
                                        source_data, type_data, symbol_data, detail_data, symbols, token_data, tokens, syntax_data, syntax,
                                        module_index, source_record, function_node, owner, source_symbol_first, source_symbol_end, source, output_proofs);
                                    output_proofs_ready = true;
                                }
                                if read_usize(output_proofs, name * 8) == 1 { definite = true; }
                            }
                            if !definite {
                                Sh28InitProof proof=sh28_init_block(proof_context,
                                    flow_largest_direct_block(syntax_data,syntax,function_node),false,0);
                                definite=proof.initialized || proof.exit_kind!=0;
                            }
                            if !definite {
                                usize repeat = flow_init_repeat(
                                    syntax_data, syntax, assignment
                                );
                                usize index = 0;
                                while index < repeat {
                                    flow_record_error(
                                        error_data, errors, source_record,
                                        read_record_field(syntax_data, name, 1),
                                        read_record_field(syntax_data, name, 2),
                                        flow_phase_flow(), flow_rule_safe_init()
                                    );
                                    index = index + 1;
                                }
                            }
                        }
                    }
                    name = name + 1;
                }
            }
        }
        symbol = symbol + 1;
    }
}
