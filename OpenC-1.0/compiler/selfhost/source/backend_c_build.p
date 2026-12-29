import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void c_put_response_path(
    ref DBuffer response,
    text value
) {
    d_put(response, "\""); d_put(response, value);
    d_put(response, "\"\n");
}

unsafe bool write_build_timings(
    text timing_path,
    ref BuildTimings timings,
    bool passed
) {
    if text.byte_length(timing_path) == 0 { return true; }
    DBuffer output = d_buffer_create(8192);
    d_put(output, "{\n  \"schema\": \"openc.native_build_timings.v1\",\n");
    d_put(output, "  \"status\": \"");
    if passed { d_put(output, "PASS"); } else { d_put(output, "FAIL"); }
    d_put(output, "\",\n  \"clock\": \"windows-monotonic-milliseconds\",\n");
    d_put(output, "  \"throughput_trace_schema\": \"openc.throughput_trace.v1\",\n");
    d_put(output, "  \"source_files\": ");
    d_put_usize(output, timings.source_files);
    d_put(output, ",\n  \"source_bytes\": ");
    d_put_usize(output, timings.source_bytes);
    d_put(output, ",\n  \"cache_modes\": {\"frontend_enabled\": ");
    native_put_bool(output, timings.frontend_cache_enabled);
    d_put(output, ", \"object_enabled\": ");
    native_put_bool(output, timings.object_cache_enabled); d_put(output, "}");
    if timings.object_cache_retries != 0 {
        d_put(output, ",\n  \"object_cache_retries\": ");
        d_put_usize(output, timings.object_cache_retries);
    }
    if timings.module_selection_enabled {
        d_put(output, ",\n  \"module_selection\": {\"sources_lowered\": ");
        d_put_usize(output, timings.module_sources_lowered);
        d_put(output, ", \"sources_validation_only\": ");
        d_put_usize(output, timings.module_sources_validation_only);
        d_put(output, "}");
    }
    if timings.frontend_cache_enabled {
        d_put(output, ",\n  \"frontend_cache\": {\"predeclare_hits\": ");
        d_put_usize(output, timings.frontend_predeclare_hits);
        d_put(output, ", \"resolution_hits\": ");
        d_put_usize(output, timings.frontend_resolution_hits);
        d_put(output, ", \"publish_failures\": ");
        d_put_usize(output, timings.frontend_publish_failures);
        d_put(output, ", \"prepare_parallel\": ");
        native_put_bool(output, timings.frontend_prepare_parallel);
        d_put(output, ",\"identity_parallel\":");
        native_put_bool(output, timings.frontend_identity_parallel);
        d_put(output, "}");
    }
    if timings.object_cache_enabled {
        d_put(output, ",\n  \"object_cache\": {\"hits\": ");
        d_put_usize(output, timings.object_cache_hits);
        d_put(output, ", \"misses\": ");
        d_put_usize(output, timings.object_cache_misses);
        d_put(output, ", \"publish_failures\": ");
        d_put_usize(output, timings.object_cache_publish_failures);
        d_put(output, ", \"prepare_parallel\": ");
        native_put_bool(output, timings.object_cache_prepare_parallel);
        d_put(output, ", \"publish_parallel\": ");
        native_put_bool(output, timings.object_cache_publish_parallel);
        d_put(output, ", \"validation_skipped\": ");
        native_put_bool(output, timings.object_cache_validation_skipped);
        d_put(output, ", \"flow_sources_skipped\": ");
        d_put_usize(output, timings.object_cache_flow_sources_skipped);
        d_put(output, ", \"acceptance_sources_skipped\": ");
        d_put_usize(output, timings.object_cache_acceptance_sources_skipped);
        d_put(output, "}");
    }
    if timings.coff_partition_total_ms != 0 {
        d_put(output, ",\n  \"coff_partition_profile_ms\": {\"total\": ");
        d_put_usize(output, timings.coff_partition_total_ms);
        d_put(output, ", \"identity\": ");
        d_put_usize(output, timings.coff_partition_identity_ms);
        d_put(output, ", \"selection\": ");
        d_put_usize(output, timings.coff_partition_selection_ms);
        d_put(output, ", \"object\": ");
        d_put_usize(output, timings.coff_partition_object_ms);
        d_put(output, ", \"digest\": ");
        d_put_usize(output, timings.coff_partition_digest_ms);
        d_put(output, ", \"file\": ");
        d_put_usize(output, timings.coff_partition_file_ms);
        d_put(output, ", \"bundle\": ");
        d_put_usize(output, timings.coff_partition_bundle_ms);
        d_put(output, ", \"cache\": ");
        d_put_usize(output, timings.coff_partition_cache_ms);
        d_put(output, ", \"link\": ");
        d_put_usize(output, timings.coff_partition_link_ms);
        d_put(output, "}");
    }
    d_put(output, ",\n  \"parallel_source_chunks\": ");
    d_put_usize(output, timings.parallel_source_chunks);
    d_put(output, ",\n  \"parallel_flow_workers\": ");
    d_put_usize(output, timings.parallel_flow_workers);
    d_put(output, ",\n  \"flow_threads_launched\": ");
    if timings.flow_threads_launched {
        d_put(output, "true");
    } else {
        d_put(output, "false");
    }
    d_put(output, ",\n  \"source_chunks_policy\": \"");
    if timings.auto_source_chunks {
        d_put(output, "auto");
    } else {
        d_put(output, "explicit_or_default");
    }
    d_put(output, "\"");
    d_put(output, ",\n  \"phase_accounting\": \"");
    if timings.parallel_source_chunks != 0 {
        d_put(output, "wall_elapsed_with_acceptance_in_lowering");
    } else {
        d_put(output, "wall_elapsed_with_acceptance_in_validation");
    }
    d_put(output, "\"");
    d_put(output, ",\n  \"phases_ms\": {\n");
    d_put(output, "    \"project_load\": ");
    d_put_usize(output, timings.project_load_ms);
    d_put(output, ",\n    \"declarations\": ");
    d_put_usize(output, timings.declarations_ms);
    d_put(output, ",\n    \"resolution\": ");
    d_put_usize(output, timings.resolution_ms);
    d_put(output, ",\n    \"validation\": ");
    d_put_usize(output, timings.validation_ms);
    d_put(output, ",\n    \"lowering_and_c_emission\": ");
    d_put_usize(output, timings.lowering_emit_ms);
    d_put(output, ",\n    \"tinycc\": ");
    d_put_usize(output, timings.backend_ms);
    d_put(output, "\n  },\n  \"declaration_profile\": {\n");
    d_put(output, "    \"enabled\": ");
    if timings.profile_type_queries_enabled {
        d_put(output, "true");
    } else {
        d_put(output, "false");
    }
    d_put(output, ",\n    \"parse_retained_ms\": ");
    d_put_usize(output, timings.declaration_parse_retained_ms);
    d_put(output, ",\n    \"source_reread_ms\": ");
    d_put_usize(output, timings.declaration_reread_ms);
    d_put(output, ",\n    \"predeclare_ms\": ");
    d_put_usize(output, timings.declaration_predeclare_ms);
    d_put(output, ",\n    \"source_read_ms\": ");
    d_put_usize(output, timings.declaration_read_ms);
    d_put(output, ",\n    \"lex_ms\": ");
    d_put_usize(output, timings.declaration_lex_ms);
    d_put(output, ",\n    \"parse_ms\": ");
    d_put_usize(output, timings.declaration_parse_ms);
    d_put(output, ",\n    \"compact_ms\": ");
    d_put_usize(output, timings.declaration_compact_ms);
    d_put(output, "\n  },\n  \"native_memory\": {\n");
    d_put(output, "    \"validation_initial_live_bytes\": ");
    d_put_usize(output, timings.validation_initial_live_bytes);
    d_put(output, ",\n    \"diagnostic_reserved_bytes\": ");
    d_put_usize(output, timings.diagnostic_reserved_bytes);
    d_put(output, ",\n    \"diagnostic_committed_bytes\": ");
    d_put_usize(output, timings.diagnostic_committed_bytes);
    d_put(output, ",\n    \"validation_peak_live_bytes\": ");
    d_put_usize(output, timings.validation_peak_live_bytes);
    d_put(output, ",\n    \"validation_peak_source_record\": ");
    d_put_usize(output, timings.validation_peak_source_record);
    d_put(output, ",\n    \"file_cache_hits\": ");
    d_put_usize(output, timings.validation_file_cache_hits);
    d_put(output, ",\n    \"file_cache_misses\": ");
    d_put_usize(output, timings.validation_file_cache_misses);
    d_put(output, ",\n    \"path_cache_hits\": ");
    d_put_usize(output, timings.validation_path_cache_hits);
    d_put(output, ",\n    \"path_cache_misses\": ");
    d_put_usize(output, timings.validation_path_cache_misses);
    d_put(output, "\n  },\n  \"validation_profile\": {\n");
    d_put(output, "    \"acceptance_time_basis\": \"");
    if timings.parallel_source_chunks != 0 {
        d_put(output, "summed_worker_elapsed");
    } else {
        d_put(output, "wall_elapsed");
    }
    d_put(output, "\",\n");
    d_put(output, "    \"flow_group_time_basis\": \"");
    if timings.parallel_flow_workers != 0 {
        d_put(output, "summed_worker_elapsed");
    } else {
        d_put(output, "wall_elapsed");
    }
    d_put(output, "\",\n");
    d_put(output, "    \"flow_ms\": ");
    d_put_usize(output, timings.validation_flow_ms);
    d_put(output, ",\n    \"flow_groups_ms\": {");
    d_put(output, "\n      \"parse\": ");
    d_put_usize(output, timings.validation_flow_parse_ms);
    d_put(output, ",\n      \"initialization\": ");
    d_put_usize(output, timings.validation_flow_initialization_ms);
    d_put(output, ",\n      \"status_out\": ");
    d_put_usize(output, timings.validation_flow_status_out_ms);
    d_put(output, ",\n      \"ownership\": ");
    d_put_usize(output, timings.validation_flow_ownership_ms);
    d_put(output, ",\n      \"borrows\": ");
    d_put_usize(output, timings.validation_flow_borrows_ms);
    d_put(output, ",\n      \"cleanup\": ");
    d_put_usize(output, timings.validation_flow_cleanup_ms);
    d_put(output, ",\n      \"pointer_facts\": ");
    d_put_usize(output, timings.validation_flow_pointer_facts_ms);
    d_put(output, ",\n      \"unsafe_function\": ");
    d_put_usize(output, timings.validation_flow_unsafe_function_ms);
    d_put(output, ",\n      \"pointer_arithmetic\": ");
    d_put_usize(output, timings.validation_flow_pointer_arithmetic_ms);
    d_put(output, ",\n      \"scope_actions\": ");
    d_put_usize(output, timings.validation_flow_scope_actions_ms);
    d_put(output, ",\n      \"unsafe_calls\": ");
    d_put_usize(output, timings.validation_flow_unsafe_calls_ms);
    d_put(output, "\n    },\n    \"acceptance_ms\": ");
    d_put_usize(output, timings.validation_acceptance_ms);
    d_put(output, ",\n    \"acceptance_groups_ms\": {");
    d_put(output, "\n      \"external_mask\": ");
    d_put_usize(output, timings.validation_acceptance_mask_ms);
    d_put(output, ",\n      \"types_fields_locals\": ");
    d_put_usize(output, timings.validation_acceptance_types_ms);
    d_put(output, ",\n      \"expressions\": ");
    d_put_usize(output, timings.validation_acceptance_expressions_ms);
    d_put(output, ",\n      \"expression_details\": {\n        \"assignments\": ");
    d_put_usize(output, timings.validation_acceptance_assignments_ms);
    d_put(output, "\n      }");
    d_put(output, ",\n      \"functions_scopes_enums\": ");
    d_put_usize(output, timings.validation_acceptance_functions_ms);
    d_put(output, ",\n      \"calls\": ");
    d_put_usize(output, timings.validation_acceptance_calls_ms);
    d_put(output, ",\n      \"call_details\": {");
    d_put(output, "\n        \"overload_precheck\": ");
    d_put_usize(output, timings.validation_acceptance_overload_calls_ms);
    d_put(output, ",\n        \"slice_aliases\": ");
    d_put_usize(output, timings.validation_acceptance_slice_aliases_ms);
    d_put(output, ",\n        \"call_rules\": ");
    d_put_usize(output, timings.validation_acceptance_call_rules_ms);
    d_put(output, "\n      }");
    d_put(output, ",\n      \"storage_imports_optional\": ");
    d_put_usize(output, timings.validation_acceptance_resources_ms);
    d_put(output, ",\n      \"pointers\": ");
    d_put_usize(output, timings.validation_acceptance_pointers_ms);
    d_put(output, "\n    },\n    \"candidate_totals\": {");
    d_put(output, "\n      \"statement_candidates\": ");
    d_put_usize(output, timings.validation_statement_candidates);
    d_put(output, ",\n      \"parent_candidates\": ");
    d_put_usize(output, timings.validation_parent_candidates);
    d_put(output, ",\n      \"expression_positions\": ");
    d_put_usize(output, timings.validation_expression_positions);
    d_put(output, ",\n      \"syntax_candidates\": ");
    d_put_usize(output, timings.validation_syntax_candidates);
    d_put(output, ",\n      \"symbol_candidates\": ");
    d_put_usize(output, timings.validation_symbol_candidates);
    d_put(output, "\n    },\n    \"slowest_sources\": [\n");
    d_put(output, "      {\"source_record\": ");
    d_put_usize(output, timings.validation_slowest_source_record);
    d_put(output, ", \"milliseconds\": ");
    d_put_usize(output, timings.validation_slowest_source_ms);
    d_put(output, "},\n      {\"source_record\": ");
    d_put_usize(output, timings.validation_second_source_record);
    d_put(output, ", \"milliseconds\": ");
    d_put_usize(output, timings.validation_second_source_ms);
    d_put(output, "},\n      {\"source_record\": ");
    d_put_usize(output, timings.validation_third_source_record);
    d_put(output, ", \"milliseconds\": ");
    d_put_usize(output, timings.validation_third_source_ms);
    d_put(output, "}\n    ]\n  },\n  \"type_query_profile\": {\n");
    d_put(output, "    \"enabled\": ");
    if timings.profile_type_queries_enabled {
        d_put(output, "true");
    } else {
        d_put(output, "false");
    }
    d_put(output, ",\n    \"validation_queries\": ");
    d_put_usize(output, timings.validation_type_queries);
    d_put(output, ",\n    \"validation_cache_hits\": ");
    d_put_usize(output, timings.validation_type_cache_hits);
    d_put(output, ",\n    \"validation_uncached\": ");
    d_put_usize(output, timings.validation_type_uncached);
    d_put(output, ",\n    \"validation_distinct_uncached\": ");
    d_put_usize(output, timings.validation_type_distinct_uncached);
    d_put(output, ",\n    \"validation_repeated_uncached\": ");
    d_put_usize(output, timings.validation_type_repeated_uncached);
    d_put(output, ",\n    \"validation_failures\": ");
    d_put_usize(output, timings.validation_type_failures);
    d_put(output, ",\n    \"validation_uncached_by_kind\": {");
    d_put(output, "\n      \"name\": ");
    d_put_usize(output, timings.validation_type_name_uncached);
    d_put(output, ",\n      \"literal\": ");
    d_put_usize(output, timings.validation_type_literal_uncached);
    d_put(output, ",\n      \"unary\": ");
    d_put_usize(output, timings.validation_type_unary_uncached);
    d_put(output, ",\n      \"binary\": ");
    d_put_usize(output, timings.validation_type_binary_uncached);
    d_put(output, ",\n      \"assignment\": ");
    d_put_usize(output, timings.validation_type_assignment_uncached);
    d_put(output, ",\n      \"call\": ");
    d_put_usize(output, timings.validation_type_call_uncached);
    d_put(output, ",\n      \"other\": ");
    d_put_usize(output, timings.validation_type_other_uncached);
    d_put(output, "\n    }");
    d_put(output, ",\n    \"assignment_queries\": ");
    d_put_usize(output, timings.validation_assignment_type_queries);
    d_put(output, ",\n    \"assignment_cache_hits\": ");
    d_put_usize(output, timings.validation_assignment_type_cache_hits);
    d_put(output, ",\n    \"assignment_uncached\": ");
    d_put_usize(output, timings.validation_assignment_type_uncached);
    d_put(output, ",\n    \"assignment_distinct_uncached\": ");
    d_put_usize(output, timings.validation_assignment_type_distinct_uncached);
    d_put(output, ",\n    \"assignment_repeated_uncached\": ");
    d_put_usize(output, timings.validation_assignment_type_repeated_uncached);
    d_put(output, "\n  },\n  \"total_ms\": ");
    d_put_usize(output, timings.total_ms);
    d_put(output, ",\n  \"compiler_owned\": {\n");
    d_put(output, "    \"lex_parse_ms\": ");
    d_put_usize(output, timings.lex_parse_ms);
    d_put(output, ",\n    \"index_ms\": ");
    d_put_usize(output, timings.index_ms);
    d_put(output, ",\n    \"index_parts_ms\": {\n");
    d_put(output, "      \"nodes\": ");
    d_put_usize(output, timings.index_nodes_ms);
    d_put(output, ",\n      \"parents\": ");
    d_put_usize(output, timings.index_parents_ms);
    d_put(output, ",\n      \"statements\": ");
    d_put_usize(output, timings.index_statements_ms);
    d_put(output, ",\n      \"function_positions\": ");
    d_put_usize(output, timings.index_function_positions_ms);
    d_put(output, "\n    }");
    d_put(output, ",\n    \"ir_lower_ms\": ");
    d_put_usize(output, timings.ir_lower_ms);
    d_put(output, ",\n    \"c_emit_ms\": ");
    d_put_usize(output, timings.c_emit_ms);
    d_put(output, "\n  },\n  \"native_parallel_profile\": {\n");
    d_put(output, "    \"launch_completed\": ");
    if timings.native_parallel_launch_completed {
        d_put(output, "true");
    } else {
        d_put(output, "false");
    }
    d_put(output, ",\n    \"workers_wall_ms\": ");
    d_put_usize(output, timings.native_workers_wall_ms);
    d_put(output, ",\n    \"merge_wall_ms\": ");
    d_put_usize(output, timings.native_merge_ms);
    d_put(output, ",\n    \"chunk_walls_ms\": [");
    d_put_usize(output, timings.native_chunk_one_wall_ms);
    d_put(output, ", ");
    d_put_usize(output, timings.native_chunk_two_wall_ms);
    d_put(output, ", ");
    d_put_usize(output, timings.native_chunk_three_wall_ms);
    d_put(output, ", ");
    d_put_usize(output, timings.native_chunk_four_wall_ms);
    d_put(output, "]");
    d_put(output, ",\n    \"critical_chunk\": {\n");
    d_put(output, "      \"first_source\": ");
    d_put_usize(output, timings.native_critical_chunk_first);
    d_put(output, ",\n      \"end_source_exclusive\": ");
    d_put_usize(output, timings.native_critical_chunk_end);
    d_put(output, ",\n      \"wall_ms\": ");
    d_put_usize(output, timings.native_critical_chunk_ms);
    d_put(output, ",\n      \"lex_parse_ms\": ");
    d_put_usize(output, timings.native_critical_lex_parse_ms);
    d_put(output, ",\n      \"index_ms\": ");
    d_put_usize(output, timings.native_critical_index_ms);
    d_put(output, ",\n      \"acceptance_ms\": ");
    d_put_usize(output, timings.native_critical_acceptance_ms);
    d_put(output, ",\n      \"expression_ms\": ");
    d_put_usize(output, timings.native_critical_expression_ms);
    d_put(output, ",\n      \"assignment_ms\": ");
    d_put_usize(output, timings.native_critical_assignment_ms);
    d_put(output, ",\n      \"calls_ms\": ");
    d_put_usize(output, timings.native_critical_calls_ms);
    d_put(output, ",\n      \"ir_lower_ms\": ");
    d_put_usize(output, timings.native_critical_ir_lower_ms);
    d_put(output, ",\n      \"native_emit_ms\": ");
    d_put_usize(output, timings.native_critical_emit_ms);
    d_put(output, ",\n      \"type_queries\": ");
    d_put_usize(output, timings.native_critical_type_queries);
    d_put(output, ",\n      \"type_cache_hits\": ");
    d_put_usize(output, timings.native_critical_type_cache_hits);
    d_put(output, ",\n      \"type_uncached\": ");
    d_put_usize(output, timings.native_critical_type_uncached);
    d_put(output, ",\n      \"type_failures\": ");
    d_put_usize(output, timings.native_critical_type_failures);
    d_put(output, ",\n      \"assignment_type_queries\": ");
    d_put_usize(output, timings.native_critical_assignment_type_queries);
    d_put(output, ",\n      \"assignment_type_cache_hits\": ");
    d_put_usize(output, timings.native_critical_assignment_type_cache_hits);
    d_put(output, ",\n      \"assignment_type_uncached\": ");
    d_put_usize(output, timings.native_critical_assignment_type_uncached);
    d_put(output, "\n    }\n  },\n  \"native_emission_capacity\": {\n");
    d_put(output, "    \"code_reserved_bytes\": ");
    d_put_usize(output, timings.native_code_reserved_bytes);
    d_put(output, ",\n    \"code_used_bytes\": ");
    d_put_usize(output, timings.native_code_used_bytes);
    d_put(output, ",\n    \"relocation_reserved_records\": ");
    d_put_usize(output, timings.native_relocation_reserved_records);
    d_put(output, ",\n    \"relocation_used_records\": ");
    d_put_usize(output, timings.native_relocation_used_records);
    d_put(output, ",\n    \"constant_reserved_bytes\": ");
    d_put_usize(output, timings.native_constant_reserved_bytes);
    d_put(output, ",\n    \"constant_used_bytes\": ");
    d_put_usize(output, timings.native_constant_used_bytes);
    d_put(output, "\n  },\n  \"work\": {\n");
    d_put(output, "    \"syntax_nodes\": ");
    d_put_usize(output, timings.syntax_nodes);
    d_put(output, ",\n    \"functions\": ");
    d_put_usize(output, timings.functions);
    d_put(output, ",\n    \"instructions\": ");
    d_put_usize(output, timings.instructions);
    d_put(output, ",\n    \"output_bytes\": ");
    d_put_usize(output, timings.output_bytes);
    d_put(output, "\n  },\n  \"candidate_totals\": {\n");
    d_put(output, "    \"statement_candidates\": ");
    d_put_usize(output, timings.total_statement_candidates);
    d_put(output, ",\n    \"parent_candidates\": ");
    d_put_usize(output, timings.total_parent_candidates);
    d_put(output, ",\n    \"expression_positions\": ");
    d_put_usize(output, timings.total_expression_positions);
    d_put(output, ",\n    \"syntax_candidates\": ");
    d_put_usize(output, timings.total_syntax_candidates);
    d_put(output, ",\n    \"symbol_candidates\": ");
    d_put_usize(output, timings.total_symbol_candidates);
    d_put(output, "\n  },\n  \"slowest_function\": {\n");
    d_put(output, "    \"milliseconds\": ");
    d_put_usize(output, timings.slow_function_ms);
    d_put(output, ",\n    \"source_record\": ");
    d_put_usize(output, timings.slow_function_source);
    d_put(output, ",\n    \"syntax_node\": ");
    d_put_usize(output, timings.slow_function_node);
    d_put(output, ",\n    \"symbol\": ");
    d_put_usize(output, timings.slow_function_symbol);
    d_put(output, ",\n    \"name_start\": ");
    d_put_usize(output, timings.slow_function_name_start);
    d_put(output, ",\n    \"name_length\": ");
    d_put_usize(output, timings.slow_function_name_length);
    d_put(output, ",\n    \"statement_candidates\": ");
    d_put_usize(output, timings.slow_statement_candidates);
    d_put(output, ",\n    \"parent_candidates\": ");
    d_put_usize(output, timings.slow_parent_candidates);
    d_put(output, ",\n    \"expression_positions\": ");
    d_put_usize(output, timings.slow_expression_positions);
    d_put(output, ",\n    \"syntax_candidates\": ");
    d_put_usize(output, timings.slow_syntax_candidates);
    d_put(output, ",\n    \"symbol_candidates\": ");
    d_put_usize(output, timings.slow_symbol_candidates);
    d_put(output, "\n  },\n  \"next_slowest_functions\": [\n");
    d_put(output, "    {\"milliseconds\": ");
    d_put_usize(output, timings.second_function_ms);
    d_put(output, ", \"source_record\": ");
    d_put_usize(output, timings.second_function_source);
    d_put(output, ", \"syntax_node\": ");
    d_put_usize(output, timings.second_function_node);
    d_put(output, ", \"symbol\": ");
    d_put_usize(output, timings.second_function_symbol);
    d_put(output, ", \"name_start\": ");
    d_put_usize(output, timings.second_function_name_start);
    d_put(output, ", \"name_length\": ");
    d_put_usize(output, timings.second_function_name_length);
    d_put(output, "},\n    {\"milliseconds\": ");
    d_put_usize(output, timings.third_function_ms);
    d_put(output, ", \"source_record\": ");
    d_put_usize(output, timings.third_function_source);
    d_put(output, ", \"syntax_node\": ");
    d_put_usize(output, timings.third_function_node);
    d_put(output, ", \"symbol\": ");
    d_put_usize(output, timings.third_function_symbol);
    d_put(output, ", \"name_start\": ");
    d_put_usize(output, timings.third_function_name_start);
    d_put(output, ", \"name_length\": ");
    d_put_usize(output, timings.third_function_name_length);
    d_put(output, "}\n  ]\n}\n");
    if !output.ok {
        d_buffer_destroy(output);
        return false;
    }
    status written = file.write_text(
        timing_path, d_buffer_text(output)
    );
    d_buffer_destroy(output);
    return written.ok;
}

unsafe i32 build_windows_c_timed(
    text project_path,
    text output_executable,
    text generated_source,
    text runtime_root,
    text native_runtime_directory,
    text record_path,
    text tcc_executable,
    text timing_path
) {
    BuildTimings timings = build_timings_empty();
    usize total_started = process.monotonic_milliseconds();
    if emit_trusted_windows_c_timed(
        project_path, generated_source, timings
    ) != 0 {
        timings.total_ms =
            process.monotonic_milliseconds() - total_started;
        write_build_timings(timing_path, timings, false);
        return 1;
    }

    text common_source = path.join(
        path.join(runtime_root, "common/source"), "openc_runtime.c"
    );
    text windows_source = path.join(
        path.join(runtime_root, "windows/source"),
        "openc_platform_windows.c"
    );
    text native_source = path.join(
        native_runtime_directory, "openc_sh5_runtime.c"
    );
    text common_include = path.join(runtime_root, "common/source");
    DBuffer response = d_buffer_create(32768);
    d_put(response, "-m64\n-O2\n-o\n");
    c_put_response_path(response, output_executable);
    c_put_response_path(response, generated_source);
    c_put_response_path(response, common_source);
    c_put_response_path(response, windows_source);
    c_put_response_path(response, native_source);
    d_put(response, "-I\n"); c_put_response_path(response, common_include);
    d_put(response, "-I\n");
    c_put_response_path(response, native_runtime_directory);
    if !response.ok {
        d_buffer_destroy(response);
        return 1;
    }
    text response_path = path.join(
        path.directory(generated_source), "openc-tcc.rsp"
    );
    status response_written = file.write_text(
        response_path, d_buffer_text(response)
    );
    d_buffer_destroy(response);
    if !response_written.ok { return 1; }

    DBuffer command = d_buffer_create(
        text.byte_length(tcc_executable) +
        text.byte_length(response_path) + 16
    );
    d_put(command, "\""); d_put(command, tcc_executable);
    d_put(command, "\" @\""); d_put(command, response_path);
    d_put(command, "\"");
    if !command.ok {
        d_buffer_destroy(command);
        return 1;
    }
    i32 exit_code;
    text process_output;
    usize backend_started = process.monotonic_milliseconds();
    status ran = process.run(
        d_buffer_text(command), out exit_code, out process_output
    );
    timings.backend_ms =
        process.monotonic_milliseconds() - backend_started;
    timings.total_ms =
        process.monotonic_milliseconds() - total_started;
    d_buffer_destroy(command);

    text result = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"FAILED\",\n  \"backend\": \"c11-tinycc-win64\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false\n}\n";
    if !ran.ok {
        file.write_text(record_path, result);
        write_build_timings(timing_path, timings, false);
        return 1;
    }
    if exit_code == 0 {
        result = "{\n  \"schema\": \"openc-sh5-windows-build-v1\",\n  \"status\": \"PASS\",\n  \"backend\": \"c11-tinycc-win64\",\n  \"dmd_invoked\": false,\n  \"dub_invoked\": false,\n  \"python_invoked\": false\n}\n";
    } else {
        io.error(process_output);
    }
    status record_written = file.write_text(record_path, result);
    bool passed = record_written.ok && exit_code == 0;
    if !write_build_timings(timing_path, timings, passed) {
        return 1;
    }
    if !passed { return 1; }
    return 0;
}

unsafe i32 build_windows_c(
    text project_path,
    text output_executable,
    text generated_source,
    text runtime_root,
    text native_runtime_directory,
    text record_path,
    text tcc_executable
) {
    text timing_path = path.join(
        path.directory(record_path), "openc-build.timings.json"
    );
    return build_windows_c_timed(
        project_path, output_executable, generated_source,
        runtime_root, native_runtime_directory, record_path,
        tcc_executable, timing_path
    );
}
