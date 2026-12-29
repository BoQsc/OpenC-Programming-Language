import system.file;
import system.memory;
import system.process;
import system.text;

// Source contributions are replayed in the original two ordered passes.
// Exact source bytes and the incoming type table/symbol count bind every
// numeric ID. Changed contributions run the ordinary parser and resolver.
struct NativeFrontendState {
    bool enabled;
    bool deferred;
    bool publish_prepared;
    bool prepare_parallel;
    bool identity_started;
    bool identity_hashed;
    bool identity_parallel;
    DBuffer identity_work;
    ModuleCachePendingFile pending;
    ptr byte source_order;
    usize source_count;
    usize predecl_count;
    DBuffer saved;
    DBuffer rows;
    DBuffer projections;
    DBuffer identity;
    DBuffer compiler_hash;
    DBuffer type_identity;
    DBuffer type_scratch;
    usize hashed_types;
    usize source_bytes;
    usize source_chunks;
    text project_source;
    text project_root;
    ptr byte source_data;
}

usize native_frontend_snapshot_limit() { return 8388608; }

usize native_frontend_source_limit() {
    usize fixed = 176 + 19 * record_stride();
    return (native_frontend_snapshot_limit() - fixed) / (232 + size_of(usize));
}

bool native_frontend_source_budget(usize count, usize source_bytes) {
    return count >= 2 && count <= 4294967295 &&
        count <= native_frontend_source_limit() &&
        source_bytes <= module_cache_source_limit();
}

usize native_frontend_encoded_size(
    usize count, usize source_bytes, usize projection_bytes,
    usize type_count, usize symbol_count
) {
    usize limit = native_frontend_snapshot_limit();
    if !native_frontend_source_budget(count, source_bytes) ||
        type_count < 19 || type_count > 16384 ||
        symbol_count > module_cache_symbol_limit() ||
        projection_bytes > source_bytes + 1 { return limit + 1; }
    usize size = 176;
    if count > (limit - size) / 232 { return limit + 1; }
    size = size + count * 232;
    if type_count > (limit - size) / record_stride() { return limit + 1; }
    size = size + type_count * record_stride();
    if symbol_count > (limit - size) / (record_stride() * 2) { return limit + 1; }
    size = size + symbol_count * record_stride() * 2;
    if projection_bytes > limit - size { return limit + 1; }
    return size + projection_bytes;
}

unsafe bool native_frontend_row_valid(ref NativeFrontendState state, usize source) {
    return native_frontend_source_budget(state.source_count, state.source_bytes) &&
        source < state.source_count && state.rows.ok && state.rows.data != null &&
        state.rows.length == state.source_count * 232 &&
        state.rows.length <= state.rows.capacity;
}

NativeFrontendState native_frontend_empty() {
    DBuffer empty = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    return NativeFrontendState{enabled = false, deferred = false,
        publish_prepared = false, prepare_parallel = false,
        identity_started = false, identity_hashed = false, identity_parallel = false,
        identity_work = empty,
        pending = module_cache_pending_empty(), source_order = null, source_count = 0,
        predecl_count = 0, saved = empty, rows = empty,
        projections = empty, identity = empty, compiler_hash = empty,
        type_identity = empty, type_scratch = empty, hashed_types = 0, source_bytes = 0, source_chunks = 0,
        project_source = "", project_root = "", source_data = null};
}

unsafe void native_frontend_destroy(ref NativeFrontendState state) {
    native_frontend_finish_identity(state);
    if state.identity_work.data != null { d_buffer_destroy(state.identity_work); }
    module_cache_pending_discard(state.pending);
    memory.free(state.source_order);
    if state.saved.data != null { d_buffer_destroy(state.saved); }
    if state.rows.data != null { d_buffer_destroy(state.rows); }
    if state.projections.data != null { d_buffer_destroy(state.projections); }
    if state.identity.data != null { d_buffer_destroy(state.identity); }
    if state.compiler_hash.data != null { d_buffer_destroy(state.compiler_hash); }
    if state.type_identity.data != null { d_buffer_destroy(state.type_identity); }
    if state.type_scratch.data != null { d_buffer_destroy(state.type_scratch); }
}

// Optional compiler-private worker substrate. Older bootstrap generations
// retain the ordinary serial hashing path. The 24-byte owned work record
// contains the work handle and the already-resolved join/close callbacks.
unsafe bool native_frontend_start_identity(ptr NativeFrontendState state, ptr byte work) { return false; }
unsafe bool native_frontend_join_identity(ptr byte work) { return true; }

unsafe void native_frontend_identity_pool(
    ptr byte instance, ref NativeFrontendState state, ptr byte work
) {
    state.identity_hashed = module_cache_compiler_file_hash(
        process.executable_path(), state.compiler_hash);
}

unsafe void native_frontend_begin_identity(ref NativeFrontendState state) {
    if !state.enabled || !state.deferred || state.identity_started { return; }
    state.identity_work = d_buffer_create(24);
    if state.identity_work.data == null { return; }
    state.identity_started = native_frontend_start_identity(&state, state.identity_work.data);
    state.identity_parallel = state.identity_started;
}

unsafe void native_frontend_finish_identity(ref NativeFrontendState state) {
    if !state.identity_started { return; }
    native_frontend_join_identity(state.identity_work.data);
    state.identity_started = false;
    if !state.identity_hashed {
        state.compiler_hash.length = 0;
        state.compiler_hash.ok = true;
    }
}

// Scope arguments are captured at registration. Keep a stable owner pointer
// when callbacks will populate additional fields after that registration.
unsafe void native_frontend_destroy_owner(ptr byte owner) {
    ref NativeFrontendState state = *(reinterpret(ptr NativeFrontendState, owner));
    native_frontend_destroy(state);
}

unsafe bool native_frontend_equal(ptr byte left, ptr byte right, usize length) {
    usize index = 0;
    while index < length {
        if *(left + index) != *(right + index) { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool native_frontend_reserve_projections(
    ref NativeFrontendState state, usize required
) {
    if !native_frontend_source_budget(state.source_count, state.source_bytes) ||
        !state.projections.ok || state.projections.length > state.projections.capacity ||
        state.projections.data == null { return false; }
    usize limit = state.source_bytes + 1;
    if required > limit { return false; }
    if required <= state.projections.capacity { return state.projections.ok; }
    usize capacity = state.projections.capacity;
    if capacity == 0 { capacity = 1; }
    while capacity < required {
        if capacity > limit / 2 { capacity = limit; }
        else { capacity = capacity * 2; }
    }
    DBuffer grown = d_buffer_create(capacity);
    if grown.data == null { d_buffer_destroy(grown); return false; }
    d_put(grown, d_buffer_text(state.projections));
    d_buffer_destroy(state.projections);
    state.projections = grown;
    return grown.ok;
}

unsafe bool native_frontend_hash(ptr byte data, usize length, ptr byte destination) {
    DBuffer hash = d_buffer_create(65);
    if hash.data == null { d_buffer_destroy(hash); return false; }
    // Contribution prefixes are often small. Batch work through the same
    // optional platform SHA service, retaining the exact OpenC fallback.
    module_cache_compiler_hash(data, length, hash);
    bool ok = hash.ok && hash.length == 64;
    if ok { text.copy_utf8_unchecked(destination, d_buffer_text(hash)); }
    d_buffer_destroy(hash);
    return ok;
}

unsafe bool native_frontend_type_hash(
    ref NativeFrontendState state, ptr byte type_data,
    ref PackedBuffer types, ptr byte destination
) {
    if !state.enabled || !native_frontend_source_budget(state.source_count, state.source_bytes) ||
        types.length < 19 || types.length > 16384 || types.length > types.capacity ||
        type_data == null || destination == null || state.type_identity.data == null ||
        state.type_identity.capacity < 64 { return false; }
    // Types are append-only during both frontend passes. A cached prefix
    // digest includes named-type spelling, not only source spans: a same-
    // length type rename must invalidate later resolution contributions.
    if state.hashed_types != types.length {
        usize capacity = types.length * record_stride() + 1;
        usize limit = types.length * 48 + state.source_bytes + 1;
        usize named = 19;
        while named < types.length {
            usize flags = read_record_field(type_data, named, 4);
            if read_record_field(type_data, named, 0) == 9 && (flags / 8) % 2 == 0 {
                usize length = read_record_field(type_data, named, 3);
                if capacity > limit || limit - capacity < 8 ||
                    length > limit - capacity - 8 { return false; }
                capacity = capacity + 8 + length;
            }
            named = named + 1;
        }
        if state.type_scratch.capacity < capacity {
            if state.type_scratch.data != null { d_buffer_destroy(state.type_scratch); }
            state.type_scratch = d_buffer_create(capacity);
        }
        DBuffer identity = state.type_scratch;
        identity.length = 0;
        identity.ok = true;
        if identity.data == null { return false; }
        d_put_raw(identity, type_data, types.length * record_stride());
        usize type = 19;
        while type < types.length {
            usize flags = read_record_field(type_data, type, 4);
            if read_record_field(type_data, type, 0) == 9 && (flags / 8) % 2 == 0 {
                text source;
                status loaded = project_read_source_record(state.project_source,
                    state.project_root, state.source_data,
                    read_record_field(type_data, type, 1), out source);
                if !loaded.ok { return false; }
                usize start = read_record_field(type_data, type, 2);
                usize length = read_record_field(type_data, type, 3);
                if start > text.byte_length(source) || length > text.byte_length(source) - start {
                    return false;
                }
                pe32_put_u64(identity, cast(u64, length));
                d_put_slice(identity, source, start, length);
            }
            type = type + 1;
        }
        if !identity.ok || !native_frontend_hash(identity.data, identity.length, state.type_identity.data) {
            return false;
        }
        state.type_identity.length = 64;
        state.hashed_types = types.length;
    }
    text.copy_utf8_unchecked(destination, d_buffer_text(state.type_identity));
    return true;
}

unsafe bool native_frontend_saved_valid(
    ref NativeFrontendState state, usize module_count
) {
    DBuffer bytes = state.saved;
    usize count = state.source_count;
    if !native_frontend_source_budget(count, state.source_bytes) ||
        !bytes.ok || bytes.data == null || bytes.length > bytes.capacity ||
        bytes.length > native_frontend_snapshot_limit() ||
        state.source_order == null || state.identity.data == null ||
        state.identity.length != 64 || state.identity.capacity < 64 ||
        bytes.length < 112 + count * 232 + 64 ||
        native_read_u32(bytes, 0) != 1179534159 ||
        native_read_u32(bytes, 4) != 1 ||
        native_read_u32(bytes, 8) != count ||
        !native_frontend_equal(bytes.data + 48, state.identity.data, 64) {
        return false;
    }
    usize types = native_read_u32(bytes, 12);
    usize symbols = native_read_u32(bytes, 16);
    usize predecl = native_read_u32(bytes, 20);
    usize type_offset = native_read_u32(bytes, 24);
    usize symbol_offset = native_read_u32(bytes, 28);
    usize detail_offset = native_read_u32(bytes, 32);
    usize projection_offset = native_read_u32(bytes, 36);
    usize projection_bytes = native_read_u32(bytes, 40);
    usize encoded_size = native_frontend_encoded_size(count, state.source_bytes,
        projection_bytes, types, symbols);
    if encoded_size > native_frontend_snapshot_limit() || encoded_size != bytes.length ||
        predecl < 19 || predecl > types || native_read_u32(bytes, 44) != 0 ||
        type_offset != 112 + count * 232 ||
        symbol_offset != type_offset + types * record_stride() ||
        detail_offset != symbol_offset + symbols * record_stride() ||
        projection_offset != detail_offset + symbols * record_stride() ||
        projection_offset > bytes.length - 64 ||
        projection_bytes != bytes.length - 64 - projection_offset { return false; }
    DBuffer digest = d_buffer_create(65);
    if digest.data == null { d_buffer_destroy(digest); return false; }
    module_cache_compiler_hash(bytes.data, bytes.length - 64, digest);
    bool valid = digest.ok && digest.length == 64 &&
        native_frontend_equal(digest.data, bytes.data + bytes.length - 64, 64);
    d_buffer_destroy(digest);
    if !valid { return false; }
    usize next_pre = 19;
    usize next_type = predecl;
    usize next_symbol = 0;
    usize next_projection = 0;
    usize ordinal = 0;
    while ordinal < count {
        usize source = read_usize(state.source_order, ordinal * size_of(usize));
        if source >= count { return false; }
        usize row = 112 + source * 232;
        usize first = native_read_u32(bytes, row + 192);
        usize added = native_read_u32(bytes, row + 196);
        usize rfirst = native_read_u32(bytes, row + 200);
        usize radded = native_read_u32(bytes, row + 204);
        usize sfirst = native_read_u32(bytes, row + 208);
        usize sadded = native_read_u32(bytes, row + 212);
        usize pfirst = native_read_u32(bytes, row + 216);
        usize padded = native_read_u32(bytes, row + 220);
        usize length = native_read_u32(bytes, row + 224);
        usize syntax = native_read_u32(bytes, row + 228);
        if first != next_pre || first > predecl || added > predecl - first ||
            rfirst != next_type || rfirst > types || radded > types - rfirst ||
            sfirst != next_symbol || sfirst > symbols || sadded > symbols - sfirst ||
            pfirst != next_projection || pfirst > projection_bytes ||
            padded > projection_bytes - pfirst || length > 131072 ||
            syntax > length * 6 + 8 || sadded > syntax { return false; }
        usize symbol = sfirst;
        while symbol < sfirst + sadded {
            ptr byte data = bytes.data + symbol_offset;
            ptr byte details = bytes.data + detail_offset;
            usize kind = read_record_field(data, symbol, 0);
            usize start = read_record_field(data, symbol, 2);
            usize size = read_record_field(data, symbol, 3);
            usize span = read_record_field(details, symbol, 4);
            usize owner = read_record_field(details, symbol, 2);
            usize span_start = resolution_span_start(span);
            usize span_size = resolution_span_length(span);
            if kind < 1 || kind > 9 || read_record_field(data, symbol, 1) != source ||
                start > length || size > length - start ||
                read_record_field(data, symbol, 4) >= types ||
                read_record_field(details, symbol, 0) >= module_count ||
                read_record_field(details, symbol, 1) >= syntax ||
                owner > symbol ||
                read_record_field(details, symbol, 3) > 1 ||
                span_start > length || span_size > length - span_start { return false; }
            if owner != 0 && read_record_field(data, owner - 1, 1) != source { return false; }
            symbol = symbol + 1;
        }
        next_pre = first + added; next_type = rfirst + radded;
        next_symbol = sfirst + sadded; next_projection = pfirst + padded;
        ordinal = ordinal + 1;
    }
    if next_pre != predecl || next_type != types || next_symbol != symbols ||
        next_projection != projection_bytes { return false; }
    usize type = 0;
    while type < types {
        ptr byte data = bytes.data + type_offset;
        usize kind = read_record_field(data, type, 0);
        usize one = read_record_field(data, type, 1);
        usize two = read_record_field(data, type, 2);
        usize three = read_record_field(data, type, 3);
        usize flags = read_record_field(data, type, 4);
        if kind > 15 { return false; }
        if kind == 9 && (flags / 8) % 2 == 0 {
            if one >= count { return false; }
            usize length = native_read_u32(bytes, 112 + one * 232 + 224);
            if two > length || three > length - two { return false; }
        } else if kind >= 10 || (kind == 9 && (flags / 8) % 2 == 1) {
            if one >= type { return false; }
        }
        type = type + 1;
    }
    return bytes.ok;
}

unsafe bool native_frontend_prepare_identity(ref NativeFrontendState state) {
    native_frontend_finish_identity(state);
    if state.identity.length == 64 { return true; }
    DBuffer key = d_buffer_create(text.byte_length(state.project_source) +
        text.byte_length(state.project_root) + 256);
    ptr byte key_cleanup_owner = reinterpret(ptr byte, &key); scope d_buffer_destroy_owner(key_cleanup_owner);
    d_put(key, "openc-frontend-contributions-v3:windows-x86_64-llp64:");
    if state.compiler_hash.length != 64 &&
        !module_cache_compiler_file_hash(process.executable_path(), state.compiler_hash) {
        return false;
    }
    d_put(key, d_buffer_text(state.compiler_hash));
    d_put_usize(key, state.source_chunks); d_put(key, ":");
    d_put_usize(key, text.byte_length(state.project_root)); d_put(key, ":");
    d_put(key, state.project_root); d_put(key, state.project_source);
    module_cache_compiler_hash(key.data, key.length, state.identity);
    return key.ok && state.identity.ok && state.identity.length == 64;
}

unsafe NativeFrontendState native_frontend_open(
    text project, text root, text prefix, usize source_count,
    usize source_bytes, usize source_chunks, usize module_count,
    ptr byte source_data, ptr byte module_data,
    ref BuildTimings timings
) {
    NativeFrontendState state = native_frontend_empty();
    if text.byte_length(prefix) == 0 ||
        !native_frontend_source_budget(source_count, source_bytes) ||
        source_data == null || module_data == null || module_count == 0 { return state; }
    state.source_count = source_count;
    state.source_bytes = source_bytes;
    state.source_chunks = source_chunks;
    state.project_source = project;
    state.project_root = root;
    state.source_data = source_data;
    state.rows = d_buffer_create(source_count * 232);
    usize projection_capacity = source_bytes + 1;
    if projection_capacity > 65536 { projection_capacity = 65536; }
    state.projections = d_buffer_create(projection_capacity);
    state.identity = d_buffer_create(65);
    state.compiler_hash = d_buffer_create(65);
    state.type_identity = d_buffer_create(65);
    state.source_order = memory.alloc(source_count * size_of(usize));
    if state.rows.data == null || state.projections.data == null ||
        state.identity.data == null || state.compiler_hash.data == null ||
        state.type_identity.data == null || state.source_order == null { return state; }
    // Module sorting preserves the parser's disjoint source intervals.
    // Contributions are collected in that module order, while rows and
    // native source groups remain indexed by the original source record.
    usize ordinal = 0;
    usize module = 0;
    while module < module_count {
        usize first = read_record_field(module_data, module, 2);
        usize count = read_record_field(module_data, module, 3);
        if first > source_count || count > source_count - first ||
            count > source_count - ordinal { return state; }
        usize index = 0;
        while index < count {
            write_usize(state.source_order, ordinal * size_of(usize), first + index);
            ordinal = ordinal + 1; index = index + 1;
        }
        module = module + 1;
    }
    if ordinal != source_count { return state; }
    state.rows.length = source_count * 232;
    state.enabled = true;
    timings.frontend_cache_enabled = true;
    DBuffer path = d_buffer_create(text.byte_length(prefix) + 16);
    d_put(path, prefix); d_put(path, ".frontend");
    ptr byte data;
    usize length;
    status loaded = cli_coff_read_bounded_object(d_buffer_text(path), native_frontend_snapshot_limit(),
        out data, out length);
    d_buffer_destroy(path);
    if !loaded.ok {
        // A missing/rejected frontend must preserve the independent native
        // bundle's reuse contract. Only a genuinely absent native snapshot
        // can defer all key preparation and commit to compiling every group.
        DBuffer bundle = d_buffer_create(text.byte_length(prefix) + 16);
        d_put(bundle, prefix); d_put(bundle, ".bundle");
        ptr byte existing;
        usize existing_length;
        status found = cli_coff_read_bounded_object(d_buffer_text(bundle),
            coff_link_bundle_limit(), out existing, out existing_length);
        d_buffer_destroy(bundle);
        if found.ok {
            memory.free(existing);
            if !native_frontend_prepare_identity(state) { state.enabled = false; }
        } else { state.deferred = true; }
        return state;
    }
    state.saved = DBuffer{data = data, length = length, capacity = length, ok = true};
    if !native_frontend_prepare_identity(state) || !native_frontend_saved_valid(state, module_count) {
        d_buffer_destroy(state.saved);
        state.saved = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    }
    return state;
}

unsafe bool native_frontend_predeclare_hit(
    ref NativeFrontendState state, usize source_record, text source,
    ptr byte type_data, ref PackedBuffer types, ref BuildTimings timings
) {
    if !state.enabled { return false; }
    if !native_frontend_row_valid(state, source_record) ||
        text.byte_length(source) > 131072 || types.length < 19 ||
        types.length > 16384 || types.length > types.capacity {
        state.enabled = false; return false;
    }
    usize row = source_record * 232;
    pe32_patch_u32(state.rows, row + 192, types.length);
    pe32_patch_u32(state.rows, row + 224, text.byte_length(source));
    if state.deferred { return false; }
    ptr byte source_representation = reinterpret(ptr byte, &source);
    ptr byte source_bytes = resolution_pointer_decode(read_usize(source_representation, 0));
    state.enabled = native_frontend_hash(
        source_bytes, text.byte_length(source), state.rows.data + row) &&
        native_frontend_type_hash(state, type_data, types, state.rows.data + row + 64);
    if !state.enabled { return false; }
    usize old = 112 + row;
    if state.saved.length == 0 || !native_frontend_equal(state.rows.data + row,
            state.saved.data + old, 128) ||
        native_read_u32(state.saved, old + 192) != types.length { return false; }
    usize count = native_read_u32(state.saved, old + 196);
    if count > types.capacity - types.length { state.enabled = false; return false; }
    usize offset = native_read_u32(state.saved, 24) + types.length * record_stride();
    resolution_copy_records(type_data + types.length * record_stride(), state.saved.data + offset, count);
    types.length = types.length + count;
    pe32_patch_u32(state.rows, row + 196, count);
    pe32_patch_u32(state.rows, row + 228, native_read_u32(state.saved, old + 228));
    usize start = native_read_u32(state.saved, old + 216);
    usize length = native_read_u32(state.saved, old + 220);
    if !native_frontend_reserve_projections(state, state.projections.length + length) {
        state.enabled = false; return false;
    }
    pe32_patch_u32(state.rows, row + 216, state.projections.length);
    pe32_patch_u32(state.rows, row + 220, length);
    native_copy_range(state.projections, state.saved,
        native_read_u32(state.saved, 36) + start, length);
    state.enabled = state.projections.ok && state.rows.ok;
    timings.frontend_predeclare_hits = timings.frontend_predeclare_hits + 1;
    return state.enabled;
}

unsafe void native_frontend_finish_predeclare(
    ref NativeFrontendState state, usize source_record, text source,
    ref PackedBuffer types, ref ResolutionParsedSource parsed
) {
    if !state.enabled { return; }
    if !native_frontend_row_valid(state, source_record) ||
        types.length < 19 || types.length > 16384 || types.length > types.capacity ||
        parsed.syntax.length > text.byte_length(source) * 6 + 8 {
        state.enabled = false; return;
    }
    usize row = source_record * 232;
    usize first = native_read_u32(state.rows, row + 192);
    if first > types.length { state.enabled = false; return; }
    pe32_patch_u32(state.rows, row + 196, types.length - first);
    pe32_patch_u32(state.rows, row + 228, parsed.syntax.length);
    usize start = state.projections.length;
    pe32_patch_u32(state.rows, row + 216, start);
    state.enabled = parsed.reusable && native_frontend_reserve_projections(state,
        start + text.byte_length(source) + 1) &&
        module_cache_source_projection(source, parsed, state.projections);
    pe32_patch_u32(state.rows, row + 220, state.projections.length - start);
    state.enabled = state.enabled && state.rows.ok && state.projections.ok;
}

unsafe bool native_frontend_resolution_hit(
    ref NativeFrontendState state, usize source_record,
    ptr byte type_data, ref PackedBuffer types, ptr byte symbol_data,
    ptr byte detail_data, ref PackedBuffer symbols, ref BuildTimings timings
) {
    if !state.enabled { return false; }
    if !native_frontend_row_valid(state, source_record) ||
        types.length < 19 || types.length > 16384 || types.length > types.capacity ||
        symbols.length > symbols.capacity || symbols.length > module_cache_symbol_limit() {
        state.enabled = false; return false;
    }
    usize row = source_record * 232;
    pe32_patch_u32(state.rows, row + 200, types.length);
    pe32_patch_u32(state.rows, row + 208, symbols.length);
    if state.deferred { return false; }
    state.enabled = native_frontend_type_hash(state, type_data, types, state.rows.data + row + 128);
    if !state.enabled { return false; }
    usize old = 112 + row;
    if state.saved.length == 0 ||
        !native_frontend_equal(state.rows.data + row, state.saved.data + old, 64) ||
        !native_frontend_equal(state.rows.data + row + 128, state.saved.data + old + 128, 64) ||
        native_read_u32(state.saved, old + 200) != types.length ||
        native_read_u32(state.saved, old + 208) != symbols.length { return false; }
    usize type_count = native_read_u32(state.saved, old + 204);
    usize symbol_count = native_read_u32(state.saved, old + 212);
    if type_count > types.capacity - types.length || symbol_count > symbols.capacity - symbols.length {
        state.enabled = false; return false;
    }
    resolution_copy_records(type_data + types.length * record_stride(), state.saved.data +
        native_read_u32(state.saved, 24) + types.length * record_stride(), type_count);
    resolution_copy_records(symbol_data + symbols.length * record_stride(), state.saved.data +
        native_read_u32(state.saved, 28) + symbols.length * record_stride(), symbol_count);
    resolution_copy_records(detail_data + symbols.length * record_stride(), state.saved.data +
        native_read_u32(state.saved, 32) + symbols.length * record_stride(), symbol_count);
    types.length = types.length + type_count; symbols.length = symbols.length + symbol_count;
    pe32_patch_u32(state.rows, row + 204, type_count);
    pe32_patch_u32(state.rows, row + 212, symbol_count);
    timings.frontend_resolution_hits = timings.frontend_resolution_hits + 1;
    return state.rows.ok;
}

unsafe void native_frontend_finish_resolution(
    ref NativeFrontendState state, usize source_record,
    ref PackedBuffer types, ref PackedBuffer symbols
) {
    if !state.enabled { return; }
    if !native_frontend_row_valid(state, source_record) ||
        types.length < 19 || types.length > 16384 || types.length > types.capacity ||
        symbols.length > symbols.capacity || symbols.length > module_cache_symbol_limit() {
        state.enabled = false; return;
    }
    usize row = source_record * 232;
    usize first_type = native_read_u32(state.rows, row + 200);
    usize first_symbol = native_read_u32(state.rows, row + 208);
    if first_type > types.length || first_symbol > symbols.length {
        state.enabled = false; return;
    }
    pe32_patch_u32(state.rows, row + 204, types.length - first_type);
    pe32_patch_u32(state.rows, row + 212, symbols.length - first_symbol);
    if state.enabled && source_record == read_usize(state.source_order,
            (state.source_count - 1) * size_of(usize)) &&
        state.projections.capacity > state.projections.length + 65536 {
        // Heap allocations are zeroed. The collection bound reserves every
        // source byte, but bodies are absent from this completed projection.
        // Release those unused pages before four native workers create scratch.
        DBuffer compact = d_buffer_create(state.projections.length + 1);
        if compact.data == null { d_buffer_destroy(compact); state.enabled = false; return; }
        d_put(compact, d_buffer_text(state.projections));
        d_buffer_destroy(state.projections);
        state.projections = compact;
        state.enabled = compact.ok;
    }
}

// Cold collection records only append-only contribution boundaries. After
// the tables freeze, reconstruct their exact incoming prefix digests and
// source/type digests in the cache task. Declaration projections are copied
// before launch: native workers consume and release their retained ASTs.
unsafe bool native_frontend_materialize(
    ref NativeFrontendState state, ptr byte type_data
) {
    if !state.enabled { return false; }
    if !state.deferred { return true; }
    usize ordinal = 0;
    PackedBuffer prefix = PackedBuffer{length = 19, capacity = 16384};
    while ordinal < state.source_count {
        usize source_record = read_usize(state.source_order, ordinal * size_of(usize));
        usize row = source_record * 232;
        text source;
        status loaded = project_read_source_record(state.project_source,
            state.project_root, state.source_data, source_record, out source);
        if !loaded.ok { state.enabled = false; return false; }
        ptr byte representation = reinterpret(ptr byte, &source);
        ptr byte bytes = resolution_pointer_decode(read_usize(representation, 0));
        prefix.length = native_read_u32(state.rows, row + 192);
        if prefix.length < 19 || prefix.length > 16384 { state.enabled = false; return false; }
        state.enabled = native_frontend_hash(bytes, text.byte_length(source), state.rows.data + row) &&
            native_frontend_type_hash(state, type_data, prefix, state.rows.data + row + 64);
        if !state.enabled { return false; }
        ordinal = ordinal + 1;
    }
    ordinal = 0;
    while ordinal < state.source_count {
        usize source_record = read_usize(state.source_order, ordinal * size_of(usize));
        usize row = source_record * 232;
        prefix.length = native_read_u32(state.rows, row + 200);
        if prefix.length < 19 || prefix.length > 16384 ||
            !native_frontend_type_hash(state, type_data, prefix, state.rows.data + row + 128) {
            state.enabled = false; return false;
        }
        ordinal = ordinal + 1;
    }
    state.deferred = false;
    state.enabled = state.rows.ok && state.projections.ok;
    return state.enabled;
}

unsafe usize native_frontend_publication_size(
    ref NativeFrontendState state, usize type_count, usize symbol_count
) {
    if !native_frontend_row_valid(state, 0) || !state.projections.ok ||
        state.projections.length > state.projections.capacity ||
        (state.projections.length != 0 && state.projections.data == null) ||
        state.predecl_count < 19 || state.predecl_count > type_count {
        return native_frontend_snapshot_limit() + 1;
    }
    return native_frontend_encoded_size(state.source_count, state.source_bytes,
        state.projections.length, type_count, symbol_count);
}

unsafe bool native_frontend_prepare_publish(
    ref NativeFrontendState state, text prefix,
    ptr byte type_data, ref PackedBuffer types, ptr byte symbol_data,
    ptr byte detail_data, ref PackedBuffer symbols
) {
    if !state.enabled { return true; }
    if state.publish_prepared { return state.pending.claimed; }
    state.publish_prepared = true;
    usize size = native_frontend_publication_size(state, types.length, symbols.length);
    if size > native_frontend_snapshot_limit() || types.length > types.capacity ||
        symbols.length > symbols.capacity || type_data == null ||
        (symbols.length != 0 && (symbol_data == null || detail_data == null)) {
        return false;
    }
    if !native_frontend_prepare_identity(state) { return false; }
    usize type_offset = 112 + state.rows.length;
    usize symbol_offset = type_offset + types.length * record_stride();
    usize detail_offset = symbol_offset + symbols.length * record_stride();
    usize projection_offset = detail_offset + symbols.length * record_stride();
    DBuffer output = d_buffer_create(size);
    ptr byte output_cleanup_owner = reinterpret(ptr byte, &output); scope d_buffer_destroy_owner(output_cleanup_owner);
    if output.data == null { return false; }
    pe32_put_u32(output, 1179534159); pe32_put_u32(output, 1);
    pe32_put_u32(output, state.source_count); pe32_put_u32(output, types.length);
    pe32_put_u32(output, symbols.length); pe32_put_u32(output, state.predecl_count);
    pe32_put_u32(output, type_offset); pe32_put_u32(output, symbol_offset);
    pe32_put_u32(output, detail_offset); pe32_put_u32(output, projection_offset);
    pe32_put_u32(output, state.projections.length); pe32_put_u32(output, 0);
    d_put(output, d_buffer_text(state.identity));
    d_put(output, d_buffer_text(state.rows));
    d_put_raw(output, type_data, types.length * record_stride());
    d_put_raw(output, symbol_data, symbols.length * record_stride());
    d_put_raw(output, detail_data, symbols.length * record_stride());
    d_put(output, d_buffer_text(state.projections));
    // Key preparation has consumed the borrowed rows/projections. Cold native
    // chunks read only frozen semantic tables and may still be running here.
    // The serialized snapshot now owns these bytes; all workers join before
    // linking, and the coordinating caller commits only after PE success.
    if state.rows.data != null { d_buffer_destroy(state.rows); }
    if state.projections.data != null { d_buffer_destroy(state.projections); }
    if state.type_scratch.data != null { d_buffer_destroy(state.type_scratch); }
    state.rows = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    state.projections = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    state.type_scratch = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    DBuffer digest = d_buffer_create(65);
    ptr byte digest_cleanup_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_cleanup_owner);
    if digest.data == null { return false; }
    module_cache_compiler_hash(output.data, output.length, digest);
    d_put(output, d_buffer_text(digest));
    DBuffer path = d_buffer_create(text.byte_length(prefix) + 16);
    ptr byte path_cleanup_owner = reinterpret(ptr byte, &path); scope d_buffer_destroy_owner(path_cleanup_owner);
    d_put(path, prefix); d_put(path, ".frontend");
    if output.ok && output.length == size && digest.ok && digest.length == 64 && path.ok {
        state.pending = module_cache_prepare_file(d_buffer_text(path), output.data, output.length);
    }
    return state.pending.claimed;
}

unsafe bool native_frontend_publish(
    ref NativeFrontendState state, text prefix,
    ptr byte type_data, ref PackedBuffer types, ptr byte symbol_data,
    ptr byte detail_data, ref PackedBuffer symbols
) {
    if !state.enabled { return true; }
    if !native_frontend_prepare_publish(state, prefix,
            type_data, types, symbol_data, detail_data, symbols) { return false; }
    DBuffer path = d_buffer_create(text.byte_length(prefix) + 16);
    ptr byte path_cleanup_owner = reinterpret(ptr byte, &path); scope d_buffer_destroy_owner(path_cleanup_owner);
    d_put(path, prefix); d_put(path, ".frontend");
    return path.ok && module_cache_commit_file(state.pending, d_buffer_text(path));
}
