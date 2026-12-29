import system.file;
import system.io;
import system.memory;
import system.text;

// A self-host compiler module currently produces an 8.75 MiB COFF object.
// Keep the authenticated saved-object bundle bounded while admitting that
// measured object; later source-level partitioning must avoid giant units.
usize coff_link_bundle_limit() { return 16777216; }

unsafe DBuffer coff_io_path(text value) {
    usize length = text.byte_length(value);
    DBuffer output = d_buffer_create(length + 1);
    if length < 240 || starts_with_ascii(value, 0, "\\\\?\\") ||
        starts_with_ascii(value, 0, "\\\\.\\") {
        d_put(output, value); return output;
    }
    d_buffer_destroy(output);
    output = d_buffer_create(131088);
    output.ok = false;
    if length > 131000 { return output; }
    usize index = 0;
    while index < length {
        if byte_at_or_zero(value, index) == 0 { return output; }
        index = index + 1;
    }
    usize library;
    status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return output; }
    scope sh28_platform_library_close(library);
    usize procedure;
    status found = sh28_platform_symbol(library, "GetFullPathNameW", out procedure);
    if !found.ok { return output; }
    ptr byte wide = sh28_platform_utf16(value);
    ptr byte full = memory.alloc(65536);
    if wide == null || full == null { memory.free(wide); memory.free(full); return output; }
    scope memory.free(wide); scope memory.free(full);
    usize[4] arguments = {sh28_platform_word(wide), 32768, sh28_platform_word(full), 0};
    usize units = sh28_platform_call(procedure, reinterpret(ptr byte, &arguments), 4);
    if units == 0 || units >= 32760 { return output; }
    Sh28Bytes decoded = sh28_bytes(units * 4 + 1);
    sh28_from_wide(decoded, full, units);
    if !decoded.ok { sh28_free(decoded); return output; }
    index = 0;
    while index < decoded.length {
        if cast(u8, *(decoded.data + index)) == 47 { *(decoded.data + index) = cast(byte, 92); }
        index = index + 1;
    }
    text absolute = sh28_view(decoded);
    output.ok = output.data != null;
    if starts_with_ascii(absolute, 0, "\\\\") {
        d_put(output, "\\\\?\\UNC\\");
        d_put(output, cli_remove_prefix(absolute, "\\\\"));
    } else if byte_at_or_zero(absolute, 1) == 58 && byte_at_or_zero(absolute, 2) == 92 {
        d_put(output, "\\\\?\\"); d_put(output, absolute);
    } else { output.ok = false; }
    sh28_free(decoded);
    return output;
}

unsafe status coff_write_bytes(text filename, ptr const byte data, usize length) {
    DBuffer path = coff_io_path(filename);
    status result = status{code = 1};
    if path.ok { result = file.write_bytes(d_buffer_text(path), data, length); }
    d_buffer_destroy(path); return result;
}

unsafe status coff_write_text(text filename, text value) {
    DBuffer path = coff_io_path(filename);
    status result = status{code = 1};
    if path.ok { result = file.write_text(d_buffer_text(path), value); }
    d_buffer_destroy(path); return result;
}

unsafe status coff_read_bounded(text filename, usize limit, out ptr byte data, out usize length) {
    data = null; length = 0;
    DBuffer path = coff_io_path(filename);
    status result = status{code = 1};
    if path.ok {
        ptr byte loaded_data; usize loaded_length;
        status loaded = cli_coff_read_bounded_object(d_buffer_text(path), limit, out loaded_data, out loaded_length);
        result = loaded;
        if loaded.ok { data = loaded_data; length = loaded_length; }
    }
    d_buffer_destroy(path); return result;
}

unsafe bool coff_module_object_path(
    ref IrContext context,
    usize module_index,
    text prefix,
    ref DBuffer output
) {
    text module_name = interface_module_name(
        context.project_source, context.module_data, module_index
    );
    return coff_module_object_path_for_name(module_name, prefix, output);
}

unsafe bool coff_module_object_path_for_name(
    text module_name,
    text prefix,
    ref DBuffer output
) {
    DBuffer name_bytes = d_buffer_create(text.byte_length(module_name) + 1);
    d_put(name_bytes, module_name);
    DBuffer name_hash = d_buffer_create(65);
    if name_bytes.ok {
        winmd_sha256_hex(name_bytes.data, name_bytes.length, name_hash);
    }
    d_put(output, prefix);
    d_put(output, ".");
    d_put(output, d_buffer_text(name_hash));
    d_put(output, ".obj");
    bool ok = name_bytes.ok && name_hash.ok && output.ok;
    d_buffer_destroy(name_hash);
    d_buffer_destroy(name_bytes);
    return ok;
}

unsafe bool coff_module_names_valid(
    ref IrContext context,
    ptr byte order
) {
    usize ordinal = 0;
    while ordinal < context.modules.length {
        usize module_index = read_usize(order, ordinal * size_of(usize));
        text name = interface_module_name(
            context.project_source, context.module_data, module_index
        );
        if text.byte_length(name) == 0 || text.byte_length(name) > 1024 {
            return false;
        }
        if ordinal != 0 {
            usize previous = read_usize(
                order, (ordinal - 1) * size_of(usize)
            );
            text previous_name = interface_module_name(
                context.project_source, context.module_data, previous
            );
            if name == previous_name { return false; }
        }
        ordinal = ordinal + 1;
    }
    return true;
}

unsafe bool coff_module_subset(
    ref IrContext context,
    ref DBuffer objects,
    usize module_index,
    ref DBuffer subset,
    ref usize records,
    ref usize selected_bytes,
    bool copy_bytes
) {
    usize cursor = 0;
    usize selected = 0;
    usize bytes = 0;
    while cursor < objects.length {
        if objects.length - cursor < 24 { return false; }
        usize symbol = native_read_u32(objects, cursor);
        usize code = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        if symbol >= context.symbols.length || relocations > 65535 {
            return false;
        }
        usize record_size = 24 + code + unwind +
            relocations * 8 + constants;
        if record_size > objects.length - cursor { return false; }
        if read_record_field(context.detail_data, symbol, 0) ==
            module_index {
            if copy_bytes {
                native_copy_range(subset, objects, cursor, record_size);
            }
            selected = selected + 1;
            bytes = bytes + record_size;
        }
        cursor = cursor + record_size;
    }
    records = selected;
    selected_bytes = bytes;
    return cursor == objects.length && subset.ok;
}

// A module that owns the complete stream can borrow it while the COFF writer
// reads it. Other selections own an exact-sized copy. The caller releases
// only owned selections; neither path changes the input record bytes.
unsafe DBuffer coff_module_select(
    ref IrContext context, ref DBuffer objects, usize module_index,
    ref usize records, ref usize selected_bytes, ref bool owned
) {
    DBuffer selected = DBuffer{data = null, length = 0, capacity = 0, ok = true};
    owned = false;
    usize count = 0;
    usize bytes = 0;
    if !objects.ok || !coff_module_subset(context, objects, module_index,
            selected, count, bytes, false) {
        selected.ok = false;
        return selected;
    }
    records = count;
    selected_bytes = bytes;
    if count == 0 { return selected; }
    if bytes == objects.length {
        selected.data = ir_pointer_alias(objects.data);
        selected.length = objects.length;
        selected.capacity = objects.length;
        return selected;
    }
    selected = d_buffer_create(bytes + 1);
    owned = true;
    usize copied_records = 0;
    usize copied_bytes = 0;
    if !coff_module_subset(context, objects, module_index, selected,
            copied_records, copied_bytes, true) || copied_records != count ||
            copied_bytes != bytes { selected.ok = false; }
    return selected;
}

// Keep language-module visibility intact while proving a finer native-object
// boundary. Symbol records carry their defining source record independently
// of the module number, so contiguous source groups preserve function order.
unsafe bool coff_source_partition_subset(
    ref IrContext context, ref DBuffer objects,
    usize source_first, usize source_end,
    ref DBuffer subset, ref usize records, ref usize selected_bytes,
    bool copy_bytes
) {
    usize cursor = 0;
    usize selected = 0;
    usize bytes = 0;
    while cursor < objects.length {
        if objects.length - cursor < 24 { return false; }
        usize symbol = native_read_u32(objects, cursor);
        usize code = native_read_u32(objects, cursor + 8);
        usize unwind = native_read_u32(objects, cursor + 12);
        usize relocations = native_read_u32(objects, cursor + 16);
        usize constants = native_read_u32(objects, cursor + 20);
        if symbol >= context.symbols.length || relocations > 65535 { return false; }
        usize record_size = 24 + code + unwind + relocations * 8 + constants;
        if record_size > objects.length - cursor { return false; }
        usize source_record = read_record_field(context.symbol_data, symbol, 1);
        if source_record >= source_first && source_record < source_end {
            if copy_bytes { native_copy_range(subset, objects, cursor, record_size); }
            selected = selected + 1;
            bytes = bytes + record_size;
        }
        cursor = cursor + record_size;
    }
    records = selected;
    selected_bytes = bytes;
    return cursor == objects.length && subset.ok;
}

// Keep the opt-in in-memory link bundle bounded without reserving 8 MiB for
// every small project. The old bundle remains intact if allocation fails.
unsafe bool coff_link_bundle_reserve(
    ref DBuffer bundle,
    usize addition
) {
    usize limit = coff_link_bundle_limit();
    if !bundle.ok || addition > limit ||
        bundle.length > limit - addition { return false; }
    usize needed = bundle.length + addition;
    if needed <= bundle.capacity { return true; }
    usize capacity = bundle.capacity;
    if capacity == 0 { capacity = 1024; }
    while capacity < needed {
        if capacity > limit / 2 { capacity = limit; }
        else { capacity = capacity * 2; }
    }
    DBuffer grown = d_buffer_create(capacity);
    if grown.data == null { return false; }
    d_put_raw(grown, bundle.data, bundle.length);
    if !grown.ok {
        d_buffer_destroy(grown);
        return false;
    }
    d_buffer_destroy(bundle);
    bundle = grown;
    return true;
}

// Compiler-private native runtime hook. Older bootstrap compilers emit this
// fail-closed body; the next native generation owns the bounded reader.
unsafe status cli_coff_read_bounded_object(
    text object_path,
    usize max_bytes,
    out ptr byte data,
    out usize length
) {
    return status{ code = 1 };
}

// Read back and authenticate the published COFF bytes before native link.
// This is deliberately file-backed even on the first build so the linker
// never relies on an unpublished writer buffer as its input.
unsafe bool coff_link_append_published_object(
    ref DBuffer bundle,
    text object_path,
    text expected_hash,
    usize expected_length
) {
    // Use the same optional SHA-256 acceleration as cache hits. The shared
    // digest helper falls back to OpenC when the system API is unavailable.
    return coff_link_append_published_object_mode(
        bundle, object_path, expected_hash, expected_length, true
    );
}

unsafe bool coff_link_append_published_object_mode(
    ref DBuffer bundle, text object_path, text expected_hash,
    usize expected_length, bool accelerate_hash
) {
    ptr byte saved_data;
    usize saved_length;
    usize saved_limit = coff_link_bundle_limit() - 4;
    if bundle.length > saved_limit { return false; }
    usize remaining = saved_limit - bundle.length;
    status loaded = coff_read_bounded(
        object_path, remaining, out saved_data, out saved_length
    );
    if !loaded.ok { return false; }
    bool ok = saved_data != null &&
        (expected_length == 0 || saved_length == expected_length) &&
        saved_length <= saved_limit;
    DBuffer saved_hash = d_buffer_create(65);
    if ok {
        if accelerate_hash { module_cache_digest(saved_data, saved_length, saved_hash); }
        else { winmd_sha256_hex(saved_data, saved_length, saved_hash); }
        ok = saved_hash.ok &&
            d_buffer_text(saved_hash) == expected_hash;
    }
    if ok { ok = coff_link_bundle_reserve(bundle, saved_length + 4); }
    if ok {
        pe32_put_u32(bundle, saved_length);
        d_put_raw(bundle, saved_data, saved_length);
        ok = bundle.ok;
    }
    memory.free(saved_data);
    d_buffer_destroy(saved_hash);
    return ok;
}

unsafe bool coff_write_one_module(
    ref IrContext context,
    ref DBuffer objects,
    usize module_index,
    text prefix,
    ref DBuffer manifest,
    bool first_entry,
    ref bool wrote_entry,
    ref DBuffer bundle,
    text linked_output_path
) {
    wrote_entry = false;
    text module_name = interface_module_name(
        context.project_source, context.module_data, module_index
    );
    DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 80);
    bool path_ok = coff_module_object_path(
        context, module_index, prefix, object_path
    );
    if d_buffer_text(object_path) == linked_output_path &&
        text.byte_length(linked_output_path) != 0 { path_ok = false; }
    usize records = 0;
    usize selected_bytes = 0;
    bool subset_owned = false;
    DBuffer subset = DBuffer{data = null, length = 0, capacity = 0, ok = false};
    if path_ok {
        subset = coff_module_select(context, objects, module_index,
            records, selected_bytes, subset_owned);
    }
    bool ok = path_ok && subset.ok;
    if !ok && text.byte_length(linked_output_path) != 0 {
        io.error("error[OPENC-COFF-LINK-SUBSET]: module selection failed\n");
    }
    if ok && records != 0 {
        usize exports = 0;
        usize relocations = 0;
        DBuffer object = native_build_coff_object(
            context, subset, exports, relocations, true, true
        );
        // The COFF writer owns its complete result. The source selection is
        // no longer borrowed; release it before hashing/writing/readback.
        if subset_owned { d_buffer_destroy(subset); }
        subset = DBuffer{data = null, length = 0, capacity = 0, ok = true};
        subset_owned = false;
        ok = object.ok;
        if !ok && text.byte_length(linked_output_path) != 0 {
            io.error("error[OPENC-COFF-LINK-COFF]: object writer failed\n");
        }
        DBuffer object_hash = d_buffer_create(65);
        if ok {
            winmd_sha256_hex(object.data, object.length, object_hash);
            status written = coff_write_bytes(
                d_buffer_text(object_path), object.data, object.length
            );
            ok = written.ok && object_hash.ok;
            if !ok && text.byte_length(linked_output_path) != 0 {
                io.error("error[OPENC-COFF-LINK-FILE]: object write failed\n");
            }
        }
        usize object_length = object.length;
        d_buffer_destroy(object);
        object = DBuffer{data = null, length = 0, capacity = 0, ok = true};
        if ok && text.byte_length(linked_output_path) != 0 {
            ok = coff_link_append_published_object(
                bundle, d_buffer_text(object_path),
                d_buffer_text(object_hash), object_length
            );
            if !ok {
                io.error("error[OPENC-COFF-LINK-READBACK]: saved object rejected\n");
            }
        }
        if ok {
            if !first_entry { d_put(manifest, ",\n"); }
            d_put(manifest, "    {\"module\": ");
            cli_json_text(manifest, module_name);
            d_put(manifest, ", \"object\": ");
            cli_json_text(manifest, d_buffer_text(object_path));
            d_put(manifest, ", \"sha256\": ");
            cli_json_text(manifest, d_buffer_text(object_hash));
            d_put(manifest, ", \"functions\": ");
            d_put_usize(manifest, records);
            d_put(manifest, "}");
            ok = manifest.ok;
            wrote_entry = ok;
        }
        d_buffer_destroy(object_hash);
        d_buffer_destroy(object);
    }
    if subset_owned { d_buffer_destroy(subset); }
    d_buffer_destroy(object_path);
    if !ok && text.byte_length(linked_output_path) != 0 {
        io.error("error[OPENC-COFF-LINK-OBJECT]: module object emission failed\n");
    }
    return ok;
}

unsafe status coff_module_emit_manifest(
    ref IrContext context,
    ref DBuffer objects,
    text prefix,
    ptr byte order,
    text manifest_path,
    text linked_output_path
) {
    status failed = status{ code = 1 };
    DBuffer manifest = d_buffer_create(
        context.modules.length * (text.byte_length(prefix) + 8192) + 4096
    );
    d_put(manifest, "{\n  \"schema\": \"openc.module_coff_set.v1\",\n");
    d_put(manifest, "  \"status\": \"COMPLETE\",\n");
    d_put(manifest, "  \"target\": \"windows-x86_64-llp64\",\n");
    d_put(manifest, "  \"modules\": [\n");
    DBuffer bundle = DBuffer{
        data = null, length = 0, capacity = 0, ok = true
    };
    if text.byte_length(linked_output_path) != 0 {
        bundle = d_buffer_create(1024);
    }
    usize ordinal = 0;
    usize emitted = 0;
    bool ok = true;
    while ordinal < context.modules.length && ok {
        usize module_index = read_usize(
            order, ordinal * size_of(usize)
        );
        bool wrote_entry = false;
        ok = coff_write_one_module(
            context, objects, module_index, prefix,
            manifest, emitted == 0, wrote_entry,
            bundle, linked_output_path
        );
        if wrote_entry { emitted = emitted + 1; }
        ordinal = ordinal + 1;
    }
    d_put(manifest, "\n  ]\n}\n");
    if ok && text.byte_length(linked_output_path) != 0 {
        status linked = coff_link_module_bundle(
            context, objects, bundle, linked_output_path
        );
        ok = linked.ok;
    }
    if ok && manifest.ok {
        failed = coff_write_text(
            manifest_path, d_buffer_text(manifest)
        );
    }
    d_buffer_destroy(manifest);
    if bundle.data != null { d_buffer_destroy(bundle); }
    if !ok { io.error("error[OPENC-MODULE-COFF]: emission failed\n"); }
    return failed;
}

unsafe status native_write_module_coff_set(
    ref IrContext context,
    ref DBuffer objects,
    text prefix,
    text linked_output_path
) {
    status failed = status{ code = 1 };
    if context.modules.length == 0 || context.modules.length > 64 ||
        text.byte_length(prefix) > 4096 ||
        objects.length > 67108864 ||
        (text.byte_length(linked_output_path) != 0 &&
            (objects.length > 12582912 ||
                text.byte_length(linked_output_path) > 4096)) {
        io.error("error[OPENC-MODULE-COFF-BUDGET]: module set exceeds limits\n");
        return failed;
    }
    ptr byte order = memory.alloc(
        (context.modules.length + 1) * size_of(usize)
    );
    scope memory.free(order);
    PackedBuffer modules = context.modules;
    interface_sorted_modules(
        context.project_source, context.module_data,
        modules, order
    );
    if !coff_module_names_valid(context, order) {
        io.error("error[OPENC-MODULE-COFF-NAME]: invalid or duplicate module name\n");
        return failed;
    }
    DBuffer manifest_path = d_buffer_create(text.byte_length(prefix) + 20);
    d_put(manifest_path, prefix);
    d_put(manifest_path, ".modules.json");
    if d_buffer_text(manifest_path) == linked_output_path &&
        text.byte_length(linked_output_path) != 0 {
        io.error("error[OPENC-COFF-LINK-PATH]: linked output collides with manifest\n");
        d_buffer_destroy(manifest_path);
        return failed;
    }
    status invalidated = status{ code = 1 };
    if manifest_path.ok {
        invalidated = coff_write_text(
            d_buffer_text(manifest_path),
            "{\"schema\":\"openc.module_coff_set.v1\",\"status\":\"INCOMPLETE\"}\n"
        );
    }
    if invalidated.ok {
        failed = coff_module_emit_manifest(
            context, objects, prefix, order,
            d_buffer_text(manifest_path), linked_output_path
        );
    } else {
        io.error("error[OPENC-MODULE-COFF-MANIFEST]: could not invalidate output set\n");
    }
    d_buffer_destroy(manifest_path);
    return failed;
}

unsafe status native_write_source_partition_coff_set(
    ref IrContext context, ref DBuffer objects, text prefix,
    text linked_output_path, usize partitions
) {
    status failed = status{ code = 1 };
    usize source_count = c_project_source_count(context);
    if partitions < 2 || partitions > 32 || source_count < partitions ||
        context.modules.length == 0 || context.modules.length > 64 ||
        objects.length > 12582912 || text.byte_length(prefix) > 4096 ||
        text.byte_length(linked_output_path) == 0 ||
        text.byte_length(linked_output_path) > 4096 {
        io.error("error[OPENC-SOURCE-PARTITION-BUDGET]: source partition set exceeds limits\n");
        return failed;
    }
    DBuffer manifest_path = d_buffer_create(text.byte_length(prefix) + 20);
    d_put(manifest_path, prefix); d_put(manifest_path, ".modules.json");
    if !manifest_path.ok || d_buffer_text(manifest_path) == linked_output_path {
        d_buffer_destroy(manifest_path);
        io.error("error[OPENC-COFF-LINK-PATH]: linked output collides with manifest\n");
        return failed;
    }
    status invalidated = coff_write_text(d_buffer_text(manifest_path),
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
    usize partition = 0;
    usize emitted = 0;
    bool ok = bundle.ok && manifest.ok &&
        context.symbols.length <= 262144;
    if ok {
        stable_hashes = d_buffer_create(context.symbols.length * 64 + 64);
        stable_offsets = memory.alloc(
            (context.symbols.length + 1) * size_of(usize)
        );
        ok = stable_hashes.ok && stable_offsets != null &&
            coff_stable_prepare(context, stable_hashes, stable_offsets);
    }
    while partition < partitions && ok {
        usize first = source_count * partition / partitions;
        usize end = source_count * (partition + 1) / partitions;
        DBuffer preview = DBuffer{ data = null, length = 0, capacity = 0, ok = true };
        usize records = 0;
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
                DBuffer object = native_build_coff_object_prepared(
                    context, subset, exports, relocations, true, true,
                    stable_hashes, stable_offsets
                );
                ok = object.ok;
                if ok {
                    DBuffer object_path = d_buffer_create(text.byte_length(prefix) + 40);
                    d_put(object_path, prefix); d_put(object_path, ".part.");
                    d_put_usize(object_path, partition); d_put(object_path, ".obj");
                    DBuffer digest = d_buffer_create(65);
                    if object_path.ok && d_buffer_text(object_path) != linked_output_path {
                        module_cache_digest(object.data, object.length, digest);
                        status written = coff_write_bytes(
                            d_buffer_text(object_path), object.data, object.length
                        );
                        ok = written.ok && digest.ok &&
                            coff_link_append_published_object_mode(
                                bundle, d_buffer_text(object_path),
                                d_buffer_text(digest), object.length, true
                            );
                    } else { ok = false; }
                    if ok {
                        if emitted != 0 { d_put(manifest, ",\n"); }
                        d_put(manifest, "{\"source_first\":"); d_put_usize(manifest, first);
                        d_put(manifest, ",\"source_end\":"); d_put_usize(manifest, end);
                        d_put(manifest, ",\"object\":");
                        cli_json_text(manifest, d_buffer_text(object_path));
                        d_put(manifest, ",\"sha256\":");
                        cli_json_text(manifest, d_buffer_text(digest));
                        d_put(manifest, ",\"functions\":");
                        d_put_usize(manifest, records); d_put(manifest, "}");
                        emitted = emitted + 1;
                        ok = manifest.ok;
                    }
                    d_buffer_destroy(digest); d_buffer_destroy(object_path);
                }
                d_buffer_destroy(object);
            }
            d_buffer_destroy(subset);
        }
        partition = partition + 1;
    }
    d_put(manifest, "\n]}\n");
    if ok && emitted != 0 && manifest.ok {
        failed = coff_link_module_bundle(
            context, objects, bundle, linked_output_path
        );
        if failed.ok {
            failed = file.write_text(d_buffer_text(manifest_path),
                d_buffer_text(manifest));
        }
    } else { io.error("error[OPENC-SOURCE-PARTITION-COFF]: emission failed\n"); }
    if stable_offsets != null { memory.free(stable_offsets); }
    if stable_hashes.data != null { d_buffer_destroy(stable_hashes); }
    d_buffer_destroy(manifest); d_buffer_destroy(bundle);
    d_buffer_destroy(manifest_path);
    return failed;
}
