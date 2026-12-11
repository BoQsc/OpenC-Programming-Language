import system.text;

unsafe void sh28_eval_acceptance_count(ref Sh28Session session, text category, usize count) {
    if count == 0 { return; }
    d_put(session.diagnostic,"\nerror[SH28-ACCEPTANCE]: "); d_put(session.diagnostic,category);
    d_put(session.diagnostic," count="); d_put_usize(session.diagnostic,count);
}
// Failure-only replay of the shared validators. Preserve their categories
// rather than guessing a rule ID from the source spelling.
unsafe void sh28_eval_acceptance_diagnostics(ref Sh28Session session, ref IrContext context) {
    sh28_eval_acceptance_count(session,"type_refs",acceptance_validate_type_refs(context));
    sh28_eval_acceptance_count(session,"fields",acceptance_validate_fields(context));
    sh28_eval_acceptance_count(session,"locals",acceptance_validate_locals(context));
    sh28_eval_acceptance_count(session,"assignments",acceptance_validate_assignments(context));
    sh28_eval_acceptance_count(session,"binary",acceptance_validate_binary(context));
    sh28_eval_acceptance_count(session,"conditions",acceptance_validate_conditions(context));
    sh28_eval_acceptance_count(session,"index_ranges",acceptance_validate_index_ranges(context));
    sh28_eval_acceptance_count(session,"casts",acceptance_validate_casts(context));
    sh28_eval_acceptance_count(session,"aggregates",acceptance_validate_aggregates(context));
    sh28_eval_acceptance_count(session,"functions",acceptance_validate_functions(context));
    sh28_eval_acceptance_count(session,"scopes",acceptance_validate_scopes(context));
    sh28_eval_acceptance_count(session,"overload_calls",acceptance_validate_overload_calls(context));
    sh28_eval_acceptance_count(session,"slice_aliases",acceptance_validate_slice_aliases(context));
    sh28_eval_acceptance_count(session,"calls",acceptance_validate_calls(context));
    sh28_eval_acceptance_count(session,"storage",acceptance_validate_storage(context));
    sh28_eval_acceptance_count(session,"import_aliases",acceptance_validate_import_aliases(context));
    sh28_eval_acceptance_count(session,"optional_proofs",acceptance_validate_optional_proofs(context));
    sh28_eval_acceptance_count(session,"pointer_ownership",acceptance_validate_pointer_ownership(context));
    sh28_eval_acceptance_count(session,"pointer_order",acceptance_validate_pointer_order(context));
}

// Shared byte-span mapping for runtime and flow failures. Original cell UTF-8
// offsets are retained even when declarations move ahead of the entry wrapper.
unsafe void sh28_eval_diagnostic_position(ref Sh28Session session, ref IrContext context,
    usize source_record, usize start, usize length) {
    bool mapped = false;
    text source = context.source;
    if source_record == 0 {
        usize fragment = 0;
        while fragment < session.cell_fragment_count && !mapped {
            usize generated = read_record_field(session.cell_fragments,fragment,1);
            usize extent = read_record_field(session.cell_fragments,fragment,2);
            if start >= generated && start - generated < extent {
                usize offset = start - generated;
                start = read_record_field(session.cell_fragments,fragment,3) + offset;
                usize available = extent - offset; if length > available { length = available; }
                source = d_buffer_text(session.cell_source); mapped = true;
            }
            fragment = fragment + 1;
        }
        if !mapped { source = d_buffer_text(session.source); }
    } else {
        text imported;
        status loaded = project_read_source_record(context.project_source,context.project_root,context.source_data,source_record,out imported);
        if loaded.ok { source = imported; }
    }
    SourcePosition position = position_at(source,start);
    if source_record == 0 && mapped && text.byte_length(session.module_source_path) != 0 {
        d_put(session.diagnostic, "\n"); d_put(session.diagnostic, session.module_source_path);
        d_put(session.diagnostic, ":"); d_put_usize(session.diagnostic, position.line);
        d_put(session.diagnostic, ":"); d_put_usize(session.diagnostic, position.column); d_put(session.diagnostic, ":");
    }
    d_put(session.diagnostic," source="); d_put_usize(session.diagnostic,source_record);
    if source_record == 0 {
        if mapped { d_put(session.diagnostic," cell=true"); } else { d_put(session.diagnostic," generated=true"); }
    }
    d_put(session.diagnostic," byte="); d_put_usize(session.diagnostic,start);
    d_put(session.diagnostic," length="); d_put_usize(session.diagnostic,length);
    d_put(session.diagnostic," line="); d_put_usize(session.diagnostic,position.line);
    d_put(session.diagnostic," column="); d_put_usize(session.diagnostic,position.column);
    if source_record != 0 {
        d_put(session.diagnostic," path="); d_put(session.diagnostic,project_source_record_path(context.project_source,context.project_root,context.source_data,source_record));
    }
    sh38_diagnostic_excerpt(session.diagnostic, source, start, length);
}

// Append shared flow rule IDs and byte spans before the flow arena is freed.
// A current-cell fragment maps back to its original UTF-8 bytes; diagnostics
// in older generated entry text are labelled generated rather than guessed.
unsafe void sh28_eval_flow_diagnostics(ref Sh28Session session, ref IrContext context,
    ptr byte flow_data, PackedBuffer errors) {
    usize index = 0;
    while index < errors.length && index < 16 {
        usize source_record = read_record_field(flow_data,index,0);
        usize start = read_record_field(flow_data,index,1);
        usize length = read_record_field(flow_data,index,2);
        d_put(session.diagnostic,"\nerror["); d_put(session.diagnostic,flow_rule_text(read_record_field(flow_data,index,3))); d_put(session.diagnostic,"]");
        sh28_eval_diagnostic_position(session,context,source_record,start,length);
        d_put(session.diagnostic," phase="); d_put_usize(session.diagnostic,read_record_field(flow_data,index,4));
        index = index + 1;
    }
    if index < errors.length { d_put(session.diagnostic,"\nadditional flow diagnostics omitted"); }
}

// Records are produced by the ordinary acceptance validators, before any
// source/context is released. Preserve their reason and original UTF-8 span.
unsafe void sh28_eval_acceptance_records(ref Sh28Session session, ref IrContext context, ref DBuffer records) {
    usize at = 0;
    while at + 56 <= records.length {
        usize source = read_usize(records.data,at);
        usize start = read_usize(records.data,at+8); usize length = read_usize(records.data,at+16);
        text category = text.from_utf8(resolution_pointer_decode(read_usize(records.data,at+24)),read_usize(records.data,at+32));
        text reason = text.from_utf8(resolution_pointer_decode(read_usize(records.data,at+40)),read_usize(records.data,at+48));
        if category == "flow-warning" {
            d_put(session.diagnostic,"\nwarning[");d_put(session.diagnostic,reason);d_put(session.diagnostic,"]");
        } else if reason == "unknown_function" {
            d_put(session.diagnostic, "\nerror[OPENC-NAME-UNKNOWN-001]: ");
            d_put(session.diagnostic, acceptance_reason_message(reason));
            text origin;
            status loaded = project_read_source_record(context.project_source, context.project_root, context.source_data, source, out origin);
            if loaded.ok { d_put(session.diagnostic, ": '"); d_put(session.diagnostic, project_slice(origin, start, length)); d_put(session.diagnostic, "'"); }
            d_put(session.diagnostic, " ("); d_put(session.diagnostic, category);
            d_put(session.diagnostic, "/"); d_put(session.diagnostic, reason); d_put(session.diagnostic, ")");
        } else {
            d_put(session.diagnostic,"\nerror[SH28-ACCEPTANCE]: category=");d_put(session.diagnostic,category);
            d_put(session.diagnostic," reason=");d_put(session.diagnostic,reason);
            d_put(session.diagnostic, "\nhelp: "); d_put(session.diagnostic, acceptance_reason_message(reason));
        }
        sh28_eval_diagnostic_position(session,context,source,start,length);
        at = at + 56;
    }
    if !records.ok { d_put(session.diagnostic,"\nerror[SH28-LIMIT]: additional acceptance diagnostics omitted"); }
    records.length = 0;
}
