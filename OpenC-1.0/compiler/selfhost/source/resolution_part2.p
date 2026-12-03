import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe usize resolution_pointer_encode(ptr byte value) {
    ptr byte representation = reinterpret(ptr byte, &value);
    return read_usize(representation, 0);
}

unsafe ptr byte resolution_pointer_decode(usize value) {
    ptr byte result = null;
    ptr byte representation = reinterpret(ptr byte, &result);
    write_usize(representation, 0, value);
    return result;
}

unsafe void resolution_copy_records(
    ptr byte destination,
    ptr byte source,
    usize count
) {
    if count == 0 { return; }
    usize length = count * record_stride();
    text.copy_utf8_unchecked(
        destination, text.from_utf8(source, length)
    );
}

unsafe ResolutionParsedSource resolution_parse_source_retained_profiled(
    text project_source,
    text project_root,
    ptr byte source_data,
    usize source_record,
    ref ResolutionParseProfile profile
) {
    text source;
    usize part_started = 0;
    if profile.enabled { part_started = process.monotonic_milliseconds(); }
    status source_status = project_read_source_record(
        project_source, project_root, source_data, source_record, out source
    );
    if profile.enabled {
        profile.read_ms = profile.read_ms +
            process.monotonic_milliseconds() - part_started;
    }
    if !source_status.ok {
        return ResolutionParsedSource{
            reusable = false,
            token_data = null,
            tokens = PackedBuffer{ length = 0, capacity = 0 },
            syntax_data = null,
            syntax = PackedBuffer{ length = 0, capacity = 0 }
        };
    }
    usize source_length = text.byte_length(source);
    if profile.enabled { part_started = process.monotonic_milliseconds(); }
    PackedBuffer tokens = PackedBuffer{
        length = 0, capacity = source_length + 2
    };
    PackedBuffer diagnostics = PackedBuffer{
        length = 0, capacity = source_length * 4 + 8
    };
    ptr byte token_data = memory.alloc(tokens.capacity * record_stride());
    ptr byte diagnostic_data = memory.alloc(
        diagnostics.capacity * record_stride()
    );
    lex_source(source, token_data, tokens, diagnostic_data, diagnostics);
    if profile.enabled {
        profile.lex_ms = profile.lex_ms +
            process.monotonic_milliseconds() - part_started;
        part_started = process.monotonic_milliseconds();
    }
    PackedBuffer syntax = PackedBuffer{
        length = 0, capacity = tokens.length * 6 + 8
    };
    ptr byte syntax_data = memory.alloc(syntax.capacity * record_stride());
    parse_source_syntax(
        source, token_data, tokens, syntax_data, syntax,
        diagnostic_data, diagnostics
    );
    if profile.enabled {
        profile.parse_ms = profile.parse_ms +
            process.monotonic_milliseconds() - part_started;
        part_started = process.monotonic_milliseconds();
    }
    ResolutionParsedSource retained = ResolutionParsedSource{
        reusable = false,
        token_data = null,
        tokens = PackedBuffer{ length = 0, capacity = 0 },
        syntax_data = null,
        syntax = PackedBuffer{ length = 0, capacity = 0 }
    };
    retained.reusable = diagnostics.length == 0;
    retained.token_data = memory.alloc(
        tokens.length * record_stride()
    );
    retained.syntax_data = memory.alloc(
        syntax.length * record_stride()
    );
    retained.tokens = PackedBuffer{
        length = tokens.length, capacity = tokens.length
    };
    retained.syntax = PackedBuffer{
        length = syntax.length, capacity = syntax.length
    };
    resolution_copy_records(
        retained.token_data, token_data, tokens.length
    );
    resolution_copy_records(
        retained.syntax_data, syntax_data, syntax.length
    );
    memory.free(syntax_data);
    memory.free(token_data);
    memory.free(diagnostic_data);
    if profile.enabled {
        profile.compact_ms = profile.compact_ms +
            process.monotonic_milliseconds() - part_started;
    }
    return retained;
}

unsafe ResolutionParsedSource resolution_parse_source_retained(
    text project_source,
    text project_root,
    ptr byte source_data,
    usize source_record
) {
    ResolutionParseProfile profile = resolution_parse_profile_empty();
    return resolution_parse_source_retained_profiled(
        project_source, project_root, source_data, source_record, profile
    );
}

unsafe ResolutionParsedSource resolution_collect_source_symbols_retained(
    text project_source,
    text project_root,
    ptr byte module_data,
    ref PackedBuffer modules,
    ptr byte source_data,
    usize module_index,
    usize source_record,
    ptr byte type_data,
    ref PackedBuffer types,
    ptr byte symbol_data,
    ptr byte detail_data,
    ref PackedBuffer symbols
) {
    ResolutionParsedSource parsed = resolution_parse_source_retained(
        project_source, project_root, source_data, source_record
    );
    if parsed.token_data != null {
        text source;
        status source_status = project_read_source_record(
            project_source, project_root, source_data,
            source_record, out source
        );
        if source_status.ok {
            resolution_collect_parsed_source_symbols(
                project_source, project_root, module_data, modules,
                source_data, module_index, source_record, type_data, types,
                symbol_data, detail_data, symbols,
                source, parsed.token_data, parsed.tokens,
                parsed.syntax_data, parsed.syntax
            );
        }
    }
    return parsed;
}

unsafe void resolution_release_parsed_source(
    ref ResolutionParsedSource parsed
) {
    if parsed.token_data != null { memory.free(parsed.token_data); }
    if parsed.syntax_data != null { memory.free(parsed.syntax_data); }
    parsed.reusable = false;
    parsed.token_data = null;
    parsed.syntax_data = null;
}

unsafe void resolution_cache_parsed_source(
    ptr byte cache_data,
    usize source_record,
    ref ResolutionParsedSource parsed
) {
    if cache_data == null || !parsed.reusable { return; }
    write_record_field(
        cache_data, source_record, 0,
        resolution_pointer_encode(parsed.token_data)
    );
    write_record_field(
        cache_data, source_record, 1, parsed.tokens.length
    );
    write_record_field(
        cache_data, source_record, 2,
        resolution_pointer_encode(parsed.syntax_data)
    );
    write_record_field(
        cache_data, source_record, 3, parsed.syntax.length
    );
    write_record_field(cache_data, source_record, 4, 1);
}

unsafe ResolutionParsedSource resolution_cached_parsed_source(
    ptr byte cache_data,
    usize source_record
) {
    if cache_data == null || read_record_field(
        cache_data, source_record, 4
    ) == 0 {
        return ResolutionParsedSource{
            reusable = false,
            token_data = null,
            tokens = PackedBuffer{ length = 0, capacity = 0 },
            syntax_data = null,
            syntax = PackedBuffer{ length = 0, capacity = 0 }
        };
    }
    usize token_length = read_record_field(cache_data, source_record, 1);
    usize syntax_length = read_record_field(cache_data, source_record, 3);
    return ResolutionParsedSource{
        reusable = true,
        token_data = resolution_pointer_decode(
            read_record_field(cache_data, source_record, 0)
        ),
        tokens = PackedBuffer{
            length = token_length, capacity = token_length
        },
        syntax_data = resolution_pointer_decode(
            read_record_field(cache_data, source_record, 2)
        ),
        syntax = PackedBuffer{
            length = syntax_length, capacity = syntax_length
        }
    };
}

// Native emission consumes each retained source exactly once on the success
// path. Release its parse records as soon as lowering is done rather than
// keeping the entire project's token and syntax stores live until build exit.
// A diagnostic replay can reparse an entry whose reusable flag was cleared.
unsafe void resolution_release_cached_parsed_source(
    ptr byte cache_data,
    usize source_record
) {
    if cache_data == null || read_record_field(
        cache_data, source_record, 4
    ) == 0 { return; }
    ResolutionParsedSource parsed = resolution_cached_parsed_source(
        cache_data, source_record
    );
    resolution_release_parsed_source(parsed);
    write_record_field(cache_data, source_record, 0, 0);
    write_record_field(cache_data, source_record, 2, 0);
    write_record_field(cache_data, source_record, 4, 0);
}

unsafe void resolution_release_parse_cache(
    ptr byte cache_data,
    usize source_count
) {
    if cache_data == null { return; }
    usize source_record = 0;
    while source_record < source_count {
        resolution_release_cached_parsed_source(cache_data, source_record);
        source_record = source_record + 1;
    }
    memory.free(cache_data);
}

unsafe void resolution_collect_source_symbols(
    text project_source,
    text project_root,
    ptr byte module_data,
    ref PackedBuffer modules,
    ptr byte source_data,
    usize module_index,
    usize source_record,
    ptr byte type_data,
    ref PackedBuffer types,
    ptr byte symbol_data,
    ptr byte detail_data,
    ref PackedBuffer symbols
) {
    ResolutionParsedSource parsed =
        resolution_collect_source_symbols_retained(
            project_source, project_root, module_data, modules,
            source_data, module_index, source_record,
            type_data, types, symbol_data, detail_data, symbols
        );
    resolution_release_parsed_source(parsed);
}

unsafe bool resolution_symbol_name_equals(
    text project_source,
    text project_root,
    ptr byte source_data,
    ptr byte symbol_data,
    usize symbol,
    text source,
    usize start,
    usize length
) {
    text symbol_source;
    status loaded = project_read_source_record(
        project_source, project_root, source_data,
        read_record_field(symbol_data, symbol, 1), out symbol_source
    );
    if !loaded.ok { return false; }
    return semantic_spans_equal(
        source, start, length,
        symbol_source,
        read_record_field(symbol_data, symbol, 2),
        read_record_field(symbol_data, symbol, 3)
    );
}

unsafe bool resolution_module_name_equals(
    text project_source,
    ptr byte module_data,
    usize module_index,
    text source,
    usize start,
    usize length
) {
    return semantic_spans_equal(
        source, start, length,
        project_source,
        read_record_field(module_data, module_index, 0),
        read_record_field(module_data, module_index, 1)
    );
}

// Parsing is source-local. The following workers fill disjoint entries of
// the retained parse cache; type predeclaration and symbol insertion stay in
// deterministic source order in backend_emit.
struct ResolutionParseChunk {
    usize first;
    usize end;
    ResolutionParseProfile profile;
    i32 result;
}

struct ResolutionParseState {
    ResolutionParseChunk one;
    ResolutionParseChunk two;
    ResolutionParseChunk three;
    ResolutionParseChunk four;
    text project_source;
    text project_root;
    ptr byte source_data;
    ptr byte parsed_source_cache;
}

unsafe i32 resolution_parse_chunk_run(
    ref ResolutionParseChunk chunk,
    ref ResolutionParseState state
) {
    usize source_record = chunk.first;
    while source_record < chunk.end {
        ResolutionParsedSource parsed =
            resolution_parse_source_retained_profiled(
                state.project_source, state.project_root,
                state.source_data, source_record, chunk.profile
            );
        resolution_cache_parsed_source(
            state.parsed_source_cache, source_record, parsed
        );
        if !parsed.reusable { resolution_release_parsed_source(parsed); }
        source_record = source_record + 1;
    }
    chunk.result = 0;
    return 0;
}

unsafe u32 resolution_parse_thread_entry_one(ref ResolutionParseState state) {
    return cast(u32, resolution_parse_chunk_run(state.one, state));
}
unsafe u32 resolution_parse_thread_entry_two(ref ResolutionParseState state) {
    return cast(u32, resolution_parse_chunk_run(state.two, state));
}
unsafe u32 resolution_parse_thread_entry_three(ref ResolutionParseState state) {
    return cast(u32, resolution_parse_chunk_run(state.three, state));
}
unsafe u32 resolution_parse_thread_entry_four(ref ResolutionParseState state) {
    return cast(u32, resolution_parse_chunk_run(state.four, state));
}

unsafe void resolution_parse_pool_one(ptr byte instance, ref ResolutionParseState state, ptr byte work) {
    resolution_parse_thread_entry_one(state);
}
unsafe void resolution_parse_pool_two(ptr byte instance, ref ResolutionParseState state, ptr byte work) {
    resolution_parse_thread_entry_two(state);
}
unsafe void resolution_parse_pool_three(ptr byte instance, ref ResolutionParseState state, ptr byte work) {
    resolution_parse_thread_entry_three(state);
}

// The native backend replaces this with bounded Windows threadpool work,
// sharing the native-source/flow setup-and-join contract. Older bootstrap seeds
// return 3 and use the deterministic serial fallback below.
unsafe i32 resolution_parse_parallel_jobs(ptr ResolutionParseState state) {
    return 3;
}

unsafe bool resolution_parse_sources_parallel(
    text project_source,
    text project_root,
    ptr byte source_data,
    usize source_count,
    ptr byte parsed_source_cache,
    bool profile_enabled,
    ref ResolutionParseProfile aggregate
) {
    if parsed_source_cache == null || source_count < 4 { return false; }
    usize cut_one = source_count / 4;
    usize cut_two = source_count * 2 / 4;
    usize cut_three = source_count * 3 / 4;
    ResolutionParseProfile initial = resolution_parse_profile_empty();
    initial.enabled = profile_enabled;
    ResolutionParseState state = ResolutionParseState{
        one = ResolutionParseChunk{
            first = 0, end = cut_one, profile = initial, result = -1
        },
        two = ResolutionParseChunk{
            first = cut_one, end = cut_two, profile = initial, result = -1
        },
        three = ResolutionParseChunk{
            first = cut_two, end = cut_three,
            profile = initial, result = -1
        },
        four = ResolutionParseChunk{
            first = cut_three, end = source_count,
            profile = initial, result = -1
        },
        project_source = project_source,
        project_root = project_root,
        source_data = ir_pointer_alias(source_data),
        parsed_source_cache = ir_pointer_alias(parsed_source_cache)
    };
    i32 launch = resolution_parse_parallel_jobs(&state);
    if state.one.result == -1 { resolution_parse_chunk_run(state.one, state); }
    if state.two.result == -1 { resolution_parse_chunk_run(state.two, state); }
    if state.three.result == -1 { resolution_parse_chunk_run(state.three, state); }
    if state.four.result == -1 { resolution_parse_chunk_run(state.four, state); }
    bool passed = (launch == 0 || launch == 3) &&
        state.one.result == 0 && state.two.result == 0 &&
        state.three.result == 0 && state.four.result == 0;
    if profile_enabled {
        aggregate.read_ms = aggregate.read_ms + state.one.profile.read_ms +
            state.two.profile.read_ms + state.three.profile.read_ms +
            state.four.profile.read_ms;
        aggregate.lex_ms = aggregate.lex_ms + state.one.profile.lex_ms +
            state.two.profile.lex_ms + state.three.profile.lex_ms +
            state.four.profile.lex_ms;
        aggregate.parse_ms = aggregate.parse_ms + state.one.profile.parse_ms +
            state.two.profile.parse_ms + state.three.profile.parse_ms +
            state.four.profile.parse_ms;
        aggregate.compact_ms = aggregate.compact_ms +
            state.one.profile.compact_ms + state.two.profile.compact_ms +
            state.three.profile.compact_ms + state.four.profile.compact_ms;
    }
    return passed;
}

unsafe usize resolution_function_for_node(
    ptr byte syntax_data,
    ref PackedBuffer syntax,
    usize node,
    ptr byte symbol_data,
    ptr byte detail_data,
    ref PackedBuffer symbols,
    usize source_record
) {
    usize function = resolution_smallest_parent(
        syntax_data, syntax, node, 2, 999, 998
    );
    return resolution_find_owner_symbol(
        symbol_data, detail_data, symbols,
        source_record, function,
        resolution_symbol_function(), 0
    );
}
