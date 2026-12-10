import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;

// Opt-in cache for the restricted native module-COFF boundary. Per-module
// records are storage hints. An exact, checksum-verified whole-project
// snapshot can skip all semantic work on a byte-identical build. The newer
// source-partition path authenticates each saved object and selectively skips
// validation only for unchanged source groups with a matching project
// declaration projection and global flow flags.
// Match the supported self-host declaration scale without reserving storage
// for the maximum. Cache buffers still allocate only the actual record count;
// serialized frontend/object size limits remain independent bounds.
usize module_cache_symbol_limit() { return 65536; }
usize module_cache_source_limit() { return 8388608; }

struct ModuleCacheState {
    bool enabled;
    bool native_objects;
    DBuffer keys;
    DBuffer hashes;
    DBuffer saved;
    DBuffer entry;
    ptr byte offsets;
    DBuffer stable_hashes;
    ptr byte stable_offsets;
    bool stable_ready;
}

unsafe status cli_cache_write_exclusive(text path, ptr byte data, usize length) {
    return status{ code = 1 };
}
unsafe status cli_cache_atomic_replace(text temporary, text destination) {
    return status{ code = 1 };
}
unsafe status cli_cache_discard_temporary(text temporary) {
    return status{ code = 1 };
}
unsafe bool cli_cache_sha256_runtime(ptr byte data, usize length, ptr byte digest) {
    return false;
}
unsafe bool cli_cache_file_sha256_runtime(text path, usize limit, ptr byte digest) {
    return false;
}

// The platform acceleration is optional. The exact OpenC implementation is
// the fallback and remains the oracle for all source and object digests.
unsafe void module_cache_compiler_hash(ptr byte data, usize length, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if cli_cache_sha256_runtime(data, length, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else { winmd_sha256_hex(data, length, output); }
}

unsafe void module_cache_digest(ptr byte data, usize length, ref DBuffer output) {
    if length >= 4096 { module_cache_compiler_hash(data, length, output); }
    else { winmd_sha256_hex(data, length, output); }
}

unsafe bool module_cache_compiler_file_hash(text path, ref DBuffer output) {
    ptr byte digest = memory.alloc(32);
    scope memory.free(digest);
    if digest == null { return false; }
    if cli_cache_file_sha256_runtime(path, 33554432, digest) {
        usize index = 0;
        while index < 32 {
            u8 value = cast(u8, *(digest + index));
            d_put(output, project_hex_digit(value / 16));
            d_put(output, project_hex_digit(value % 16));
            index = index + 1;
        }
    } else {
        ptr byte data;
        usize length;
        status loaded = cli_coff_read_bounded_object(path, 33554432, out data, out length);
        if !loaded.ok { return false; }
        module_cache_compiler_hash(data, length, output);
        memory.free(data);
    }
    return output.ok && output.length == 64;
}

ModuleCacheState module_cache_empty() {
    DBuffer empty = DBuffer{ data = null, length = 0, capacity = 0, ok = true };
    return ModuleCacheState{
        enabled = false, native_objects = false, keys = empty, hashes = empty, saved = empty, entry = empty,
        offsets = null, stable_hashes = empty, stable_offsets = null,
        stable_ready = false
    };
}
unsafe void module_cache_destroy(ref ModuleCacheState cache) {
    if cache.keys.data != null { d_buffer_destroy(cache.keys); }
    if cache.hashes.data != null { d_buffer_destroy(cache.hashes); }
    if cache.saved.data != null { d_buffer_destroy(cache.saved); }
    if cache.entry.data != null { d_buffer_destroy(cache.entry); }
    if cache.stable_hashes.data != null { d_buffer_destroy(cache.stable_hashes); }
    memory.free(cache.offsets);
    memory.free(cache.stable_offsets);
}

unsafe void module_cache_destroy_owner(ptr byte owner) {
    ref ModuleCacheState cache = *(reinterpret(ptr ModuleCacheState, owner));
    module_cache_destroy(cache);
}

unsafe void module_cache_path(
    ref DBuffer output, text prefix, text category,
    ref DBuffer hashes, usize index, text suffix
) {
    d_put(output, prefix); d_put(output, category);
    d_put_raw(output, hashes.data + index * 64, 64);
    d_put(output, suffix);
}

struct ModuleCachePendingFile {
    DBuffer temporary;
    bool claimed;
}

ModuleCachePendingFile module_cache_pending_empty() {
    return ModuleCachePendingFile{temporary = DBuffer{
        data = null, length = 0, capacity = 0, ok = true}, claimed = false};
}

// A pending owner may discard only its successfully claimed exclusive name.
// Preparation can overlap linking; publication still waits for its caller.
unsafe void module_cache_pending_discard(ref ModuleCachePendingFile pending) {
    if pending.claimed {
        cli_cache_discard_temporary(d_buffer_text(pending.temporary));
    }
    if pending.temporary.data != null { d_buffer_destroy(pending.temporary); }
    pending = module_cache_pending_empty();
}

unsafe ModuleCachePendingFile module_cache_prepare_file(
    text destination, ptr byte data, usize length
) {
    usize attempt = 0;
    while attempt < 8 {
        DBuffer temporary = d_buffer_create(text.byte_length(destination) + 80);
        d_put(temporary, destination); d_put(temporary, ".tmp.");
        d_put_usize(temporary, process.monotonic_milliseconds());
        d_put(temporary, "."); d_put_usize(temporary, attempt);
        status claimed = status{ code = 1 };
        if temporary.ok {
            claimed = cli_cache_write_exclusive(d_buffer_text(temporary), data, length);
        }
        if claimed.ok {
            return ModuleCachePendingFile{temporary = temporary, claimed = true};
        }
        d_buffer_destroy(temporary);
        attempt = attempt + 1;
    }
    return module_cache_pending_empty();
}

unsafe bool module_cache_commit_file(ref ModuleCachePendingFile pending, text destination) {
    if !pending.claimed { return false; }
    status published = cli_cache_atomic_replace(
        d_buffer_text(pending.temporary), destination);
    if published.ok { pending.claimed = false; }
    module_cache_pending_discard(pending);
    return published.ok;
}

unsafe bool module_cache_publish(text destination, ptr byte data, usize length) {
    ModuleCachePendingFile pending = module_cache_prepare_file(destination, data, length);
    return module_cache_commit_file(pending, destination);
}

// Hash all source bytes outside ordinary function bodies, including imports,
// attributes, constants, layouts and spelling. Declaration/interface edits
// invalidate the owning module and every qualified-reference/import dependent;
// body-only edits invalidate their owner via its separate full-content hash.
// Conditional declarations
// fail closed rather than pretending this is a complete semantic projection.
unsafe bool module_cache_source_projection(
    text source, ref ResolutionParsedSource parsed, ref DBuffer output
) {
    if !parsed.reusable || text.byte_length(source) > 131072 { return false; }
    usize node = 0;
    while node < parsed.syntax.length {
        if read_record_field(parsed.syntax_data, node, 0) == 8 { return false; }
        node = node + 1;
    }
    usize cursor = 0;
    usize source_length = text.byte_length(source);
    usize function_end = 0;
    bool awaiting_body = false;
    node = 0;
    // Parser records the function, parameters, then outer body before nested
    // statements. Check containment/end invariants and reject any unfamiliar
    // shape instead of repeatedly rescanning all syntax for each function.
    while node < parsed.syntax.length {
        usize kind = read_record_field(parsed.syntax_data, node, 0);
        if kind == 2 {
            usize start = read_record_field(parsed.syntax_data, node, 1);
            usize length = read_record_field(parsed.syntax_data, node, 2);
            if awaiting_body || start < cursor || start > source_length ||
                length > source_length - start { return false; }
            function_end = start + length;
            awaiting_body = true;
        } else if kind == 11 && awaiting_body {
            usize start = read_record_field(parsed.syntax_data, node, 1);
            usize length = read_record_field(parsed.syntax_data, node, 2);
            if start < cursor || start > source_length ||
                length > source_length - start || start + length != function_end {
                return false;
            }
            if byte_at_or_zero(source, start) == 123 {
                d_put_slice(output, source, cursor, start - cursor);
                d_put(output, "{}\n"); cursor = start + length;
            }
            awaiting_body = false;
        }
        node = node + 1;
    }
    if awaiting_body { return false; }
    d_put_slice(output, source, cursor, source_length - cursor);
    return output.ok;
}

// Resolution accepts an exported `module.symbol` (or short-module qualifier)
// even without an import declaration. Scan the exact source bytes, including
// function bodies, for every qualifier that the resolver can recognize.
// Comments and strings can create extra edges, which only cost cache hits.
unsafe bool module_cache_qualified_reference(text source, text name) {
    usize source_length = text.byte_length(source);
    usize name_length = text.byte_length(name);
    if name_length == 0 || name_length >= source_length { return false; }
    usize cursor = 0;
    while cursor + name_length < source_length {
        if starts_with_ascii(source, cursor, name) &&
            byte_at_or_zero(source, cursor + name_length) == 46 { return true; }
        cursor = cursor + 1;
    }
    return false;
}

unsafe bool module_cache_module_reference(
    text source, text project_source, ptr byte module_data, usize provider
) {
    usize start = read_record_field(module_data, provider, 0);
    usize length = read_record_field(module_data, provider, 1);
    text name = project_slice(project_source, start, length);
    usize short_start = project_short_start(name);
    text short_name = project_slice(name, short_start, length - short_start);
    return module_cache_qualified_reference(source, name) ||
        module_cache_qualified_reference(source, short_name) ||
        acceptance_source_imports(source, project_source, start, length);
}

unsafe bool module_cache_read_key_record(
    text prefix, usize module_index, ref ModuleCacheState cache
) {
    DBuffer record_path = d_buffer_create(text.byte_length(prefix) + 100);
    module_cache_path(record_path, prefix, ".k.", cache.keys, module_index, ".record");
    ptr byte data;
    usize length;
    status loaded = cli_coff_read_bounded_object(
        d_buffer_text(record_path), 130, out data, out length
    );
    d_buffer_destroy(record_path);
    if !loaded.ok { return false; }
    bool ok = length == 130;
    usize digit = 0;
    while digit < 64 && ok {
        u8 value = cast(u8, *(data + 65 + digit));
        ok = *(data + digit) == *(cache.keys.data + module_index * 64 + digit) &&
            ((value >= 48 && value <= 57) || (value >= 97 && value <= 102));
        digit = digit + 1;
    }
    if ok { ok = *(data + 64) == 10 && *(data + 129) == 10; }
    if ok {
        digit = 0;
        while digit < 64 {
            *(cache.hashes.data + module_index * 64 + digit) = *(data + 65 + digit);
            digit = digit + 1;
        }
    }
    memory.free(data);
    return ok;
}

unsafe bool module_cache_read_hit(
    text prefix, usize module_index, ref ModuleCacheState cache
) {
    if !module_cache_read_key_record(prefix, module_index, cache) { return false; }
    bool ok = true;
    DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 100);
    module_cache_path(object_path, prefix, ".o.", cache.hashes, module_index, ".obj");
    DBuffer hash = d_buffer_create(65);
    d_put_raw(hash, cache.hashes.data + module_index * 64, 64);
    usize saved_start = cache.saved.length;
    ok = coff_link_append_published_object_mode(
        cache.saved, d_buffer_text(object_path), d_buffer_text(hash), 0, true
    );
    if ok {
        usize bytes = native_read_u32(cache.saved, saved_start);
        DBuffer view = DBuffer{
            data = cache.saved.data + saved_start + 4,
            length = bytes, capacity = bytes, ok = true
        };
        CoffLinkObject object = coff_link_parse(view);
        ok = object.ok;
    }
    if ok { write_usize(cache.offsets, module_index * size_of(usize), saved_start + 1); }
    else { cache.saved.length = saved_start; }
    d_buffer_destroy(hash);
    d_buffer_destroy(object_path);
    return ok;
}

// A whole-project validation snapshot is separate from per-module object
// keys. It may skip semantic work only for the exact compiler, manifest,
// project root, options schema, and every stable source byte previously
// validated and linked successfully. A changed source always takes the full
// acceptance path before consulting the object cache.
unsafe bool module_cache_project_key(
    text project_source, text project_root, ptr byte module_data,
    ref PackedBuffer modules, ptr byte source_data, usize source_bytes,
    ref DBuffer output
) {
    if modules.length == 0 || modules.length > 64 ||
        source_bytes > module_cache_source_limit() || text.byte_length(project_source) > 1048576 {
        return false;
    }
    DBuffer input = d_buffer_create(
        text.byte_length(project_source) + text.byte_length(project_root) +
        source_bytes + modules.length * 128 + 4096
    );
    d_put(input, "openc-project-validation-v1:windows-x86_64-llp64:stable-coff:serial\n");
    d_put_usize(input, text.byte_length(project_root));
    d_put(input, ":"); d_put(input, project_root);
    d_put_usize(input, text.byte_length(project_source));
    d_put(input, ":"); d_put(input, project_source);
    ptr byte compiler_data;
    usize compiler_length;
    status compiler_loaded = cli_coff_read_bounded_object(
        process.executable_path(), 33554432, out compiler_data, out compiler_length
    );
    if !compiler_loaded.ok { d_buffer_destroy(input); return false; }
    DBuffer compiler_hash = d_buffer_create(65);
    module_cache_compiler_hash(compiler_data, compiler_length, compiler_hash);
    memory.free(compiler_data);
    d_put(input, d_buffer_text(compiler_hash));
    bool ok = input.ok && compiler_hash.ok;
    d_buffer_destroy(compiler_hash);
    usize module_index = 0;
    while module_index < modules.length && ok {
        text name = interface_module_name(project_source, module_data, module_index);
        if text.byte_length(name) == 0 || text.byte_length(name) > 1024 ||
            (module_index != 0 && name == interface_module_name(
                project_source, module_data, module_index - 1
            )) { ok = false; break; }
        d_put_usize(input, text.byte_length(name));
        d_put(input, ":"); d_put(input, name);
        usize first = read_record_field(module_data, module_index, 2);
        usize count = read_record_field(module_data, module_index, 3);
        usize source_index = 0;
        while source_index < count && ok {
            text source;
            status loaded = project_read_source_record(
                project_source, project_root, source_data,
                first + source_index, out source
            );
            if !loaded.ok || text.byte_length(source) > 131072 { ok = false; break; }
            d_put_usize(input, text.byte_length(source));
            d_put(input, ":"); d_put(input, source);
            ok = input.ok;
            source_index = source_index + 1;
        }
        module_index = module_index + 1;
    }
    if ok { module_cache_digest(input.data, input.length, output); }
    ok = ok && output.ok && output.length == 64;
    d_buffer_destroy(input);
    return ok;
}

unsafe bool source_partition_project_key(
    text project_source, text project_root, ptr byte module_data,
    ref PackedBuffer modules, ptr byte source_data, usize source_bytes,
    usize partitions, usize source_chunks, ref DBuffer output
) {
    DBuffer base = d_buffer_create(65);
    bool ok = module_cache_project_key(
        project_source, project_root, module_data, modules,
        source_data, source_bytes, base
    );
    DBuffer input = d_buffer_create(160);
    if ok {
        d_put(input, "openc-source-partition-project-v1:");
        d_put_usize(input, partitions); d_put(input, ":");
        d_put_usize(input, source_chunks); d_put(input, ":");
        d_put(input, d_buffer_text(base));
        if input.ok { module_cache_digest(input.data, input.length, output); }
        ok = input.ok && output.ok && output.length == 64;
    }
    d_buffer_destroy(input); d_buffer_destroy(base);
    return ok;
}

unsafe void module_cache_project_record_path(
    text prefix, text key, ref DBuffer output
) {
    d_put(output, prefix); d_put(output, ".p.");
    d_put(output, key); d_put(output, ".record");
}

unsafe bool module_cache_lower_hex(ptr byte data, usize length) {
    usize index = 0;
    while index < length {
        u8 value = cast(u8, *(data + index));
        if !((value >= 48 && value <= 57) ||
            (value >= 97 && value <= 102)) { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool module_cache_project_publish(
    text prefix, text key, ref ModuleCacheState cache, usize module_count
) {
    if !cache.enabled || text.byte_length(key) != 64 ||
        cache.entry.length != 71 || cache.hashes.length != module_count * 64 {
        return false;
    }
    DBuffer record = d_buffer_create(212 + module_count * 64);
    d_put(record, "OCVC0001\n");
    d_put(record, key);
    d_put_raw(record, cache.entry.data, 71);
    pe32_put_u32(record, module_count);
    d_put_raw(record, cache.hashes.data, module_count * 64);
    DBuffer checksum = d_buffer_create(65);
    if record.ok { module_cache_digest(record.data, record.length, checksum); }
    d_put(record, d_buffer_text(checksum));
    DBuffer path = d_buffer_create(text.byte_length(prefix) + 110);
    module_cache_project_record_path(prefix, key, path);
    bool ok = record.ok && record.length == 212 + module_count * 64 &&
        checksum.ok && path.ok && module_cache_publish(
            d_buffer_text(path), record.data, record.length
        );
    d_buffer_destroy(path); d_buffer_destroy(checksum);
    d_buffer_destroy(record);
    return ok;
}

// Returns 0 for a missing/damaged cache hint, 1 for a successful no-op
// relink, and -1 for an output/link failure after validated inputs were used.
unsafe i32 module_cache_project_dispose(ref DBuffer bundle, i32 result) {
    // The link bundle can grow. A `scope d_buffer_destroy(bundle)` captures
    // its original allocation and would double-free after reserve replaces it.
    d_buffer_destroy(bundle);
    return result;
}

unsafe i32 module_cache_project_try(
    text project_source, ptr byte module_data, ref PackedBuffer modules,
    text output_prefix, text linked_output, text cache_prefix,
    text key, usize source_partitions, ref BuildTimings timings
) {
    usize unit_count = modules.length;
    usize source_count = 0;
    if source_partitions != 0 {
        unit_count = source_partitions;
        usize source_module = 0;
        while source_module < modules.length {
            usize end = read_record_field(module_data, source_module, 2) +
                read_record_field(module_data, source_module, 3);
            if end > source_count { source_count = end; }
            source_module = source_module + 1;
        }
        if source_partitions > 32 || source_count < source_partitions {
            return 0;
        }
    }
    DBuffer path = d_buffer_create(text.byte_length(cache_prefix) + 110);
    ptr byte path_cleanup_owner = reinterpret(ptr byte, &path); scope d_buffer_destroy_owner(path_cleanup_owner);
    module_cache_project_record_path(cache_prefix, key, path);
    if !path.ok { return 0; }
    ptr byte data;
    usize length;
    status loaded = cli_coff_read_bounded_object(
        d_buffer_text(path), 4308, out data, out length
    );
    if !loaded.ok { return 0; }
    scope memory.free(data);
    usize expected = 212 + unit_count * 64;
    DBuffer record_view = DBuffer{
        data = data, length = length, capacity = length, ok = true
    };
    if length != expected || unit_count > 64 ||
        !span_equals_ascii(d_buffer_text(record_view), 0, 9, "OCVC0001\n") { return 0; }
    usize digit = 0;
    while digit < 64 {
        if *(data + 9 + digit) != byte_at_or_zero(key, digit) { return 0; }
        digit = digit + 1;
    }
    if native_read_u32(record_view, 144) != unit_count { return 0; }
    DBuffer entry_prefix = DBuffer{
        data = data + 73, length = 7, capacity = 7, ok = true
    };
    if !span_equals_ascii(d_buffer_text(entry_prefix), 0, 7, "$openc$") ||
        !module_cache_lower_hex(data + 80, 64) { return 0; }
    DBuffer checksum = d_buffer_create(65);
    ptr byte checksum_cleanup_owner = reinterpret(ptr byte, &checksum); scope d_buffer_destroy_owner(checksum_cleanup_owner);
    module_cache_digest(data, length - 64, checksum);
    if !checksum.ok { return 0; }
    digit = 0;
    while digit < 64 {
        if *(data + length - 64 + digit) != *(checksum.data + digit) { return 0; }
        digit = digit + 1;
    }
    DBuffer bundle = d_buffer_create(1024);
    ptr byte offsets = memory.alloc((unit_count + 1) * size_of(usize));
    scope memory.free(offsets);
    usize hits = 0;
    usize module_index = 0;
    while module_index < unit_count {
        write_usize(offsets, module_index * size_of(usize), 0);
        ptr byte hash_data = data + 148 + module_index * 64;
        if !module_cache_lower_hex(hash_data, 64) {
            return module_cache_project_dispose(bundle, 0);
        }
        DBuffer hash = DBuffer{
            data = hash_data, length = 64, capacity = 64, ok = true
        };
        if d_buffer_text(hash) !=
            "0000000000000000000000000000000000000000000000000000000000000000" {
            usize start = bundle.length;
            DBuffer object_path = d_buffer_create(text.byte_length(cache_prefix) + 100);
            d_put(object_path, cache_prefix); d_put(object_path, ".o.");
            d_put_raw(object_path, hash_data, 64); d_put(object_path, ".obj");
            bool ok = object_path.ok && coff_link_append_published_object_mode(
                bundle, d_buffer_text(object_path), d_buffer_text(hash), 0, true
            );
            d_buffer_destroy(object_path);
            if !ok { return module_cache_project_dispose(bundle, 0); }
            usize bytes = native_read_u32(bundle, start);
            DBuffer view = DBuffer{
                data = bundle.data + start + 4,
                length = bytes, capacity = bytes, ok = true
            };
            CoffLinkObject object = coff_link_parse(view);
            if !object.ok { return module_cache_project_dispose(bundle, 0); }
            write_usize(offsets, module_index * size_of(usize), start + 1);
            hits = hits + 1;
        }
        module_index = module_index + 1;
    }
    DBuffer manifest_path = d_buffer_create(text.byte_length(output_prefix) + 20);
    ptr byte manifest_path_cleanup_owner = reinterpret(ptr byte, &manifest_path); scope d_buffer_destroy_owner(manifest_path_cleanup_owner);
    d_put(manifest_path, output_prefix); d_put(manifest_path, ".modules.json");
    if !manifest_path.ok || d_buffer_text(manifest_path) == linked_output {
        io.error("error[OPENC-COFF-LINK-PATH]: linked output collides with manifest\n");
        return module_cache_project_dispose(bundle, -1);
    }
    DBuffer manifest = d_buffer_create(
        unit_count * (text.byte_length(output_prefix) + 1024) + 4096
    );
    ptr byte manifest_cleanup_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_cleanup_owner);
    // Once authenticated inputs are accepted, invalidate a prior COMPLETE
    // output before replacing any object or PE at this output prefix.
    status invalidated = status{ code = 1 };
    if source_partitions != 0 {
        invalidated = file.write_text(d_buffer_text(manifest_path),
            "{\"schema\":\"openc.source_partition_coff_set.v1\",\"status\":\"INCOMPLETE\"}\n");
    } else {
        invalidated = file.write_text(d_buffer_text(manifest_path),
            "{\"schema\":\"openc.module_coff_set.v1\",\"status\":\"INCOMPLETE\"}\n");
    }
    if !invalidated.ok { return module_cache_project_dispose(bundle, -1); }
    if source_partitions != 0 {
        d_put(manifest, "{\"schema\":\"openc.source_partition_coff_set.v1\",\"status\":\"COMPLETE\",\"target\":\"windows-x86_64-llp64\",\"partitions\":[\n");
    } else {
        d_put(manifest, "{\"schema\":\"openc.module_coff_set.v1\",\"status\":\"COMPLETE\",\"target\":\"windows-x86_64-llp64\",\"modules\":[\n");
    }
    module_index = 0;
    usize emitted = 0;
    while module_index < unit_count {
        usize saved = read_usize(offsets, module_index * size_of(usize));
        if saved != 0 {
            DBuffer output_path = d_buffer_create(text.byte_length(output_prefix) + 100);
            bool ok = true;
            if source_partitions != 0 {
                d_put(output_path, output_prefix);
                d_put(output_path, ".part.");
                d_put_usize(output_path, module_index);
                d_put(output_path, ".obj");
                ok = output_path.ok;
            } else {
                text name = interface_module_name(
                    project_source, module_data, module_index
                );
                ok = coff_module_object_path_for_name(
                    name, output_prefix, output_path
                );
            }
            if !ok || d_buffer_text(output_path) == linked_output {
                d_buffer_destroy(output_path);
                return module_cache_project_dispose(bundle, -1);
            }
            usize bytes = native_read_u32(bundle, saved - 1);
            status written = file.write_bytes(
                d_buffer_text(output_path), bundle.data + saved + 3, bytes
            );
            if !written.ok {
                d_buffer_destroy(output_path);
                return module_cache_project_dispose(bundle, -1);
            }
            if emitted != 0 { d_put(manifest, ",\n"); }
            if source_partitions != 0 {
                d_put(manifest, "{\"source_first\":");
                d_put_usize(manifest,
                    source_count * module_index / source_partitions);
                d_put(manifest, ",\"source_end\":");
                d_put_usize(manifest,
                    source_count * (module_index + 1) / source_partitions);
            } else {
                text name = interface_module_name(
                    project_source, module_data, module_index
                );
                d_put(manifest, "{\"module\":");
                cli_json_text(manifest, name);
            }
            d_put(manifest, ",\"object\":"); cli_json_text(manifest, d_buffer_text(output_path));
            d_put(manifest, ",\"sha256\":");
            DBuffer hash = DBuffer{
                data = data + 148 + module_index * 64,
                length = 64, capacity = 64, ok = true
            };
            cli_json_text(manifest, d_buffer_text(hash));
            d_put(manifest, ",\"cache_hit\":true}");
            emitted = emitted + 1;
            d_buffer_destroy(output_path);
        }
        module_index = module_index + 1;
    }
    d_put(manifest, "\n]}\n");
    if !manifest.ok { return module_cache_project_dispose(bundle, -1); }
    DBuffer entry = d_buffer_create(72);
    ptr byte entry_cleanup_owner = reinterpret(ptr byte, &entry); scope d_buffer_destroy_owner(entry_cleanup_owner);
    d_put_raw(entry, data + 73, 71);
    if !entry.ok { return module_cache_project_dispose(bundle, -1); }
    status linked = coff_link_bundle_with_entry(bundle, entry, linked_output);
    if !linked.ok { return module_cache_project_dispose(bundle, -1); }
    status finished = file.write_text(d_buffer_text(manifest_path), d_buffer_text(manifest));
    if !finished.ok { return module_cache_project_dispose(bundle, -1); }
    timings.object_cache_enabled = true;
    timings.object_cache_hits = hits;
    timings.object_cache_misses = 0;
    timings.object_cache_validation_skipped = true;
    timings.module_selection_enabled = true;
    return module_cache_project_dispose(bundle, 1);
}

unsafe bool module_cache_prepare(
    ref IrContext context, ptr byte parsed_source_cache,
    text prefix, usize entry_module, ref ModuleCacheState cache, ref BuildTimings timings
) {
    if context.modules.length == 0 || context.modules.length > 64 ||
        timings.source_bytes > module_cache_source_limit() || context.symbols.length > module_cache_symbol_limit() {
        return false;
    }
    usize name_index = 0;
    while name_index < context.modules.length {
        text name = interface_module_name(context.project_source, context.module_data, name_index);
        if text.byte_length(name) == 0 || text.byte_length(name) > 1024 { return false; }
        if name_index != 0 && name == interface_module_name(
            context.project_source, context.module_data, name_index - 1
        ) { return false; }
        name_index = name_index + 1;
    }
    cache.keys = d_buffer_create(context.modules.length * 64 + 1);
    cache.hashes = d_buffer_create(context.modules.length * 64 + 1);
    cache.saved = d_buffer_create(1024);
    cache.entry = d_buffer_create(80);
    cache.offsets = memory.alloc((context.modules.length + 1) * size_of(usize));
    DBuffer contents = d_buffer_create(context.modules.length * 64 + 1);
    DBuffer module_interfaces = d_buffer_create(context.modules.length * 64 + 1);
    DBuffer interfaces = d_buffer_create(
        text.byte_length(context.project_source) + 1024
    );
    ptr byte dependencies = memory.alloc(
        context.modules.length * context.modules.length * size_of(usize)
    );
    usize edge = 0;
    while edge < context.modules.length * context.modules.length {
        write_usize(dependencies, edge * size_of(usize), 0);
        edge = edge + 1;
    }
    d_put(interfaces, "openc-module-cache-v2:windows-x86_64-llp64:stable-coff:serial\n");
    d_put(interfaces, context.project_source);
    ptr byte compiler_data;
    usize compiler_length;
    status compiler_loaded = cli_coff_read_bounded_object(
        process.executable_path(), 33554432, out compiler_data, out compiler_length
    );
    if !compiler_loaded.ok {
        memory.free(dependencies); d_buffer_destroy(module_interfaces);
        d_buffer_destroy(contents); d_buffer_destroy(interfaces);
        return false;
    }
    bool ok = true;
    DBuffer compiler_hash = d_buffer_create(65);
    module_cache_compiler_hash(compiler_data, compiler_length, compiler_hash);
    memory.free(compiler_data);
    d_put(interfaces, d_buffer_text(compiler_hash));
    ok = compiler_hash.ok;
    d_buffer_destroy(compiler_hash);
    usize module_index = 0;
    while module_index < context.modules.length && ok {
        write_usize(cache.offsets, module_index * size_of(usize), 0);
        write_usize(dependencies,
            (module_index * context.modules.length + module_index) * size_of(usize), 1);
        DBuffer module_content = d_buffer_create(timings.source_bytes + 8192);
        DBuffer module_interface = d_buffer_create(
            timings.source_files * 80 + 2048
        );
        text module_name = interface_module_name(
            context.project_source, context.module_data, module_index
        );
        d_put_usize(module_content, text.byte_length(module_name));
        d_put(module_content, ":"); d_put(module_content, module_name);
        d_put(module_content, "\n");
        d_put_usize(module_interface, text.byte_length(module_name));
        d_put(module_interface, ":"); d_put(module_interface, module_name);
        d_put(module_interface, "\n");
        usize first = read_record_field(context.module_data, module_index, 2);
        usize count = read_record_field(context.module_data, module_index, 3);
        usize source_index = 0;
        while source_index < count && ok {
            text source;
            status loaded = project_read_source_record(
                context.project_source, context.project_root,
                context.source_data, first + source_index, out source
            );
            if !loaded.ok {
                d_buffer_destroy(module_interface); d_buffer_destroy(module_content);
                memory.free(dependencies); d_buffer_destroy(module_interfaces);
                d_buffer_destroy(contents); d_buffer_destroy(interfaces);
                return false;
            }
            ok = text.byte_length(source) <= 131072;
            DBuffer projected = d_buffer_create(text.byte_length(source) + 8192);
            ResolutionParsedSource parsed = resolution_cached_parsed_source(
                parsed_source_cache, first + source_index
            );
            if ok { ok = module_cache_source_projection(source, parsed, projected); }
            DBuffer source_hash = d_buffer_create(65);
            if ok {
                module_cache_digest(projected.data, projected.length, source_hash);
                d_put(module_interface, d_buffer_text(source_hash));
                d_put(module_interface, "\n");
                d_put_usize(module_content, text.byte_length(source));
                d_put(module_content, ":"); d_put(module_content, source);
                ok = source_hash.ok && module_interface.ok && module_content.ok;
                usize provider = 0;
                while provider < context.modules.length && ok {
                    if provider != module_index && module_cache_module_reference(
                        source, context.project_source, context.module_data, provider
                    ) {
                        write_usize(dependencies,
                            (module_index * context.modules.length + provider) *
                                size_of(usize), 1);
                    }
                    provider = provider + 1;
                }
            }
            d_buffer_destroy(source_hash); d_buffer_destroy(projected);
            source_index = source_index + 1;
        }
        if ok {
            module_cache_digest(module_content.data, module_content.length, contents);
            module_cache_digest(module_interface.data, module_interface.length,
                module_interfaces);
            ok = contents.ok && module_interfaces.ok;
        }
        d_buffer_destroy(module_interface);
        d_buffer_destroy(module_content);
        module_index = module_index + 1;
    }
    DBuffer base_hash = d_buffer_create(65);
    if ok { module_cache_digest(interfaces.data, interfaces.length, base_hash); }
    ok = ok && base_hash.ok && base_hash.length == 64;
    // Boolean transitive closure. A provider interface change must invalidate
    // every module whose code or exported API can depend on it, not unrelated
    // modules. All edges are conservative textual supersets of resolver paths.
    usize via = 0;
    while via < context.modules.length && ok {
        usize dependent = 0;
        while dependent < context.modules.length {
            if read_usize(dependencies,
                (dependent * context.modules.length + via) * size_of(usize)) != 0 {
                usize provider = 0;
                while provider < context.modules.length {
                    if read_usize(dependencies,
                        (via * context.modules.length + provider) * size_of(usize)) != 0 {
                        write_usize(dependencies,
                            (dependent * context.modules.length + provider) *
                                size_of(usize), 1);
                    }
                    provider = provider + 1;
                }
            }
            dependent = dependent + 1;
        }
        via = via + 1;
    }
    module_index = 0;
    while module_index < context.modules.length && ok {
        DBuffer key = d_buffer_create(128 + context.modules.length * 64);
        d_put(key, d_buffer_text(base_hash));
        d_put_raw(key, contents.data + module_index * 64, 64);
        usize provider = 0;
        while provider < context.modules.length {
            if read_usize(dependencies,
                (module_index * context.modules.length + provider) * size_of(usize)) != 0 {
                d_put_raw(key, module_interfaces.data + provider * 64, 64);
            }
            provider = provider + 1;
        }
        if key.ok { module_cache_digest(key.data, key.length, cache.keys); }
        d_put(cache.hashes, "0000000000000000000000000000000000000000000000000000000000000000");
        d_buffer_destroy(key);
        ok = cache.keys.ok && cache.hashes.ok;
        module_index = module_index + 1;
    }
    d_buffer_destroy(base_hash); d_buffer_destroy(interfaces);
    d_buffer_destroy(module_interfaces); d_buffer_destroy(contents);
    memory.free(dependencies);
    // Only the entry's stable identity is needed by a saved-object link. Do
    // not hash/reparse every function in every module on a no-op build.
    usize entry = context.symbols.length;
    usize symbol = 0;
    while symbol < context.symbols.length {
        if read_record_field(context.symbol_data, symbol, 0) == resolution_symbol_function() &&
            c_function_is_entry(context, symbol, entry_module) {
            if entry != context.symbols.length { ok = false; }
            entry = symbol;
        }
        symbol = symbol + 1;
    }
    if entry == context.symbols.length { ok = false; }
    if ok {
        usize source_record = read_record_field(context.symbol_data, entry, 1);
        text source;
        status loaded = project_read_source_record(context.project_source, context.project_root,
            context.source_data, source_record, out source);
        ResolutionParsedSource parsed = resolution_cached_parsed_source(parsed_source_cache, source_record);
        DBuffer hash = d_buffer_create(65);
        ptr byte offsets = memory.alloc((context.symbols.length + 1) * size_of(usize));
        if loaded.ok && parsed.reusable {
            ok = coff_stable_add_symbol(context, source, parsed.syntax_data, parsed.syntax,
                entry, hash, offsets);
            d_put(cache.entry, "$openc$"); d_put(cache.entry, d_buffer_text(hash));
            ok = ok && cache.entry.ok && cache.entry.length == 71;
        } else { ok = false; }
        memory.free(offsets); d_buffer_destroy(hash);
    }
    cache.enabled = ok;
    if ok {
        timings.object_cache_enabled = true;
        module_index = 0;
        while module_index < context.modules.length {
            if module_cache_read_hit(prefix, module_index, cache) {
                timings.object_cache_hits = timings.object_cache_hits + 1;
            } else {
                timings.object_cache_misses = timings.object_cache_misses + 1;
            }
            module_index = module_index + 1;
        }
    }
    return ok;
}

usize source_partition_index(
    usize source_record, usize source_count, usize partitions
) {
    if source_count == 0 || partitions == 0 { return 0; }
    return ((source_record + 1) * partitions - 1) / source_count;
}

// Source partitions are native object units, not language modules. Every
// partition key includes the declaration projection of the entire project;
// a public or private declaration change invalidates all units. A body edit
// changes only its own unit's full-content digest. This conservative scheme
// avoids pretending that unqualified cross-file names are separate modules.
// The native cache is little-endian x64/LLP64. Append one complete binary
// identity record instead of 32 checked byte appends per function.
unsafe void module_cache_append_function_identity(ref DBuffer numbering,
    usize symbol, usize source, usize module, usize type_id
) {
    if !numbering.ok { return; }
    if size_of(usize) == 8 {
        if numbering.length > numbering.capacity ||
            numbering.capacity - numbering.length < 32 {
            numbering.ok = false;
        } else {
            ptr byte row = numbering.data + numbering.length;
            write_usize(row, 0, symbol);
            write_usize(row, 8, source);
            write_usize(row, 16, module);
            write_usize(row, 24, type_id);
            numbering.length = numbering.length + 32;
        }
    } else {
        pe32_put_u64(numbering, cast(u64, symbol));
        pe32_put_u64(numbering, cast(u64,
            source));
        pe32_put_u64(numbering, cast(u64,
            module));
        pe32_put_u64(numbering, cast(u64,
            type_id));
    }
}

unsafe bool source_partition_cache_prepare(
    ref IrContext context, ptr byte parsed_source_cache,
    text prefix, usize entry_module, usize partitions,
    usize source_chunks, ptr byte frontend_rows,
    ptr byte frontend_projections, usize frontend_projection_length,
    text known_compiler_hash,
    bool read_saved, usize key_type_count,
    ref ModuleCacheState cache, ref BuildTimings timings
) {
    usize source_count = c_project_source_count(context);
    // Native records are reused only under the closed-type worker path.
    // Serial lowering may create derived type IDs lazily and cannot yet
    // promise the same numbering after another source's implementation edit.
    if cache.native_objects && source_chunks != 2 && source_chunks != 4 {
        return false;
    }
    if partitions < 2 || partitions > 32 || source_count < partitions ||
        context.modules.length == 0 || context.modules.length > 64 ||
        timings.source_bytes > module_cache_source_limit() || context.symbols.length > module_cache_symbol_limit() {
        return false;
    }
    cache.keys = d_buffer_create(partitions * 64 + 1);
    cache.hashes = d_buffer_create(partitions * 64 + 1);
    cache.saved = d_buffer_create(1024);
    cache.entry = d_buffer_create(80);
    cache.offsets = memory.alloc((partitions + 1) * size_of(usize));
    if cache.offsets == null || !cache.keys.ok ||
        !cache.hashes.ok || !cache.saved.ok || !cache.entry.ok {
        return false;
    }
    // Hash each source group's exact length-delimited stream independently.
    // Retaining the whole project content duplicates megabytes of source
    // pages while the cold cache job overlaps all native workers.
    usize content_capacity = 0;
    usize sizing_bytes = 0;
    usize sizing_partition = 1;
    usize sizing_source = 0;
    while sizing_source < source_count {
        if sizing_partition < partitions &&
            sizing_source == source_count * sizing_partition / partitions {
            if sizing_bytes > content_capacity { content_capacity = sizing_bytes; }
            sizing_bytes = 0; sizing_partition = sizing_partition + 1;
        }
        text source;
        status loaded = project_read_source_record(context.project_source,
            context.project_root, context.source_data, sizing_source, out source);
        if !loaded.ok || text.byte_length(source) > 131072 { return false; }
        sizing_bytes = sizing_bytes + text.byte_length(source) + 24;
        sizing_source = sizing_source + 1;
    }
    if sizing_bytes > content_capacity { content_capacity = sizing_bytes; }
    usize native_interface_bytes = 0;
    if cache.native_objects { native_interface_bytes = timings.source_bytes; }
    DBuffer interface = d_buffer_create(
        text.byte_length(context.project_source) +
        text.byte_length(context.project_root) + source_count * 80 +
        context.symbols.length * 32 + native_interface_bytes + 4096
    );
    ptr byte interface_cleanup_owner = reinterpret(ptr byte, &interface); scope d_buffer_destroy_owner(interface_cleanup_owner);
    DBuffer contents = d_buffer_create(content_capacity + 1);
    ptr byte contents_cleanup_owner = reinterpret(ptr byte, &contents); scope d_buffer_destroy_owner(contents_cleanup_owner);
    DBuffer content_hashes = d_buffer_create(partitions * 64 + 1);
    ptr byte hashes_cleanup_owner = reinterpret(ptr byte, &content_hashes); scope d_buffer_destroy_owner(hashes_cleanup_owner);
    if cache.native_objects {
        d_put(interface, "openc-native-object-cache-v5:windows-x86_64-llp64\n");
        cache.stable_offsets = memory.alloc((partitions + 1) * size_of(usize));
        DBuffer numbering = d_buffer_create(context.symbols.length * 32 + 128);
        DBuffer type_hash = d_buffer_create(65);
        usize type_count = context.types.length;
        if key_type_count < 19 || key_type_count > type_count { return false; }
        type_count = key_type_count;
        DBuffer type_identity = d_buffer_create(type_count * record_stride());
        if type_identity.data == null { d_buffer_destroy(type_identity); return false; }
        resolution_copy_records(type_identity.data, context.type_data, type_count);
        type_identity.length = type_count * record_stride();
        usize type = 19;
        while type < type_count {
            usize flags = read_record_field(context.type_data, type, 4);
            if read_record_field(context.type_data, type, 0) == 9 && (flags / 8) % 2 == 0 {
                // Complete declaration spelling is bound below. Native code
                // does not encode declaration byte offsets, so an earlier
                // body's length change need not invalidate other groups.
                write_record_field(type_identity.data, type, 2, 0);
                write_record_field(type_identity.data, type, 3, 0);
            }
            type = type + 1;
        }
        module_cache_compiler_hash(type_identity.data, type_identity.length, type_hash);
        d_buffer_destroy(type_identity);
        d_put(numbering, d_buffer_text(type_hash));
        usize numbered_symbol = 0;
        while numbered_symbol < context.symbols.length {
            if read_record_field(context.symbol_data, numbered_symbol, 0) ==
                resolution_symbol_function() {
                module_cache_append_function_identity(numbering, numbered_symbol,
                    read_record_field(context.symbol_data, numbered_symbol, 1),
                    read_record_field(context.detail_data, numbered_symbol, 0),
                    read_record_field(context.symbol_data, numbered_symbol, 4));
            }
            numbered_symbol = numbered_symbol + 1;
        }
        if !numbering.ok || !type_hash.ok || cache.stable_offsets == null {
            d_buffer_destroy(type_hash); d_buffer_destroy(numbering); return false;
        }
        module_cache_digest(numbering.data, numbering.length, interface);
        d_buffer_destroy(type_hash); d_buffer_destroy(numbering);
    } else {
        d_put(interface, "openc-source-partition-cache-v2:windows-x86_64-llp64\n");
    }
    d_put_usize(interface, partitions); d_put(interface, ":");
    d_put_usize(interface, source_chunks); d_put(interface, ":");
    d_put(interface, context.project_root);
    d_put(interface, context.project_source);
    // Flow's project-wide conservative gates can depend on body-local
    // symbols. Include their resolved values before trusting a saved source
    // partition as evidence that unchanged sources need no revalidation.
    d_put(interface, "\nflow-flags:");
    if flow_project_has_pointer_symbol(
            context.type_data, context.symbol_data, context.symbols
        ) { d_put(interface, "1:"); }
    else { d_put(interface, "0:"); }
    if flow_project_has_unsafe_function(
            context.project_source, context.project_root,
            context.source_data, context.symbol_data,
            context.detail_data, context.symbols
        ) { d_put(interface, "1\n"); }
    else { d_put(interface, "0\n"); }
    DBuffer compiler_hash = d_buffer_create(65);
    if cache.native_objects && text.byte_length(known_compiler_hash) == 64 {
        d_put(compiler_hash, known_compiler_hash);
    } else {
        if !module_cache_compiler_file_hash(process.executable_path(), compiler_hash) {
            d_buffer_destroy(compiler_hash); return false;
        }
    }
    d_put(interface, d_buffer_text(compiler_hash));
    bool ok = interface.ok && contents.ok && compiler_hash.ok;
    d_buffer_destroy(compiler_hash);
    usize source_record = 0;
    usize next_partition = 0;
    usize module_index = 0;
    while module_index < context.modules.length && ok {
        text module_name = interface_module_name(
            context.project_source, context.module_data, module_index
        );
        d_put_usize(interface, text.byte_length(module_name));
        d_put(interface, ":"); d_put(interface, module_name);
        module_index = module_index + 1;
    }
    // Source IDs retain parser order when the module table is sorted. Keys
    // and native partitions must visit that original source order, rather
    // than silently rejecting an otherwise valid unsorted module manifest.
    while source_record < source_count && ok {
        while next_partition < partitions &&
            source_record == source_count * next_partition / partitions {
            if next_partition != 0 {
                module_cache_digest(contents.data, contents.length, content_hashes);
                contents.length = 0;
            }
            next_partition = next_partition + 1;
        }
        text source;
        status loaded = project_read_source_record(
            context.project_source, context.project_root,
            context.source_data, source_record, out source
        );
        if !loaded.ok || text.byte_length(source) > 131072 {
            ok = false; break;
        }
        bool borrowed_projection = cache.native_objects && frontend_rows != null &&
            frontend_projections != null;
        DBuffer projected = DBuffer{data = null, length = 0, capacity = 0, ok = true};
        DBuffer declaration_hash = d_buffer_create(65);
        if borrowed_projection {
            DBuffer rows = DBuffer{data = frontend_rows, length = source_count * 232,
                capacity = source_count * 232, ok = true};
            usize start = native_read_u32(rows, source_record * 232 + 216);
            usize length = native_read_u32(rows, source_record * 232 + 220);
            ok = start <= frontend_projection_length;
            if ok { ok = length <= frontend_projection_length - start; }
            if ok {
                projected = DBuffer{data = frontend_projections + start,
                    length = length, capacity = length, ok = true};
            }
        } else {
            ResolutionParsedSource parsed = resolution_cached_parsed_source(
                parsed_source_cache, source_record);
            projected = d_buffer_create(text.byte_length(source) + 8192);
            ok = module_cache_source_projection(source, parsed, projected);
        }
        if ok {
            if cache.native_objects {
                // One length-delimited declaration stream avoids a pure
                // SHA invocation for each small source projection. The
                // complete interface is hashed once below.
                d_put_usize(interface, projected.length); d_put(interface, ":");
                d_put_raw(interface, projected.data, projected.length);
            } else {
                module_cache_digest(projected.data, projected.length, declaration_hash);
                d_put(interface, d_buffer_text(declaration_hash));
            }
            d_put_usize(contents, text.byte_length(source));
            d_put(contents, ":"); d_put(contents, source);
            ok = projected.ok && declaration_hash.ok &&
                interface.ok && contents.ok;
        }
        d_buffer_destroy(declaration_hash);
        if !borrowed_projection { d_buffer_destroy(projected); }
        source_record = source_record + 1;
    }
    ok = ok && source_record == source_count && next_partition == partitions;
    if ok { module_cache_digest(contents.data, contents.length, content_hashes); }
    ok = ok && content_hashes.ok && content_hashes.length == partitions * 64;
    DBuffer base_hash = d_buffer_create(65);
    if ok { module_cache_digest(interface.data, interface.length, base_hash); }
    ok = ok && base_hash.ok && base_hash.length == 64;
    usize partition = 0;
    while partition < partitions && ok {
        DBuffer key = d_buffer_create(150);
        d_put(key, d_buffer_text(base_hash));
        d_put(key, ":"); d_put_usize(key, partition);
        d_put(key, ":"); d_put_raw(key, content_hashes.data + partition * 64, 64);
        if key.ok {
            if cache.native_objects { module_cache_compiler_hash(key.data, key.length, cache.keys); }
            else { module_cache_digest(key.data, key.length, cache.keys); }
            d_put(cache.hashes,
                "0000000000000000000000000000000000000000000000000000000000000000");
            ok = cache.keys.ok && cache.hashes.ok;
        } else { ok = false; }
        d_buffer_destroy(key);
        partition = partition + 1;
    }
    d_buffer_destroy(base_hash);
    usize entry = context.symbols.length;
    usize symbol = 0;
    while symbol < context.symbols.length && ok {
        if read_record_field(context.symbol_data, symbol, 0) ==
            resolution_symbol_function() &&
            c_function_is_entry(context, symbol, entry_module) {
            if entry != context.symbols.length { ok = false; }
            entry = symbol;
        }
        symbol = symbol + 1;
    }
    if entry == context.symbols.length { ok = false; }
    if ok && !cache.native_objects {
        usize entry_source_record = read_record_field(context.symbol_data, entry, 1);
        text source;
        status loaded = project_read_source_record(
            context.project_source, context.project_root,
            context.source_data, entry_source_record, out source
        );
        ResolutionParsedSource parsed = resolution_cached_parsed_source(
            parsed_source_cache, entry_source_record
        );
        DBuffer hash = d_buffer_create(65);
        ptr byte offsets = memory.alloc((context.symbols.length + 1) * size_of(usize));
        if loaded.ok && parsed.reusable && offsets != null {
            ok = coff_stable_add_symbol(context, source, parsed.syntax_data,
                parsed.syntax, entry, hash, offsets);
            d_put(cache.entry, "$openc$"); d_put(cache.entry, d_buffer_text(hash));
            ok = ok && cache.entry.ok && cache.entry.length == 71;
        } else { ok = false; }
        memory.free(offsets); d_buffer_destroy(hash);
    }
    cache.enabled = ok;
    if ok {
        timings.object_cache_enabled = true;
        if cache.native_objects && read_saved {
            native_object_cache_load(prefix, partitions, source_count, cache);
        }
        partition = 0;
        while partition < partitions {
            write_usize(cache.offsets, partition * size_of(usize), 0);
            bool hit = false;
            if cache.native_objects {
                write_usize(cache.stable_offsets, partition * size_of(usize), 0);
                if read_saved {
                    hit = native_object_cache_read_hit(
                        prefix, partition, partitions, context, entry_module, cache);
                }
            } else {
                hit = module_cache_read_hit(prefix, partition, cache);
                // Discovery needs only the authenticated decision. The COFF
                // writer reopens hits after validation, so retain one object's
                // scratch instead of repeatedly growing a full compiler bundle.
                if hit {
                    write_usize(cache.offsets, partition * size_of(usize),
                        source_partition_evicted_offset());
                }
                cache.saved.length = 0;
            }
            if hit {
                timings.object_cache_hits = timings.object_cache_hits + 1;
            } else {
                timings.object_cache_misses = timings.object_cache_misses + 1;
            }
            partition = partition + 1;
        }
    }
    return ok;
}

usize source_partition_evicted_offset() {
    return coff_link_bundle_limit() + 1;
}

unsafe bool source_partition_cache_source_hit(
    ptr byte offsets, usize partitions,
    usize source_count, usize source_record
) {
    if offsets == null || partitions == 0 ||
        source_record >= source_count { return false; }
    usize partition = source_partition_index(
        source_record, source_count, partitions
    );
    return read_usize(offsets, partition * size_of(usize)) != 0;
}

// The object bytes were authenticated while deciding hits. Keep the hit
// decision, but release their 9 MiB heap bundle before four native acceptance
// workers create scratch. Each hit is authenticated again after workers join.
unsafe bool source_partition_cache_evict_saved(
    ref ModuleCacheState cache, usize partitions
) {
    // Small native bundles remain immutable compilation-owned snapshots.
    // Keeping at most 2 MiB avoids rereading/revalidating their bytes without
    // retaining the large compiler bundle across worker scratch allocation.
    if cache.native_objects && cache.saved.length <= 2097152 { return true; }
    DBuffer empty = d_buffer_create(1024);
    if !empty.ok { d_buffer_destroy(empty); return false; }
    d_buffer_destroy(cache.saved);
    cache.saved = empty;
    usize partition = 0;
    while partition < partitions {
        usize saved = read_usize(cache.offsets, partition * size_of(usize));
        if saved != 0 {
            write_usize(cache.offsets, partition * size_of(usize),
                source_partition_evicted_offset());
        }
        partition = partition + 1;
    }
    return true;
}

unsafe bool module_cache_store(
    text prefix, usize module_index, ref ModuleCacheState cache,
    ref DBuffer object, ref DBuffer digest
) {
    usize digit = 0;
    while digit < 64 {
        *(cache.hashes.data + module_index * 64 + digit) = *(digest.data + digit);
        digit = digit + 1;
    }
    DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 100);
    text suffix = ".obj";
    if cache.native_objects { suffix = ".nobj"; }
    module_cache_path(object_path, prefix, ".o.", cache.hashes, module_index, suffix);
    bool ok = object_path.ok && module_cache_publish(
        d_buffer_text(object_path), object.data, object.length
    );
    DBuffer record_path = d_buffer_create(text.byte_length(prefix) + 100);
    module_cache_path(record_path, prefix, ".k.", cache.keys, module_index, ".record");
    DBuffer record = d_buffer_create(131);
    d_put_raw(record, cache.keys.data + module_index * 64, 64);
    d_put(record, "\n"); d_put(record, d_buffer_text(digest)); d_put(record, "\n");
    if ok { ok = record.ok && record_path.ok && module_cache_publish(
        d_buffer_text(record_path), record.data, record.length
    ); }
    d_buffer_destroy(record); d_buffer_destroy(record_path);
    d_buffer_destroy(object_path);
    return ok;
}

unsafe status module_cache_write_set(
    ref IrContext context, ref DBuffer objects, text prefix,
    text cache_prefix, text linked_output, text project_key,
    ref ModuleCacheState cache, ref BuildTimings timings
) {
    DBuffer manifest_path = d_buffer_create(text.byte_length(prefix) + 20);
    ptr byte manifest_path_cleanup_owner = reinterpret(ptr byte, &manifest_path); scope d_buffer_destroy_owner(manifest_path_cleanup_owner);
    d_put(manifest_path, prefix); d_put(manifest_path, ".modules.json");
    if d_buffer_text(manifest_path) == linked_output {
        io.error("error[OPENC-COFF-LINK-PATH]: linked output collides with manifest\n");
        return status{ code = 1 };
    }
    // An earlier COMPLETE result must not survive a failed replacement build.
    status invalidated = file.write_text(d_buffer_text(manifest_path),
        "{\"schema\":\"openc.module_coff_set.v1\",\"status\":\"INCOMPLETE\"}\n");
    if !invalidated.ok { return status{ code = 1 }; }
    DBuffer bundle = d_buffer_create(1024);
    DBuffer manifest = d_buffer_create(context.modules.length * (text.byte_length(prefix) + 1024) + 4096);
    d_put(manifest, "{\"schema\":\"openc.module_coff_set.v1\",\"status\":\"COMPLETE\",\"target\":\"windows-x86_64-llp64\",\"modules\":[\n");
    usize module_index = 0;
    usize emitted = 0;
    bool ok = true;
    while module_index < context.modules.length && ok {
        usize saved = read_usize(cache.offsets, module_index * size_of(usize));
        DBuffer object = DBuffer{ data = null, length = 0, capacity = 0, ok = true };
        bool hit = saved != 0;
        bool owned = false;
        usize records = 0;
        if hit {
            usize bytes = native_read_u32(cache.saved, saved - 1);
            object = DBuffer{ data = cache.saved.data + saved + 3,
                length = bytes, capacity = bytes, ok = true };
        } else {
            usize selected_bytes = 0;
            bool subset_owned = false;
            DBuffer subset = coff_module_select(context, objects, module_index,
                records, selected_bytes, subset_owned);
            ok = subset.ok;
            if ok && records != 0 {
                usize exports = 0;
                usize relocations = 0;
                object = native_build_coff_object(context, subset, exports, relocations, true, true);
                owned = true;
                ok = object.ok;
            }
            if subset_owned { d_buffer_destroy(subset); }
        }
        if ok && object.length != 0 {
            DBuffer digest = d_buffer_create(65);
            module_cache_digest(object.data, object.length, digest);
            DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 100);
            ok = coff_module_object_path(context, module_index, prefix, object_path) && digest.ok;
            if d_buffer_text(object_path) == linked_output { ok = false; }
            if ok {
                status written = file.write_bytes(d_buffer_text(object_path), object.data, object.length);
                ok = written.ok && coff_link_bundle_reserve(bundle, object.length + 4);
            }
            if ok {
                pe32_put_u32(bundle, object.length); d_put_raw(bundle, object.data, object.length);
                if !hit && !module_cache_store(cache_prefix, module_index, cache, object, digest) {
                    timings.object_cache_publish_failures = timings.object_cache_publish_failures + 1;
                }
                if emitted != 0 { d_put(manifest, ",\n"); }
                d_put(manifest, "{\"module\":"); cli_json_text(manifest, interface_module_name(
                    context.project_source, context.module_data, module_index));
                d_put(manifest, ",\"object\":"); cli_json_text(manifest, d_buffer_text(object_path));
                d_put(manifest, ",\"sha256\":"); cli_json_text(manifest, d_buffer_text(digest));
                d_put(manifest, ",\"cache_hit\":"); native_put_bool(manifest, hit);
                d_put(manifest, "}"); emitted = emitted + 1;
            }
            d_buffer_destroy(object_path); d_buffer_destroy(digest);
        }
        if owned { d_buffer_destroy(object); }
        module_index = module_index + 1;
    }
    d_put(manifest, "\n]}\n");
    status result = status{ code = 1 };
    if ok && cache.entry.ok && cache.entry.length == 71 && manifest.ok {
        result = coff_link_bundle_with_entry(bundle, cache.entry, linked_output);
        if result.ok {
            result = file.write_text(d_buffer_text(manifest_path), d_buffer_text(manifest));
        }
        if result.ok && timings.object_cache_publish_failures == 0 &&
            text.byte_length(project_key) == 64 &&
            !module_cache_project_publish(
                cache_prefix, project_key, cache, context.modules.length
            ) {
            timings.object_cache_publish_failures =
                timings.object_cache_publish_failures + 1;
        }
    }
    d_buffer_destroy(manifest); d_buffer_destroy(bundle);
    return result;
}

unsafe status source_partition_cache_write_set(
    ref IrContext context, ref DBuffer objects, text prefix,
    text linked_output, text cache_prefix, usize partitions,
    text project_key,
    ref ModuleCacheState cache, ref BuildTimings timings
) {
    status failed = status{ code = 1 };
    usize source_count = c_project_source_count(context);
    if !cache.enabled || partitions < 2 || partitions > 32 ||
        source_count < partitions || objects.length > 12582912 ||
        cache.keys.length != partitions * 64 ||
        cache.hashes.length != partitions * 64 {
        return failed;
    }
    usize profile_started = process.monotonic_milliseconds();
    DBuffer manifest_path = d_buffer_create(text.byte_length(prefix) + 20);
    d_put(manifest_path, prefix); d_put(manifest_path, ".modules.json");
    if !manifest_path.ok || d_buffer_text(manifest_path) == linked_output {
        d_buffer_destroy(manifest_path);
        return failed;
    }
    status invalidated = file.write_text(d_buffer_text(manifest_path),
        "{\"schema\":\"openc.source_partition_coff_set.v1\",\"status\":\"INCOMPLETE\"}\n");
    if !invalidated.ok { d_buffer_destroy(manifest_path); return failed; }
    DBuffer bundle = d_buffer_create(1024);
    DBuffer manifest = d_buffer_create(
        partitions * (text.byte_length(prefix) + 1024) + 4096
    );
    d_put(manifest, "{\"schema\":\"openc.source_partition_coff_set.v1\",\"status\":\"COMPLETE\",\"target\":\"windows-x86_64-llp64\",\"partitions\":[\n");
    DBuffer stable_hashes = DBuffer{
        data = null, length = 0, capacity = 0, ok = true
    };
    ptr byte stable_offsets = null;
    bool borrowed_identity = cache.stable_ready;
    bool ok = bundle.ok && manifest.ok &&
        context.symbols.length <= 262144;
    if ok && borrowed_identity {
        stable_hashes = cache.stable_hashes;
        stable_offsets = cache.stable_offsets;
        ok = stable_hashes.ok && stable_hashes.data != null &&
            stable_offsets != null && stable_hashes.length != 0;
    } else if ok {
        usize identity_started = process.monotonic_milliseconds();
        stable_hashes = d_buffer_create(context.symbols.length * 64 + 64);
        stable_offsets = memory.alloc(
            (context.symbols.length + 1) * size_of(usize)
        );
        ok = stable_hashes.ok && stable_offsets != null &&
            coff_stable_prepare(context, stable_hashes, stable_offsets);
        timings.coff_partition_identity_ms =
            process.monotonic_milliseconds() - identity_started;
    }
    usize partition = 0;
    usize emitted = 0;
    while partition < partitions && ok {
        usize first = source_count * partition / partitions;
        usize end = source_count * (partition + 1) / partitions;
        usize saved = read_usize(cache.offsets, partition * size_of(usize));
        bool hit = saved != 0;
        DBuffer object = DBuffer{ data = null, length = 0, capacity = 0, ok = true };
        bool owned = false;
        usize records = 0;
        if hit {
            if saved == source_partition_evicted_offset() {
                ok = module_cache_read_hit(cache_prefix, partition, cache);
                if ok {
                    saved = read_usize(cache.offsets,
                        partition * size_of(usize));
                }
            }
            if !ok { break; }
            usize bytes = native_read_u32(cache.saved, saved - 1);
            object = DBuffer{
                data = cache.saved.data + saved + 3,
                length = bytes, capacity = bytes, ok = true
            };
        } else {
            usize selection_started = process.monotonic_milliseconds();
            DBuffer preview = DBuffer{ data = null, length = 0, capacity = 0, ok = true };
            usize selected_bytes = 0;
            ok = coff_source_partition_subset(context, objects, first, end,
                preview, records, selected_bytes, false);
            if ok && records != 0 {
                DBuffer subset = d_buffer_create(selected_bytes + 1);
                usize copied_records = 0;
                usize copied_bytes = 0;
                ok = subset.ok && coff_source_partition_subset(
                    context, objects, first, end, subset, copied_records,
                    copied_bytes, true
                ) && copied_records == records && copied_bytes == selected_bytes;
                if ok {
                    usize exports = 0;
                    usize relocations = 0;
                    timings.coff_partition_selection_ms =
                        timings.coff_partition_selection_ms +
                        process.monotonic_milliseconds() - selection_started;
                    usize object_started = process.monotonic_milliseconds();
                    object = native_build_coff_object_prepared(
                        context, subset, exports, relocations, true, true,
                        stable_hashes, stable_offsets
                    );
                    owned = true;
                    ok = object.ok;
                    timings.coff_partition_object_ms =
                        timings.coff_partition_object_ms +
                        process.monotonic_milliseconds() - object_started;
                } else {
                    timings.coff_partition_selection_ms =
                        timings.coff_partition_selection_ms +
                        process.monotonic_milliseconds() - selection_started;
                }
                d_buffer_destroy(subset);
            } else {
                timings.coff_partition_selection_ms =
                    timings.coff_partition_selection_ms +
                    process.monotonic_milliseconds() - selection_started;
            }
        }
        if ok && object.length != 0 {
            DBuffer digest = d_buffer_create(65);
            usize digest_started = process.monotonic_milliseconds();
            module_cache_digest(object.data, object.length, digest);
            timings.coff_partition_digest_ms =
                timings.coff_partition_digest_ms +
                process.monotonic_milliseconds() - digest_started;
            DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 40);
            d_put(object_path, prefix); d_put(object_path, ".part.");
            d_put_usize(object_path, partition); d_put(object_path, ".obj");
            ok = object_path.ok && digest.ok &&
                d_buffer_text(object_path) != linked_output;
            if ok {
                usize file_started = process.monotonic_milliseconds();
                status written = file.write_bytes(
                    d_buffer_text(object_path), object.data, object.length
                );
                timings.coff_partition_file_ms =
                    timings.coff_partition_file_ms +
                    process.monotonic_milliseconds() - file_started;
                ok = written.ok;
                if ok {
                    usize bundle_started = process.monotonic_milliseconds();
                    ok = coff_link_bundle_reserve(bundle, object.length + 4);
                    if ok {
                        pe32_put_u32(bundle, object.length);
                        d_put_raw(bundle, object.data, object.length);
                        ok = bundle.ok;
                    }
                    timings.coff_partition_bundle_ms =
                        timings.coff_partition_bundle_ms +
                        process.monotonic_milliseconds() - bundle_started;
                }
            }
            if ok {
                if !hit {
                    usize cache_started = process.monotonic_milliseconds();
                    bool stored = module_cache_store(
                        cache_prefix, partition, cache, object, digest
                    );
                    timings.coff_partition_cache_ms =
                        timings.coff_partition_cache_ms +
                        process.monotonic_milliseconds() - cache_started;
                    if !stored {
                        timings.object_cache_publish_failures =
                            timings.object_cache_publish_failures + 1;
                    }
                }
            }
            if ok {
                if emitted != 0 { d_put(manifest, ",\n"); }
                d_put(manifest, "{\"source_first\":"); d_put_usize(manifest, first);
                d_put(manifest, ",\"source_end\":"); d_put_usize(manifest, end);
                d_put(manifest, ",\"object\":");
                cli_json_text(manifest, d_buffer_text(object_path));
                d_put(manifest, ",\"sha256\":");
                cli_json_text(manifest, d_buffer_text(digest));
                d_put(manifest, ",\"cache_hit\":");
                native_put_bool(manifest, hit);
                d_put(manifest, ",\"functions\":");
                d_put_usize(manifest, records); d_put(manifest, "}");
                emitted = emitted + 1;
                ok = manifest.ok;
            }
            d_buffer_destroy(object_path); d_buffer_destroy(digest);
        }
        if owned { d_buffer_destroy(object); }
        else if hit { cache.saved.length = 0; }
        partition = partition + 1;
    }
    d_put(manifest, "\n]}\n");
    if ok && emitted != 0 && manifest.ok {
        usize link_started = process.monotonic_milliseconds();
        failed = coff_link_bundle_with_entry(bundle, cache.entry, linked_output);
        timings.coff_partition_link_ms =
            process.monotonic_milliseconds() - link_started;
        if failed.ok {
            failed = file.write_text(d_buffer_text(manifest_path),
                d_buffer_text(manifest));
        }
        if failed.ok && timings.object_cache_publish_failures == 0 &&
            text.byte_length(project_key) == 64 &&
            !module_cache_project_publish(
                cache_prefix, project_key, cache, partitions
            ) {
            timings.object_cache_publish_failures =
                timings.object_cache_publish_failures + 1;
        }
    } else { io.error("error[OPENC-SOURCE-PARTITION-CACHE]: emission failed\n"); }
    if !borrowed_identity {
        if stable_offsets != null { memory.free(stable_offsets); }
        if stable_hashes.data != null { d_buffer_destroy(stable_hashes); }
    }
    d_buffer_destroy(manifest); d_buffer_destroy(bundle);
    d_buffer_destroy(manifest_path);
    timings.coff_partition_total_ms =
        process.monotonic_milliseconds() - profile_started;
    return failed;
}
