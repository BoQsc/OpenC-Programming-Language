import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe void backend_prepare_large_compilation_memory() {
    usize heap = 0; usize returned = 0; usize information = 1; usize[4] arguments = {0, 0, 0, 0};
    status opened = sh39_host_call("GetProcessHeap", reinterpret(ptr byte, &arguments), 0, heap);
    if !opened.ok || heap == 0 { return; }
    arguments[0] = heap; arguments[1] = 3; arguments[2] = sh28_address(reinterpret(ptr byte, &information)); arguments[3] = 8;
    sh39_host_call("HeapSetInformation", reinterpret(ptr byte, &arguments), 4, returned);
    arguments[0] = ~cast(usize, 0); arguments[1] = 204800; arguments[2] = 58720256; arguments[3] = 6;
    sh39_host_call("SetProcessWorkingSetSizeEx", reinterpret(ptr byte, &arguments), 4, returned);
}

unsafe bool backend_memory_trace_enabled() {
    ptr byte name = sh28_platform_utf16("OPENC_TRACE_NATIVE_MEMORY");
    if name == null { return false; } scope memory.free(name);
    usize[1] value = {0};
    usize[3] arguments = {sh28_address(name), sh28_address(reinterpret(ptr byte, &value)), 2};
    usize count = 0;
    status read = sh39_host_call("GetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 3, count);
    return read.ok && count == 1 && (value[0] & 65535) == 49;
}

unsafe bool backend_flow_threads_disabled() {
    ptr byte name = sh28_platform_utf16("OPENC_FLOW_THREADS");
    if name == null { return false; } scope memory.free(name);
    usize[1] value = {0}; usize returned = 0;
    usize[3] arguments = {sh28_address(name), sh28_address(reinterpret(ptr byte, &value)), 4};
    status read = sh39_host_call("GetEnvironmentVariableW", reinterpret(ptr byte, &arguments), 3, returned);
    return read.ok && returned == 3 && value[0] == 438093348975;
}

unsafe void backend_memory_trace_checkpoint(text phase, usize primary_bytes, usize secondary_bytes) {
    usize[10] counters = {80, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    usize[3] arguments = {~cast(usize, 0), sh28_address(reinterpret(ptr byte, &counters)), 80};
    usize returned = 0;
    status measured = sh39_host_call("K32GetProcessMemoryInfo", reinterpret(ptr byte, &arguments), 3, returned);
    DBuffer line = d_buffer_create(1024);
    d_put(line, "OPENC-NATIVE-MEM phase="); d_put(line, phase);
    d_put(line, " measured="); native_put_bool(line, measured.ok && returned != 0);
    d_put(line, " live="); d_put_usize(line, compiler_live_allocation_bytes());
    d_put(line, " private="); d_put_usize(line, counters[9]);
    d_put(line, " ws="); d_put_usize(line, counters[2]);
    d_put(line, " peak_ws="); d_put_usize(line, counters[1]);
    d_put(line, " primary="); d_put_usize(line, primary_bytes);
    d_put(line, " secondary="); d_put_usize(line, secondary_bytes); d_put_byte(line, 10);
    io.error(d_buffer_text(line)); d_buffer_destroy(line);
}

unsafe i32 emit_bootstrap_d_mode(
    text project_path,
    text output_directory,
    bool validate_semantics,
    bool c_backend,
    ref BuildTimings timings
) {
    NativeArtifactOptions options = native_artifact_default_options();
    return emit_bootstrap_d_mode_artifact(
        project_path, output_directory, validate_semantics,
        c_backend, timings, options
    );
}

unsafe i32 emit_bootstrap_d_mode_artifact(
    text project_path, text output_directory,
    bool validate_semantics, bool c_backend,
    ref BuildTimings timings, ref NativeArtifactOptions artifact_options
) {
    usize started = process.monotonic_milliseconds();
    usize requested_chunks = artifact_options.source_chunks;
    i32 result = emit_bootstrap_d_mode_artifact_once(
        project_path, output_directory, validate_semantics,
        c_backend, timings, artifact_options);
    if result != 0 && artifact_options.cache_retry_required {
        // Cached bytes can disappear between early validation and linking.
        // Release the first compilation's arenas before retrying the complete
        // validating path. The failed attempt has published no executable.
        bool profile = timings.profile_type_queries_enabled;
        timings = build_timings_empty();
        timings.emission_mode = 2;
        timings.profile_type_queries_enabled = profile;
        timings.object_cache_retries = 1;
        artifact_options.cache_retry_required = false;
        artifact_options.cache_prefix = "";
        artifact_options.source_partitions = 0;
        artifact_options.source_chunks = requested_chunks;
        result = emit_bootstrap_d_mode_artifact_once(
            project_path, output_directory, validate_semantics,
            c_backend, timings, artifact_options);
        timings.total_ms = process.monotonic_milliseconds() - started;
    }
    return result;
}

unsafe i32 emit_bootstrap_d_mode_artifact_once(
    text project_path,
    text output_directory,
    bool validate_semantics,
    bool c_backend,
    ref BuildTimings timings,
    ref NativeArtifactOptions artifact_options
) {
    usize total_started = process.monotonic_milliseconds();
    bool trace_memory = backend_memory_trace_enabled();
    if trace_memory { backend_memory_trace_checkpoint("frontend-start", 0, 0); }
    artifact_options.frontend_rows = null;
    artifact_options.frontend_projections = null;
    artifact_options.frontend_projection_length = 0;
    artifact_options.cache_compiler_hash = "";
    artifact_options.frontend_state = null;
    artifact_options.cold_cache_pending = false;
    artifact_options.cache_type_count = 0;
    usize phase_started = total_started;
    text project_source;
    status loaded_project = file.read_text(project_path, out project_source);
    if !loaded_project.ok { return 1; }
    usize project_length = text.byte_length(project_source);
    usize project_capacity = project_inventory_capacity(project_source);
    PackedBuffer modules = PackedBuffer{
        length = 0, capacity = project_capacity
    };
    PackedBuffer sources = PackedBuffer{
        length = 0, capacity = project_capacity
    };
    ptr byte module_data = memory.alloc(modules.capacity * record_stride());
    scope memory.free(module_data);
    ptr byte source_data = memory.alloc(sources.capacity * record_stride());
    scope memory.free(source_data);
    if !project_parse_json(
        project_source, module_data, modules, source_data, sources
    ) { return 1; }
    if trace_memory { backend_memory_trace_checkpoint("project-parsed", project_capacity * record_stride() * 2, project_length); }
    project_sort_modules(project_source, module_data, modules);
    text project_root = path.directory(project_path);
    usize total_source_length = 0;
    bool native_cache_sources_supported = true;
    usize module_index = 0;
    while module_index < modules.length {
        usize source_first = read_record_field(module_data, module_index, 2);
        usize source_count = read_record_field(module_data, module_index, 3);
        usize source_index = 0;
        while source_index < source_count {
            text source;
            status loaded = project_read_source_record(
                project_source, project_root, source_data,
                source_first + source_index, out source
            );
            if !loaded.ok { return 1; }
            if text.byte_length(source) > 131072 {
                native_cache_sources_supported = false;
            }
            total_source_length = total_source_length + text.byte_length(source);
            source_index = source_index + 1;
        }
        module_index = module_index + 1;
    }
    // The argument snapshot owns its independent LocalAlloc argv buffer.
    // Release the optional Shell32 load before large semantic/worker arenas;
    // small projects keep the startup gain without heap-allocation polling.
    if total_source_length >= 1048576 { compiler_release_argument_library(); }
    timings.project_load_ms =
        process.monotonic_milliseconds() - phase_started;
    timings.source_files = sources.length;
    timings.source_bytes = total_source_length;
    if timings.emission_mode == 2 && artifact_options.source_chunks == 0 {
        timings.auto_source_chunks = true;
        // The default policy keeps tiny projects serial and caps the input
        // size on which it will duplicate native worker state. Four chunks
        // target substantial multi-file work; two cover the middle range.
        // Each flow worker retains private indexes and parse scratch. Bound
        // concurrency for projects with hundreds of units so their live set
        // stays inside the same 64 MiB compiler working-set contract.
        if sources.length >= 4 && sources.length <= 256 && total_source_length >= 196608 &&
            total_source_length <= 3145728 {
            artifact_options.source_chunks = 4;
        } else if sources.length >= 2 &&
            total_source_length >= 196608 &&
            total_source_length <= module_cache_source_limit() {
            artifact_options.source_chunks = 2;
        } else {
            artifact_options.source_chunks = 1;
        }
    }

    if artifact_options.kind == native_artifact_cached_executable() {
        if !native_cache_sources_supported || sources.length < 2 || (artifact_options.source_chunks != 2 &&
                artifact_options.source_chunks != 4) {
            // Preserve the fast serial path and its lazy derived type IDs.
            artifact_options.cache_prefix = "";
            artifact_options.source_partitions = 0;
        } else if text.byte_length(artifact_options.cache_prefix) != 0 {
            if artifact_options.source_partitions == 0 {
                artifact_options.source_partitions = sources.length;
                if artifact_options.source_partitions > 32 {
                    artifact_options.source_partitions = 32;
                }
            }
            cli_file_create_directory(path.directory(artifact_options.cache_prefix));
        }
    }

    DBuffer project_cache_key = DBuffer{
        data = null, length = 0, capacity = 0, ok = true
    };
    ptr byte project_cache_key_cleanup_owner = reinterpret(ptr byte, &project_cache_key); scope d_buffer_destroy_owner(project_cache_key_cleanup_owner);
    if c_backend && validate_semantics && timings.emission_mode == 2 &&
        artifact_options.kind == native_artifact_module_coff_set() &&
        (artifact_options.source_chunks == 1 ||
            (artifact_options.source_partitions != 0 &&
                artifact_options.source_chunks == 4)) &&
        !timings.profile_type_queries_enabled &&
        text.byte_length(artifact_options.cache_prefix) != 0 {
        project_cache_key = d_buffer_create(65);
        bool keyed = false;
        if artifact_options.source_partitions != 0 {
            keyed = source_partition_project_key(
                project_source, project_root, module_data, modules,
                source_data, total_source_length,
                artifact_options.source_partitions,
                artifact_options.source_chunks, project_cache_key
            );
        } else {
            keyed = module_cache_project_key(
                project_source, project_root, module_data, modules,
                source_data, total_source_length, project_cache_key
            );
        }
        if keyed {
            artifact_options.cache_project_key = d_buffer_text(project_cache_key);
            usize cache_started = process.monotonic_milliseconds();
            i32 cached = module_cache_project_try(
                project_source, module_data, modules, output_directory,
                artifact_options.linked_output_path, artifact_options.cache_prefix,
                artifact_options.cache_project_key,
                artifact_options.source_partitions, timings
            );
            if cached != 0 {
                timings.lowering_emit_ms =
                    process.monotonic_milliseconds() - cache_started;
                timings.total_ms =
                    process.monotonic_milliseconds() - total_started;
                if cached == 1 { return 0; }
                return 1;
            }
        }
    }

    usize semantic_type_capacity =
        total_source_length / 8 + project_length + 65536;
    usize semantic_symbol_capacity =
        total_source_length / 4 + project_length + 65536;
    usize semantic_error_capacity =
        total_source_length / 4 + project_length + 8192;
    usize output_capacity = total_source_length * 8 + project_length + 65536;
    PackedBuffer types = PackedBuffer{
        length = 0, capacity = semantic_type_capacity
    };
    PackedBuffer symbols = PackedBuffer{
        length = 0, capacity = semantic_symbol_capacity
    };
    PackedBuffer errors = PackedBuffer{
        length = 0, capacity = semantic_error_capacity
    };
    ptr byte type_data = memory.alloc(types.capacity * record_stride());
    scope memory.free(type_data);
    DBuffer symbol_arena = d_buffer_create(1);
    ptr byte symbol_arena_owner = reinterpret(ptr byte, &symbol_arena);
    scope d_buffer_destroy_owner(symbol_arena_owner);
    ptr byte symbol_data = null;
    DBuffer detail_arena = d_buffer_create(1);
    ptr byte detail_arena_owner = reinterpret(ptr byte, &detail_arena);
    scope d_buffer_destroy_owner(detail_arena_owner);
    ptr byte detail_data = null;
    // Flow diagnostics are needed only through validation. Do not keep this
    // source-sized arena live during native emission and its worker copies.
    ptr byte error_data = null;
    semantic_initialize_types(type_data, types);

    // Native lowering reuses the exact parsed records produced by resolution.
    // The cache is proportional to live token/syntax records, not parser
    // capacity estimates, and is released on every return from this build.
    ptr byte parsed_source_cache = null;
    bool retain_parsed_sources = sources.length <= 256;
    if c_backend && timings.emission_mode != 0 {
        parsed_source_cache = memory.alloc(
            (sources.length + 1) * record_stride()
        );
    }
    scope resolution_release_parse_cache(
        parsed_source_cache, sources.length
    );
    usize counted_symbols = 0;
    bool symbol_capacity_counted = parsed_source_cache != null;
    ResolutionParseProfile declaration_parse_profile =
        resolution_parse_profile_empty();
    declaration_parse_profile.enabled = timings.profile_type_queries_enabled;

    NativeFrontendState frontend = native_frontend_empty();
    ptr byte frontend_owner = reinterpret(ptr byte, &frontend);
    scope native_frontend_destroy_owner(frontend_owner);
    if artifact_options.kind == native_artifact_cached_executable() &&
        !timings.profile_type_queries_enabled && parsed_source_cache != null {
        frontend = native_frontend_open(project_source, project_root,
            artifact_options.cache_prefix, sources.length, total_source_length,
            artifact_options.source_chunks, modules.length, source_data, module_data, timings);
        if frontend.compiler_hash.length == 64 {
            artifact_options.cache_compiler_hash = d_buffer_text(frontend.compiler_hash);
        }
        // The state now resides at its stable compilation owner address.
        // Hashing touches only its separate compiler-hash buffer while the
        // caller collects declarations and source contribution rows.
        native_frontend_begin_identity(frontend);
    }

    phase_started = process.monotonic_milliseconds();
    // Source-local lexing/parsing may run in private workers. Keep the
    // predeclaration and symbol passes below ordered: they mutate shared
    // type/symbol buffers and determine stable diagnostic/source order.
    // Large self-builds retain the serial parse path while the 256 MiB
    // child-private benchmark cap is in force.
    bool parallel_parsed = false;
    if parsed_source_cache != null && frontend.saved.length == 0 &&
        artifact_options.source_chunks == 4 &&
        sources.length >= 4 && sources.length <= 16 &&
        total_source_length <= 1048576 {
        usize parallel_parse_started = process.monotonic_milliseconds();
        parallel_parsed = resolution_parse_sources_parallel(
            project_source, project_root, source_data, sources.length,
            parsed_source_cache, timings.profile_type_queries_enabled,
            declaration_parse_profile
        );
        if timings.profile_type_queries_enabled {
            timings.declaration_parse_retained_ms =
                timings.declaration_parse_retained_ms +
                process.monotonic_milliseconds() - parallel_parse_started;
        }
        if !parallel_parsed { return 1; }
    }
    module_index = 0;
    while module_index < modules.length {
        usize first = read_record_field(module_data, module_index, 2);
        usize count = read_record_field(module_data, module_index, 3);
        usize index = 0;
        while index < count {
            usize source_record = first + index;
            if parsed_source_cache != null {
                if frontend.enabled {
                    text cached_source;
                    status cached_loaded = project_read_source_record(project_source,
                        project_root, source_data, source_record, out cached_source);
                    if cached_loaded.ok {
                        if native_frontend_predeclare_hit(frontend, source_record,
                                cached_source, type_data, types, timings) {
                            counted_symbols = counted_symbols + native_read_u32(frontend.rows, source_record * 232 + 228);
                            index = index + 1;
                            continue;
                        }
                    } else { frontend.enabled = false; }
                }
                usize declaration_part_started = 0;
                if timings.profile_type_queries_enabled {
                    declaration_part_started =
                        process.monotonic_milliseconds();
                }
                ResolutionParsedSource parsed =
                    resolution_cached_parsed_source(
                        parsed_source_cache, source_record
                    );
                if !parallel_parsed || !parsed.reusable {
                    parsed = resolution_parse_source_retained_profiled(
                        project_source, project_root, source_data,
                        source_record, declaration_parse_profile
                    );
                }
                if timings.profile_type_queries_enabled {
                    timings.declaration_parse_retained_ms =
                        timings.declaration_parse_retained_ms +
                        process.monotonic_milliseconds() -
                        declaration_part_started;
                }
                if parsed.token_data != null {
                    counted_symbols = counted_symbols + resolution_symbol_bound(parsed.syntax_data, parsed.syntax);
                    text source;
                    if timings.profile_type_queries_enabled {
                        declaration_part_started =
                            process.monotonic_milliseconds();
                    }
                    status source_status = project_read_source_record(
                        project_source, project_root, source_data,
                        source_record, out source
                    );
                    if timings.profile_type_queries_enabled {
                        timings.declaration_reread_ms =
                            timings.declaration_reread_ms +
                            process.monotonic_milliseconds() -
                            declaration_part_started;
                    }
                    if source_status.ok {
                        if timings.profile_type_queries_enabled {
                            declaration_part_started =
                                process.monotonic_milliseconds();
                        }
                        semantic_predeclare_parsed_source(
                            project_source, project_root,
                            module_data, modules, source_data,
                            module_index, source_record, type_data, types,
                            source, parsed.token_data, parsed.tokens,
                            parsed.syntax_data, parsed.syntax
                        );
                        native_frontend_finish_predeclare(frontend, source_record,
                            source, types, parsed);
                        if timings.profile_type_queries_enabled {
                            timings.declaration_predeclare_ms =
                                timings.declaration_predeclare_ms +
                                process.monotonic_milliseconds() -
                                declaration_part_started;
                        }
                    }
                } else { symbol_capacity_counted = false; }
                if retain_parsed_sources {
                    resolution_cache_parsed_source(parsed_source_cache, source_record, parsed);
                }
                if !retain_parsed_sources || !parsed.reusable {
                    resolution_release_parsed_source(parsed);
                }
            } else {
                semantic_predeclare_source(
                    project_source, project_root, module_data, modules,
                    source_data, module_index, source_record,
                    type_data, types
                );
            }
            index = index + 1;
        }
        module_index = module_index + 1;
    }
    timings.declarations_ms =
        process.monotonic_milliseconds() - phase_started;
    frontend.predecl_count = types.length;
    timings.declaration_read_ms = declaration_parse_profile.read_ms;
    timings.declaration_lex_ms = declaration_parse_profile.lex_ms;
    timings.declaration_parse_ms = declaration_parse_profile.parse_ms;
    timings.declaration_compact_ms = declaration_parse_profile.compact_ms;
    if symbol_capacity_counted && counted_symbols + 1 < symbols.capacity {
        symbols.capacity = counted_symbols + 1;
    }
    d_buffer_destroy(symbol_arena); symbol_arena = d_buffer_create(symbols.capacity * record_stride());
    symbol_data = symbol_arena.data;
    d_buffer_destroy(detail_arena); detail_arena = d_buffer_create(symbols.capacity * record_stride());
    detail_data = detail_arena.data;
    phase_started = process.monotonic_milliseconds();
    module_index = 0;
    while module_index < modules.length {
        usize first = read_record_field(module_data, module_index, 2);
        usize count = read_record_field(module_data, module_index, 3);
        usize index = 0;
        while index < count {
            usize source_record = first + index;
            if native_frontend_resolution_hit(frontend, source_record,
                    type_data, types, symbol_data, detail_data, symbols, timings) {
                index = index + 1;
                continue;
            }
            if parsed_source_cache != null {
                ResolutionParsedSource parsed =
                    resolution_cached_parsed_source(
                        parsed_source_cache, source_record
                    );
                bool parsed_owned = false;
                if parsed.token_data == null && frontend.rows.data != null {
                    parsed = resolution_parse_source_retained_profiled(project_source,
                        project_root, source_data, source_record, declaration_parse_profile);
                    parsed_owned = true;
                    if retain_parsed_sources && parsed.reusable {
                        resolution_cache_parsed_source(parsed_source_cache, source_record, parsed);
                        parsed_owned = false;
                    }
                }
                if parsed.reusable {
                    text source;
                    status source_status = project_read_source_record(
                        project_source, project_root, source_data,
                        source_record, out source
                    );
                    if source_status.ok {
                        resolution_collect_parsed_source_symbols(
                            project_source, project_root,
                            module_data, modules, source_data,
                            module_index, source_record,
                            type_data, types,
                            symbol_data, detail_data, symbols,
                            source, parsed.token_data, parsed.tokens,
                            parsed.syntax_data, parsed.syntax
                        );
                    }
                } else {
                    resolution_collect_source_symbols(
                        project_source, project_root,
                        module_data, modules, source_data,
                        module_index, source_record,
                        type_data, types,
                        symbol_data, detail_data, symbols
                    );
                }
                if parsed_owned { resolution_release_parsed_source(parsed); }
            } else {
                resolution_collect_source_symbols(
                    project_source, project_root, module_data, modules,
                    source_data, module_index, source_record,
                    type_data, types, symbol_data, detail_data, symbols
                );
            }
            native_frontend_finish_resolution(frontend, source_record, types, symbols);
            index = index + 1;
        }
        module_index = module_index + 1;
    }
    timings.resolution_ms =
        process.monotonic_milliseconds() - phase_started;
    // Resolution has collected every global, parameter and local symbol.
    // Later phases only read these records. Release the conservative source-
    // sized spare capacity before validation and parallel emission coexist.
    usize frozen_symbol_bytes = (symbols.length + 1) * record_stride();
    ptr byte frozen_symbols = memory.alloc(frozen_symbol_bytes);
    text.copy_utf8_unchecked(frozen_symbols, text.from_utf8(symbol_data, frozen_symbol_bytes));
    memory.free(symbol_arena.data);
    symbol_arena.data = frozen_symbols; symbol_arena.capacity = frozen_symbol_bytes;
    symbol_data = frozen_symbols;
    ptr byte frozen_details = memory.alloc(frozen_symbol_bytes);
    text.copy_utf8_unchecked(frozen_details, text.from_utf8(detail_data, frozen_symbol_bytes));
    memory.free(detail_arena.data);
    detail_arena.data = frozen_details; detail_arena.capacity = frozen_symbol_bytes;
    if trace_memory { backend_memory_trace_checkpoint("resolution-compacted", frozen_symbol_bytes * 2, types.length * record_stride()); }
    detail_data = frozen_details;
    symbols.capacity = symbols.length + 1;
    if frontend.saved.data != null {
        d_buffer_destroy(frontend.saved);
        frontend.saved = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    }
    if frontend.enabled {
        artifact_options.cache_type_count = types.length;
        artifact_options.frontend_rows = frontend.rows.data;
        artifact_options.frontend_projections = frontend.projections.data;
        artifact_options.frontend_projection_length = frontend.projections.length;
        artifact_options.frontend_state = reinterpret(ptr byte, &frontend);
        artifact_options.cold_cache_pending = frontend.deferred;
    }
    ModuleCacheState semantic_cache = module_cache_empty();
    ptr byte semantic_cache_owner = reinterpret(ptr byte, &semantic_cache);
    scope module_cache_destroy_owner(semantic_cache_owner);
    bool semantic_cache_ready = false;
    // Global declarations are frozen here. Reuse the selected entry through
    // validation, key preparation and linking instead of rereading names in
    // every cache stage. Validation never adds or renames global functions.
    usize resolved_entry = modules.length;
    bool resolved_entry_ready = false;
    if validate_semantics && c_backend && timings.emission_mode == 2 &&
        (artifact_options.kind == native_artifact_module_coff_set() ||
            artifact_options.kind == native_artifact_cached_executable()) &&
        artifact_options.source_partitions != 0 &&
        (artifact_options.source_chunks == 2 ||
         artifact_options.source_chunks == 4) &&
        sources.length >= artifact_options.source_chunks &&
        text.byte_length(artifact_options.cache_prefix) != 0 &&
        !artifact_options.cold_cache_pending {
        IrContext prepared_base = backend_base_context(
            project_source, project_root, module_data, modules,
            source_data, type_data, types, symbol_data, detail_data,
            symbols, 1
        );
        resolved_entry = ir_entry_module(
            project_source, project_root, source_data,
            symbol_data, detail_data, symbols, modules.length
        );
        resolved_entry_ready = true;
        semantic_cache.native_objects =
            artifact_options.kind == native_artifact_cached_executable();
        semantic_cache_ready = source_partition_cache_prepare(
            prepared_base, parsed_source_cache,
            artifact_options.cache_prefix, resolved_entry,
            artifact_options.source_partitions,
            artifact_options.source_chunks, artifact_options.frontend_rows,
            artifact_options.frontend_projections,
            artifact_options.frontend_projection_length, artifact_options.cache_compiler_hash,
            true, prepared_base.types.length, semantic_cache, timings
        );
        if semantic_cache_ready {
            semantic_cache_ready = source_partition_cache_evict_saved(
                semantic_cache, artifact_options.source_partitions
            );
        }
        if !semantic_cache_ready {
            module_cache_destroy(semantic_cache);
            semantic_cache = module_cache_empty();
            if artifact_options.kind == native_artifact_cached_executable() {
                artifact_options.cache_prefix = "";
            }
        }
    }
    phase_started = process.monotonic_milliseconds();
    usize acceptance_errors = 0;
    bool fuse_native_acceptance = false;
    ptr byte validation_source_ms = memory.alloc(
        (sources.length + 1) * size_of(usize)
    );
    scope memory.free(validation_source_ms);
    if validate_semantics {
        error_data = diagnostic_buffer_create(errors.capacity);
        if error_data == null { return 1; }
        usize validation_source = 0;
        while validation_source <= sources.length {
            write_usize(
                validation_source_ms,
                validation_source * size_of(usize),
                0
            );
            validation_source = validation_source + 1;
        }
        timings.validation_initial_live_bytes =
            compiler_live_allocation_bytes();
        usize flow_started = process.monotonic_milliseconds();
        bool project_has_pointer_symbol = flow_project_has_pointer_symbol(
            type_data, symbol_data, symbols
        );
        bool project_has_unsafe_function =
            flow_project_has_unsafe_function(
                project_source, project_root, source_data,
                symbol_data, detail_data, symbols
            );
        bool parallel_flow = c_backend && timings.emission_mode == 2 &&
            (artifact_options.source_chunks == 2 ||
             artifact_options.source_chunks == 4) &&
            sources.length >= 2 && total_source_length >= 196608;
        ptr byte semantic_cache_offsets = null;
        if semantic_cache_ready {
            semantic_cache_offsets = semantic_cache.offsets;
        }
        if parallel_flow {
            usize flow_worker_count = 2;
            if artifact_options.source_chunks == 4 &&
                sources.length >= 32 && sources.length <= 256 && total_source_length >= 1048576 {
                flow_worker_count = 4;
            }
            timings.parallel_flow_workers = flow_worker_count;
            if !flow_validate_project_parallel(
                project_source, project_root, module_data, modules,
                source_data, sources, type_data, symbol_data, detail_data,
                symbols, project_has_pointer_symbol,
                project_has_unsafe_function, parsed_source_cache,
                validation_source_ms, error_data, errors, timings,
                flow_worker_count,
                semantic_cache_offsets,
                artifact_options.source_partitions
            ) {
                timings.validation_ms =
                    process.monotonic_milliseconds() - phase_started;
                timings.total_ms =
                    process.monotonic_milliseconds() - total_started;
                diagnostic_buffer_destroy(error_data);
                return 1;
            }
        } else {
        module_index = 0;
        while module_index < modules.length {
            usize first = read_record_field(module_data, module_index, 2);
            usize count = read_record_field(module_data, module_index, 3);
            usize index = 0;
            while index < count {
                usize source_record = first + index;
                if semantic_cache_ready &&
                    source_partition_cache_source_hit(
                        semantic_cache.offsets,
                        artifact_options.source_partitions,
                        sources.length, source_record
                    ) {
                    write_usize(validation_source_ms,
                        source_record * size_of(usize), 0);
                    timings.object_cache_flow_sources_skipped =
                        timings.object_cache_flow_sources_skipped + 1;
                    index = index + 1;
                    continue;
                }
                usize source_started = process.monotonic_milliseconds();
                flow_validate_source(
                    project_source, project_root, module_data, modules,
                    source_data, module_index, source_record,
                    type_data, symbol_data, detail_data, symbols,
                    project_has_pointer_symbol,
                    project_has_unsafe_function,
                    parsed_source_cache,
                    error_data, errors, timings, 0
                );
                write_usize(
                    validation_source_ms,
                    source_record * size_of(usize),
                    process.monotonic_milliseconds() - source_started
                );
                usize validation_live = compiler_live_allocation_bytes();
                if validation_live > timings.validation_peak_live_bytes {
                    timings.validation_peak_live_bytes = validation_live;
                    timings.validation_peak_source_record = source_record;
                }
                timings.validation_file_cache_hits =
                    compiler_file_cache_hits();
                timings.validation_file_cache_misses =
                    compiler_file_cache_misses();
                timings.validation_path_cache_hits =
                    compiler_path_cache_hits();
                timings.validation_path_cache_misses =
                    compiler_path_cache_misses();
                if validation_live > 402653184 {
                    io.error("error[OPENC-VALIDATION-MEMORY-BUDGET]: live allocation payload exceeds 384 MiB; see timing report\n");
                    timings.validation_ms =
                        process.monotonic_milliseconds() - phase_started;
                    timings.total_ms =
                        process.monotonic_milliseconds() - total_started;
                    diagnostic_buffer_destroy(error_data);
                    return 1;
                }
                index = index + 1;
            }
            module_index = module_index + 1;
        }
        }
        timings.validation_flow_ms =
            process.monotonic_milliseconds() - flow_started;
        fuse_native_acceptance = c_backend &&
            timings.emission_mode == 2 && errors.length == 0;
        if !fuse_native_acceptance {
            usize acceptance_started = process.monotonic_milliseconds();
            acceptance_errors = acceptance_validate_project(
                project_source, project_root, module_data, modules,
                source_data, sources, type_data, types,
                symbol_data, detail_data, symbols,
                validation_source_ms, timings
            );
            timings.validation_acceptance_ms =
                process.monotonic_milliseconds() - acceptance_started;
            validation_source = 0;
            while validation_source < sources.length {
                build_timings_record_validation_source(
                    timings,
                    validation_source,
                    read_usize(
                        validation_source_ms,
                        validation_source * size_of(usize)
                    )
                );
                validation_source = validation_source + 1;
            }
        }
    }
    timings.validation_ms =
        process.monotonic_milliseconds() - phase_started;
    timings.diagnostic_reserved_bytes = diagnostic_buffer_bytes(error_data, false);
    timings.diagnostic_committed_bytes = diagnostic_buffer_bytes(error_data, true);
    if errors.length + acceptance_errors != 0 {
        if errors.length != 0 {
            sh38_native_flow_diagnostics(project_source, project_root, source_data, sources.length, error_data, errors);
            if acceptance_private_records() { flow_emit_errors(module_data, modules, error_data, errors); }
        }
        if acceptance_errors != 0 && acceptance_private_records() {
            io.print("SEMANTIC_ERROR ");
            io.println(acceptance_errors);
        }
        timings.total_ms =
            process.monotonic_milliseconds() - total_started;
        diagnostic_buffer_destroy(error_data);
        return 1;
    }

    diagnostic_buffer_destroy(error_data);

    if trace_memory { backend_memory_trace_checkpoint("validation-complete", symbols.length, sources.length); }
    if c_backend && timings.emission_mode == 2 && total_source_length >= 1048576 { backend_prepare_large_compilation_memory(); }
    // Public `openc check` uses the production flow and acceptance pipeline
    // but does not need IR lowering, machine-code emission, or a PE image.
    if timings.emission_mode == 3 {
        if text.byte_length(artifact_options.interface_report_path) != 0 &&
            !interface_fingerprint_write(
                project_source, project_root, module_data, modules,
                source_data, artifact_options.interface_report_path,
                total_source_length, symbols.length
            ) {
            timings.total_ms =
                process.monotonic_milliseconds() - total_started;
            return 1;
        }
        timings.total_ms =
            process.monotonic_milliseconds() - total_started;
        return 0;
    }

    usize entry = resolved_entry;
    if !resolved_entry_ready {
        entry = ir_entry_module(project_source, project_root, source_data,
            symbol_data, detail_data, symbols, modules.length);
    }
    usize next_value = 1;
    IrContext base = backend_base_context(
        project_source, project_root, module_data, modules,
        source_data, type_data, types, symbol_data, detail_data,
        symbols, next_value
    );
    base.profile_type_queries_enabled = timings.profile_type_queries_enabled;
    phase_started = process.monotonic_milliseconds();
    if c_backend {
        i32 c_result = c_emit_project(
            base, output_directory, output_capacity, entry, timings,
            fuse_native_acceptance, validation_source_ms,
            parsed_source_cache, artifact_options,
            semantic_cache, semantic_cache_ready
        );
        timings.frontend_prepare_parallel = frontend.prepare_parallel;
        timings.frontend_identity_parallel = frontend.identity_parallel;
        if c_result == 0 && frontend.enabled &&
            text.byte_length(artifact_options.cache_prefix) != 0 {
            if !native_frontend_publish(frontend, artifact_options.cache_prefix,
                    type_data, types, symbol_data, detail_data, symbols) {
                timings.frontend_publish_failures = timings.frontend_publish_failures + 1;
            }
        }
        usize lowering_elapsed =
            process.monotonic_milliseconds() - phase_started;
        if fuse_native_acceptance {
            usize validation_source = 0;
            while validation_source < sources.length {
                build_timings_record_validation_source(
                    timings,
                    validation_source,
                    read_usize(
                        validation_source_ms,
                        validation_source * size_of(usize)
                    )
                );
                validation_source = validation_source + 1;
            }
            if timings.parallel_source_chunks != 0 {
                // Worker acceptance timings are summed elapsed times, not
                // wall time; the whole fused stage belongs in this phase.
                timings.validation_ms = timings.validation_flow_ms;
            } else {
                timings.validation_ms = timings.validation_flow_ms +
                    timings.validation_acceptance_ms;
                if lowering_elapsed >= timings.validation_acceptance_ms {
                    lowering_elapsed = lowering_elapsed -
                        timings.validation_acceptance_ms;
                }
            }
        }
        timings.lowering_emit_ms = lowering_elapsed;
        timings.total_ms =
            process.monotonic_milliseconds() - total_started;
        return c_result;
    }
    module_index = 0;
    while module_index < modules.length {
        base.module_index = module_index;
        text module_name = project_slice(
            project_source,
            read_record_field(module_data, module_index, 0),
            read_record_field(module_data, module_index, 1)
        );
        DBuffer output = d_buffer_create(output_capacity);
        d_emit_header(base, output, module_name);
        d_emit_type_declarations(base, output, module_index);

        usize source_first = read_record_field(module_data, module_index, 2);
        usize source_count = read_record_field(module_data, module_index, 3);
        usize source_index = 0;
        while source_index < source_count {
            usize source_record = source_first + source_index;
            text source;
            status emission_loaded = project_read_source_record(
                project_source, project_root, source_data,
                source_record, out source
            );
            if !emission_loaded.ok { d_buffer_destroy(output); return 1; }
            usize source_length = text.byte_length(source);
            PackedBuffer tokens = PackedBuffer{
                length = 0, capacity = source_length + 2
            };
            PackedBuffer diagnostics = PackedBuffer{
                length = 0, capacity = source_length * 4 + 8
            };
            ptr byte token_data = memory.alloc(
                tokens.capacity * record_stride()
            );
            ptr byte diagnostic_data = memory.alloc(
                diagnostics.capacity * record_stride()
            );
            lex_source(
                source, token_data, tokens,
                diagnostic_data, diagnostics
            );
            PackedBuffer syntax = PackedBuffer{
                length = 0, capacity = tokens.length * 6 + 8
            };
            ptr byte syntax_data = memory.alloc(
                syntax.capacity * record_stride()
            );
            parse_source_syntax(
                source, token_data, tokens, syntax_data, syntax,
                diagnostic_data, diagnostics
            );
            PackedBuffer blocks = PackedBuffer{
                length = 0, capacity = source_length + 32
            };
            PackedBuffer instructions = PackedBuffer{
                length = 0, capacity = source_length * 3 + 64
            };
            PackedBuffer operands = PackedBuffer{
                length = 0, capacity = source_length * 4 + 64
            };
            ptr byte block_data = memory.alloc(blocks.capacity * record_stride());
            ptr byte instruction_data = memory.alloc(
                instructions.capacity * record_stride()
            );
            ptr byte instruction_detail = memory.alloc(
                instructions.capacity * record_stride()
            );
            ptr byte operand_data = memory.alloc(
                operands.capacity * record_stride()
            );
            ptr byte local_values = memory.alloc(
                (symbols.length + 1) * size_of(usize)
            );
            ptr byte name_cache = memory.alloc(
                (syntax.length + 1) * size_of(usize)
            );
            ptr byte call_cache = memory.alloc(
                (syntax.length + 1) * size_of(usize)
            );
            usize cache_node = 0;
            while cache_node <= syntax.length {
                write_usize(
                    name_cache, cache_node * size_of(usize), 0
                );
                write_usize(
                    call_cache, cache_node * size_of(usize), 0
                );
                cache_node = cache_node + 1;
            }
            ptr byte break_data = memory.alloc(
                (syntax.length + 1) * size_of(usize)
            );
            ptr byte continue_data = memory.alloc(
                (syntax.length + 1) * size_of(usize)
            );
            IrContext context = IrContext{
                project_source = project_source,
                project_root = project_root,
                source = source,
                module_data = ir_pointer_alias(module_data),
                modules = modules,
                source_data = ir_pointer_alias(source_data),
                type_data = ir_pointer_alias(type_data),
                types = types,
                symbol_data = ir_pointer_alias(symbol_data),
                detail_data = ir_pointer_alias(detail_data),
                symbols = symbols,
                token_data = ir_pointer_alias(token_data),
                tokens = tokens,
                syntax_data = ir_pointer_alias(syntax_data),
                syntax = syntax,
                module_index = module_index,
                source_record = source_record,
                function_node = 0,
                function_symbol = 0,
                function_alloc_probe_node = 0,
                function_alloc_probe_state = 0,
                native_compact_updates = false,
                function_result = 0,
                function_local_first = 0,
                function_local_end = 0,
                name_cache = ir_pointer_alias(name_cache),
                spelling_cache = null,
                spelling_cache_capacity = 0,
                call_cache = ir_pointer_alias(call_cache),
                call_argument_first = null,
                call_argument_last = null,
                argument_next = null,
                type_cache = null,
                resolved_type_ref_cache = null,
                left_expression_cache = null,
                right_expression_cache = null,
                block_parent_cache = null,
                control_parent_cache = null,
                statement_nodes = null,
                statement_count = 0,
                block_statement_first = null,
                statement_next = null,
                control_block_first = null,
                block_next = null,
                control_child_first = null,
                control_child_next = null,
                initializer_field_first = null,
                initializer_field_next = null,
                initializer_field_owner = null,
                array_element_first = null,
                array_element_next = null,
                block_nodes = null,
                block_count = 0,
                control_nodes = null,
                control_count = 0,
                expression_nodes = null,
                expression_count = 0,
                call_nodes = null,
                call_count = 0,
                expression_start_heads = null,
                expression_start_capacity = 0,
                expression_start_next = null,
                expression_next_start = null,
                function_at_position = null,
                name_nodes = null,
                name_count = 0,
                type_ref_nodes = null,
                type_ref_count = 0,
                declaration_symbol_cache = null,
                top_symbols = null,
                top_symbol_count = 0,
                function_bucket_heads = null,
                function_bucket_capacity = 0,
                function_bucket_next = null,
                function_parameter_first = null,
                function_parameter_count = null,
                parameter_next = null,
                function_local_range_first = null,
                function_local_range_end = null,
                type_aggregate_symbols = null,
                aggregate_field_first = null,
                field_next = null,
                enum_item_value = null,
                symbol_export_cache = null,
                native_layout_size_cache = null,
                native_layout_alignment_cache = null,
                native_layout_state_cache = null,
                local_values = ir_pointer_alias(local_values),
                block_data = ir_pointer_alias(block_data),
                blocks = blocks,
                instruction_data = ir_pointer_alias(instruction_data),
                instruction_detail = ir_pointer_alias(instruction_detail),
                instructions = instructions,
                operand_data = ir_pointer_alias(operand_data),
                operands = operands,
                break_data = ir_pointer_alias(break_data),
                break_depth = 0,
                continue_data = ir_pointer_alias(continue_data),
                continue_depth = 0,
                current_block = 0,
                next_value = next_value,
                profile_statement_candidates = 0,
                profile_parent_candidates = 0,
                profile_expression_positions = 0,
                profile_syntax_candidates = 0,
                profile_symbol_candidates = 0,
                profile_type_queries_enabled = false,
                profile_type_seen = null,
                profile_type_queries = 0,
                profile_type_cache_hits = 0,
                profile_type_uncached = 0,
                profile_type_distinct_uncached = 0,
                profile_type_repeated_uncached = 0,
                profile_type_failures = 0,
                profile_type_name_uncached = 0,
                profile_type_literal_uncached = 0,
                profile_type_unary_uncached = 0,
                profile_type_binary_uncached = 0,
                profile_type_assignment_uncached = 0,
                profile_type_call_uncached = 0,
                profile_type_other_uncached = 0,
                suppress_acceptance_diagnostics = false,
        acceptance_diagnostic_sink = null, tooling_entry_symbol = 0
            };
            ir_initialize_local_values(context);
            usize node = 0;
            while node < syntax.length {
                if read_record_field(syntax_data, node, 0) == 2 {
                    usize body = ir_largest_direct_block(context, node);
                    usize owner = ir_owner_symbol(
                        context, node,
                        resolution_symbol_function(), 0
                    );
                    if body >= syntax.length || owner == 0 || byte_at_or_zero(
                            source,
                            read_record_field(syntax_data, body, 1)
                        ) != 123 {
                        io.print("OPENC-D-BACKEND-INTERNAL source=");
                        io.print(source_record);
                        io.print(" node=");
                        io.print(node);
                        io.print(" body=");
                        io.print(body);
                        io.print(" syntax=");
                        io.print(syntax.length);
                        io.print(" start=");
                        io.print(read_record_field(syntax_data, body, 1));
                        io.print(" byte=");
                        io.print(cast(usize, byte_at_or_zero(
                            source,
                            read_record_field(syntax_data, body, 1)
                        )));
                        io.print(" length=");
                        io.print(text.byte_length(source));
                        io.print(" owner=");
                        io.println(owner);
                        d_buffer_destroy(output);
                        return 1;
                    }
                    ir_lower_function(context, node, owner - 1);
                    d_emit_function(context, output, owner - 1, entry);
                }
                node = node + 1;
            }
            next_value = context.next_value;
            types = context.types;
            memory.free(continue_data);
            memory.free(break_data);
            memory.free(call_cache);
            memory.free(name_cache);
            memory.free(local_values);
            memory.free(context.operand_data);
            memory.free(context.instruction_detail);
            memory.free(context.instruction_data);
            memory.free(context.block_data);
            memory.free(syntax_data);
            memory.free(diagnostic_data);
            memory.free(token_data);
            source_index = source_index + 1;
        }
        if module_index == entry {
            d_put(output, "int main(string[] args) {\n");
            d_put(output, "    initializeArguments(args.length > 1 ? args[1 .. $] : []);\n");
            d_put(output, "    try return cast(int) __openc_entry_main();\n");
            d_put(output, "    catch (OpenCCheckedFailure failure) return reportOpenCFailure(failure);\n");
            d_put(output, "    catch (OpenCTargetFault failure) return reportOpenCFailure(failure);\n");
            d_put(output, "}\n");
        }
        if !d_write_buffer(output_directory, module_name, output) {
            d_buffer_destroy(output);
            return 1;
        }
        d_buffer_destroy(output);
        module_index = module_index + 1;
    }

    base.types = types;
    if !d_emit_builtin_module(base, output_directory, "system.file") ||
        !d_emit_builtin_module(base, output_directory, "system.io") ||
        !d_emit_builtin_module(base, output_directory, "system.memory") ||
        !d_emit_builtin_module(base, output_directory, "system.path") ||
        !d_emit_builtin_module(base, output_directory, "system.process") ||
        !d_emit_builtin_module(base, output_directory, "system.text") {
        return 1;
    }
    timings.lowering_emit_ms =
        process.monotonic_milliseconds() - phase_started;
    timings.total_ms =
        process.monotonic_milliseconds() - total_started;
    return 0;
}
