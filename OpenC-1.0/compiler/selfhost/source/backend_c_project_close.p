import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void c_close_lowering_types_since(
    ref IrContext base,
    usize first_type
) {
    // Null lowering has a canonical implementation type that source-level
    // semantic analysis does not otherwise need to materialize.
    if first_type == 0 {
        semantic_derived_type(
            base.type_data, base.types, 13,
            semantic_type_void(), 0, true, false
        );

        // Out parameters become addressable reference storage in the IR.
        usize symbol = 0;
        while symbol < base.symbols.length {
            if read_record_field(base.symbol_data, symbol, 0) ==
                    resolution_symbol_parameter() &&
                read_record_field(base.detail_data, symbol, 3) == 1 {
                semantic_derived_type(
                    base.type_data, base.types, 12,
                    read_record_field(base.symbol_data, symbol, 4),
                    0, false, false
                );
            }
            symbol = symbol + 1;
        }
    }

    // Array slicing and owned-storage access can synthesize these forms while
    // lowering even when no declaration spells them explicitly.
    usize semantic_type_count = base.types.length;
    usize type_id = first_type;
    while type_id < semantic_type_count {
        usize kind = read_record_field(base.type_data, type_id, 0);
        if kind == 10 {
            semantic_derived_type(
                base.type_data, base.types, 11,
                read_record_field(base.type_data, type_id, 1),
                0, false, false
            );
        } else if kind == 15 {
            semantic_derived_type(
                base.type_data, base.types, 12,
                read_record_field(base.type_data, type_id, 1),
                0, false, false
            );
        }
        type_id = type_id + 1;
    }

    // Address lowering can point at any semantic or closure-created value.
    // Freeze one pointer form for each such type; do not recurse over the
    // pointers added by this loop.
    usize addressable_type_count = base.types.length;
    type_id = 0;
    while type_id < addressable_type_count {
        semantic_derived_type(
            base.type_data, base.types, 13,
            type_id, 0, false, false
        );
        type_id = type_id + 1;
    }
}

unsafe void c_close_lowering_types(ref IrContext base) {
    c_close_lowering_types_since(base, 0);
}

unsafe i32 c_emit_project(
    ref IrContext base,
    text output_source,
    usize output_capacity,
    usize entry_module,
    ref BuildTimings timings,
    bool validate_acceptance,
    ptr byte validation_source_ms,
    ptr byte parsed_source_cache,
    ref NativeArtifactOptions artifact_options,
    ref ModuleCacheState module_cache,
    bool semantic_cache_ready
) {
    usize selected_module = base.modules.length;
    bool trace_memory = backend_memory_trace_enabled();
    module_cache.native_objects =
        artifact_options.kind == native_artifact_cached_executable();
    if !semantic_cache_ready &&
        text.byte_length(artifact_options.cache_prefix) != 0 &&
        !artifact_options.cold_cache_pending {
        bool prepared = false;
        if artifact_options.source_partitions != 0 {
            prepared = source_partition_cache_prepare(
                base, parsed_source_cache, artifact_options.cache_prefix,
                entry_module, artifact_options.source_partitions,
                artifact_options.source_chunks, artifact_options.frontend_rows,
                artifact_options.frontend_projections,
                artifact_options.frontend_projection_length, artifact_options.cache_compiler_hash,
                true, base.types.length, module_cache, timings
            );
        } else {
            prepared = module_cache_prepare(
                base, parsed_source_cache, artifact_options.cache_prefix, entry_module,
                module_cache, timings
            );
        }
        if !prepared && !module_cache.native_objects {
            io.error("note[OPENC-MODULE-CACHE-FALLBACK]: unsupported key projection; full module build\n");
        }
    }
    bool module_selection = text.byte_length(artifact_options.module_name) != 0;
    if module_selection {
        usize candidate = 0;
        while candidate < base.modules.length {
            text name = interface_module_name(
                base.project_source, base.module_data, candidate
            );
            if name == artifact_options.module_name {
                selected_module = candidate;
            }
            candidate = candidate + 1;
        }
        if selected_module == base.modules.length {
            io.error("error[OPENC-MODULE-SELECT]: unknown module\n");
            return 1;
        }
    }
    // The fused validating path remains sequential and lets lowering create
    // only the derived types it actually needs.  Eagerly closing every type
    // before acceptance doubles the lookup set and defeats cache reuse.
    if !validate_acceptance ||
        (timings.emission_mode == 2 &&
            (artifact_options.source_chunks == 2 ||
             artifact_options.source_chunks == 4)) {
        c_close_lowering_types(base);
    }
    // Parallel native workers already enforce this exact immutable closure.
    // Size the coordinating indexes by the same live type set, rather than
    // initializing source-sized spare slots that no worker can ever access.
    if timings.emission_mode == 2 &&
        (artifact_options.source_chunks == 2 || artifact_options.source_chunks == 4) &&
        c_project_source_count(base) >= artifact_options.source_chunks {
        base.types.capacity = base.types.length;
    }
    usize native_layout_cache_bytes =
        (base.types.capacity + 1) * size_of(usize);
    ptr byte native_layout_sizes = memory.alloc(native_layout_cache_bytes);
    scope memory.free(native_layout_sizes);
    ptr byte native_layout_alignments = memory.alloc(
        native_layout_cache_bytes);
    scope memory.free(native_layout_alignments);
    ptr byte native_layout_states = memory.alloc(native_layout_cache_bytes);
    scope memory.free(native_layout_states);
    if timings.emission_mode == 2 {
        base.native_layout_size_cache = ir_pointer_alias(
            native_layout_sizes);
        base.native_layout_alignment_cache = ir_pointer_alias(
            native_layout_alignments);
        base.native_layout_state_cache = ir_pointer_alias(
            native_layout_states);
        usize native_layout_index = 0;
        while native_layout_index <= base.types.capacity {
            write_usize(native_layout_states,
                native_layout_index * size_of(usize), 0);
            native_layout_index = native_layout_index + 1;
        }
    }
    usize initial_output_capacity = output_capacity * 2 + 1048576;
    timings.native_stream_limit = 0;
    if timings.emission_mode == 2 {
        timings.native_stream_limit = initial_output_capacity;
        if initial_output_capacity > 1048576 { initial_output_capacity = 1048576; }
    }
    if timings.emission_mode == 2 &&
        (artifact_options.source_chunks == 2 || artifact_options.source_chunks == 4) &&
        c_project_source_count(base) >= artifact_options.source_chunks { initial_output_capacity = 1; }
    DBuffer output = d_buffer_create(initial_output_capacity);
    if timings.emission_mode == 1 {
        d_put(output, "{\"schema\":\"openc.native_backend_audit.v1\",\"scope\":\"all_project_functions\",\"native_backend_complete\":false,\"functions\":[\n");
    } else if timings.emission_mode == 0 {
    d_put(output, "/* OpenC SH-5 deterministic C11 backend output. */\n");
    d_put(output, "#define OPENC_RUNTIME_BUILD 1\n");
    d_put(output, "#include <stdbool.h>\n");
    d_put(output, "#include <stdint.h>\n");
    d_put(output, "#include <stddef.h>\n");
    d_put(output, "#include \"openc_sh5_runtime.h\"\n\n");
    c_emit_forward_types(base, output);
    c_emit_enum_types(base, output);
    c_emit_named_type_bodies(base, output);
    c_emit_compound_types(base, output);
    }

    usize function_bucket_capacity = ir_index_capacity(
        base.symbols.length * 2 + 1
    );
    ptr byte function_bucket_heads = memory.alloc(
        function_bucket_capacity * size_of(usize)
    );
    ptr byte function_bucket_next = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte function_parameter_first = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte function_parameter_count = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte parameter_next = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte function_local_range_first = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte function_local_range_end = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte type_aggregate_symbols = memory.alloc(
        (base.types.capacity + 1) * size_of(usize)
    );
    ptr byte aggregate_field_first = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte field_next = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte enum_item_value = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    ptr byte symbol_export_cache = memory.alloc(
        base.symbols.length + 1
    );
    scope memory.free(symbol_export_cache);
    usize export_symbol = 0;
    while export_symbol <= base.symbols.length {
        *(symbol_export_cache + export_symbol) = cast(byte, 0);
        export_symbol = export_symbol + 1;
    }
    ptr byte parameter_last = memory.alloc(
        (base.symbols.length + 1) * size_of(usize)
    );
    base.function_bucket_heads = ir_pointer_alias(function_bucket_heads);
    base.function_bucket_capacity = function_bucket_capacity;
    base.function_bucket_next = ir_pointer_alias(function_bucket_next);
    base.function_parameter_first = ir_pointer_alias(
        function_parameter_first
    );
    base.function_parameter_count = ir_pointer_alias(
        function_parameter_count
    );
    base.parameter_next = ir_pointer_alias(parameter_next);
    base.function_local_range_first = ir_pointer_alias(
        function_local_range_first
    );
    base.function_local_range_end = ir_pointer_alias(
        function_local_range_end
    );
    base.type_aggregate_symbols = ir_pointer_alias(
        type_aggregate_symbols
    );
    base.aggregate_field_first = ir_pointer_alias(
        aggregate_field_first
    );
    base.field_next = ir_pointer_alias(field_next);
    base.enum_item_value = ir_pointer_alias(enum_item_value);
    base.symbol_export_cache = ir_pointer_alias(symbol_export_cache);
    ir_initialize_symbol_indexes(base, parameter_last);
    memory.free(parameter_last);
    if trace_memory { backend_memory_trace_checkpoint("lowering-indexes", base.symbols.length, base.types.length); }
    if validate_acceptance {
        usize global_started = process.monotonic_milliseconds();
        usize found = acceptance_validate_module_cycles(
            base.project_source, base.project_root,
            base.module_data, base.modules, base.source_data
        );
        acceptance_report_count(
            "module_cycles", c_project_source_count(base), found
        );
        timings.validation_acceptance_errors =
            timings.validation_acceptance_errors + found;
        found = acceptance_validate_duplicate_functions(base);
        acceptance_report_count("duplicate_functions", 0, found);
        timings.validation_acceptance_errors =
            timings.validation_acceptance_errors + found;
        timings.validation_acceptance_ms =
            timings.validation_acceptance_ms +
            process.monotonic_milliseconds() - global_started;
    }
    if timings.emission_mode == 0 {
        c_emit_function_prototypes(base, output, entry_module);
    }

    bool emitted_parallel = false;
    if timings.emission_mode == 2 &&
        (artifact_options.source_chunks == 2 ||
            artifact_options.source_chunks == 4) &&
        c_project_source_count(base) >= artifact_options.source_chunks {
        ptr byte cache_offsets = null;
        usize source_partitions = 0;
        usize native_worker_count = artifact_options.source_chunks;
        if module_cache.enabled && artifact_options.source_partitions != 0 {
            if !module_cache.native_objects {
            usize identity_started = process.monotonic_milliseconds();
            module_cache.stable_hashes = d_buffer_create(
                base.symbols.length * 64 + 64
            );
            module_cache.stable_offsets = memory.alloc(
                (base.symbols.length + 1) * size_of(usize)
            );
            if module_cache.stable_hashes.data != null &&
                module_cache.stable_offsets != null {
                module_cache.stable_ready = coff_stable_prepare_cached(
                    base, parsed_source_cache, module_cache.stable_hashes,
                    module_cache.stable_offsets
                );
            }
            timings.coff_partition_identity_ms =
                process.monotonic_milliseconds() - identity_started;
            if !module_cache.stable_ready {
                if module_cache.stable_hashes.data != null {
                    d_buffer_destroy(module_cache.stable_hashes);
                }
                memory.free(module_cache.stable_offsets);
                module_cache.stable_hashes = DBuffer{
                    data = null, length = 0, capacity = 0, ok = true
                };
                module_cache.stable_offsets = null;
            }
            }
            cache_offsets = module_cache.offsets;
            source_partitions = artifact_options.source_partitions;
            if !source_partition_cache_evict_saved(
                module_cache, source_partitions
            ) { native_worker_count = 2; }
            // Shared frozen types and per-range output budgets let a cold
            // partition rebuild retain the requested four workers. A failed
            // saved-object eviction still falls back to two above.
        }
        timings.parallel_source_chunks = native_worker_count;
        emitted_parallel = c_emit_native_sources_chunked(
            base, output, output_capacity, entry_module, timings,
            validation_source_ms, parsed_source_cache,
            native_worker_count, cache_offsets, source_partitions,
            semantic_cache_ready, artifact_options, module_cache
        );
        if !emitted_parallel {
            io.error("error[OPENC-NATIVE-CHUNK-PROOF]: isolated source emission failed\n");
            memory.free(enum_item_value);
            memory.free(field_next);
            memory.free(aggregate_field_first);
            memory.free(type_aggregate_symbols);
            memory.free(function_local_range_end);
            memory.free(function_local_range_first);
            memory.free(parameter_next);
            memory.free(function_parameter_count);
            memory.free(function_parameter_first);
            memory.free(function_bucket_next);
            memory.free(function_bucket_heads);
            d_buffer_destroy(output);
            return 1;
        }
    }
    if timings.emission_mode == 0 && output_capacity >= 262144 && c_project_source_count(base) >= 16 {
        emitted_parallel = c_emit_sources_parallel(
            base, output, output_capacity, entry_module, timings
        );
    }
    if !emitted_parallel {
        usize module_index = 0;
        while module_index < base.modules.length {
            usize source_first = read_record_field(
                base.module_data, module_index, 2
            );
            usize source_count = read_record_field(
                base.module_data, module_index, 3
            );
            usize source_index = 0;
            while source_index < source_count {
                bool lower_source = !module_selection || module_index == selected_module;
                if module_cache.enabled {
                    usize cache_index = module_index;
                    if artifact_options.source_partitions != 0 {
                        cache_index = source_partition_index(
                            source_first + source_index,
                            c_project_source_count(base),
                            artifact_options.source_partitions
                        );
                    }
                    if read_usize(module_cache.offsets,
                        cache_index * size_of(usize)) != 0 {
                        lower_source = false;
                    }
                }
                bool emitted = c_emit_source_record_mode(
                    base, output, module_index,
                    source_first + source_index, entry_module, timings,
                    validate_acceptance, validation_source_ms,
                    parsed_source_cache, lower_source
                );
                resolution_release_cached_parsed_source(
                    parsed_source_cache, source_first + source_index
                );
                if !emitted {
                    io.print("OPENC-C-BACKEND-SOURCE-FAILED module=");
                    io.print(module_index); io.print(" source=");
                    io.println(source_first + source_index);
                    memory.free(field_next);
                    memory.free(enum_item_value);
                    memory.free(aggregate_field_first);
                    memory.free(type_aggregate_symbols);
                    memory.free(function_local_range_end);
                    memory.free(function_local_range_first);
                    memory.free(parameter_next);
                    memory.free(function_parameter_count);
                    memory.free(function_parameter_first);
                    memory.free(function_bucket_next);
                    memory.free(function_bucket_heads);
                    d_buffer_destroy(output);
                    return 1;
                }
                source_index = source_index + 1;
            }
            module_index = module_index + 1;
        }
    }
    if timings.emission_mode == 1 {
        d_put(output, "\n],\"function_count\":");
        d_put_usize(output, timings.functions);
        d_put(output, ",\"instruction_count\":");
        d_put_usize(output, timings.instructions);
        d_put(output, "}\n");
    } else if timings.emission_mode == 0 {
    d_put(output, "int main(int argc, char **argv) {\n");
    d_put(output, "    int result;\n");
    d_put(output, "    ocb_process_initialize(argc, argv);\n");
    d_put(output, "    result = (int)oc_entry_main();\n");
    d_put(output, "    ocb_process_finalize();\n");
    d_put(output, "    return result;\n}\n");
    }
    if timings.validation_acceptance_errors != 0 {
        if acceptance_private_records() { io.print("SEMANTIC_ERROR "); io.println(timings.validation_acceptance_errors); }
        memory.free(enum_item_value);
        memory.free(field_next);
        memory.free(aggregate_field_first);
        memory.free(type_aggregate_symbols);
        memory.free(function_local_range_end);
        memory.free(function_local_range_first);
        memory.free(parameter_next);
        memory.free(function_parameter_count);
        memory.free(function_parameter_first);
        memory.free(function_bucket_next);
        memory.free(function_bucket_heads);
        d_buffer_destroy(output);
        return 1;
    }
    if !output.ok {
        io.print("OPENC-C-BACKEND-BUFFER-EXHAUSTED length=");
        io.print(output.length); io.print(" capacity=");
        io.println(output.capacity);
        memory.free(enum_item_value);
        memory.free(field_next);
        memory.free(aggregate_field_first);
        memory.free(type_aggregate_symbols);
        memory.free(function_local_range_end);
        memory.free(function_local_range_first);
        memory.free(parameter_next);
        memory.free(function_parameter_count);
        memory.free(function_parameter_first);
        memory.free(function_bucket_next);
        memory.free(function_bucket_heads);
        d_buffer_destroy(output);
        return 1;
    }
    timings.output_bytes = output.length;
    if trace_memory { backend_memory_trace_checkpoint("lowering-complete", output.length, output.capacity); }
    if timings.emission_mode == 2 {
        memory.free(function_local_range_end);
        function_local_range_end = null;
        base.function_local_range_end = null;
        memory.free(function_local_range_first);
        function_local_range_first = null;
        base.function_local_range_first = null;
        memory.free(function_bucket_next);
        function_bucket_next = null;
        base.function_bucket_next = null;
        memory.free(function_bucket_heads);
        function_bucket_heads = null;
        base.function_bucket_heads = null;
        base.function_bucket_capacity = 0;
    }
    if timings.emission_mode == 2 && timings.source_bytes >= 1048576 { backend_prepare_large_compilation_memory(); }
    status written = status{ code = 1 };
    if trace_memory { backend_memory_trace_checkpoint("serialization-start", output.length, output.capacity); }
    if timings.emission_mode == 2 {
        if artifact_options.kind == native_artifact_cached_executable() &&
            module_cache.enabled {
            written = native_object_cache_write_image(
                base, output, output_source, artifact_options,
                module_cache, timings, entry_module);
        } else if artifact_options.kind == native_artifact_coff_object() {
            written = native_write_coff_object(
                base, output, output_source,
                artifact_options.stable_coff_symbols
            );
        } else if artifact_options.kind == native_artifact_module_coff_set() {
            if artifact_options.source_partitions != 0 {
                if module_cache.enabled {
                    written = source_partition_cache_write_set(
                        base, output, output_source,
                        artifact_options.linked_output_path,
                        artifact_options.cache_prefix,
                        artifact_options.source_partitions,
                        artifact_options.cache_project_key,
                        module_cache, timings
                    );
                } else {
                    written = native_write_source_partition_coff_set(
                        base, output, output_source,
                        artifact_options.linked_output_path,
                        artifact_options.source_partitions
                    );
                }
            } else if module_cache.enabled {
                written = module_cache_write_set(
                    base, output, output_source, artifact_options.cache_prefix,
                    artifact_options.linked_output_path,
                    artifact_options.cache_project_key,
                    module_cache, timings
                );
            } else {
                written = native_write_module_coff_set(
                    base, output, output_source,
                    artifact_options.linked_output_path
                );
            }
        } else if artifact_options.kind == native_artifact_static_library() {
            written = native_write_static_library(base, output, output_source);
        } else if artifact_options.kind == native_artifact_import_library() {
            written = native_write_import_library(
                base, artifact_options.dll_name, output_source
            );
        } else {
            if artifact_options.kind == native_artifact_executable() && artifact_options.cache_prefix == "" && artifact_options.cache_write_event == 0 {
                written = native_write_image_options_consuming(base, output, output_source, artifact_options);
            } else {
                written = native_write_image_options(base, output, output_source, artifact_options);
            }
        }
    } else {
        written = file.write_text(output_source, d_buffer_text(output));
    }
    d_buffer_destroy(output);
    memory.free(enum_item_value);
    memory.free(field_next);
    memory.free(aggregate_field_first);
    memory.free(type_aggregate_symbols);
    memory.free(function_local_range_end);
    memory.free(function_local_range_first);
    memory.free(parameter_next);
    memory.free(function_parameter_count);
    memory.free(function_parameter_first);
    memory.free(function_bucket_next);
    memory.free(function_bucket_heads);
    if !written.ok {
        if acceptance_private_records() { io.println("OPENC-C-BACKEND-WRITE-FAILED"); }
        return 1;
    }
    return 0;
}
