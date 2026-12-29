import system.file;
import system.io;
import system.memory;
import system.path;
import system.text;

bool sh39_links_remote(text href) {
    usize start = 0; while start < text.byte_length(href) && is_space(byte_at_or_zero(href, start)) { start = start + 1; }
    if byte_at_or_zero(href, start) == 60 { start = start + 1; }
    return starts_with_ascii(href, start, "http:") || starts_with_ascii(href, start, "https:") || starts_with_ascii(href, start, "mailto:");
}

unsafe usize sh39_links_attributes(text filename) {
    usize library; status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return 4294967295; }
    scope sh28_platform_library_close(library);
    usize address; status found = sh28_platform_symbol(library, "GetFileAttributesW", out address);
    if !found.ok { return 4294967295; }
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return 4294967295; }
    scope memory.free(wide);
    usize[1] arguments = {sh28_platform_word(wide)};
    return sh28_platform_call(address, reinterpret(ptr byte, &arguments), 1) & 4294967295;
}

unsafe bool sh39_links_decode(text value, ref DBuffer output) {
    usize index = 0;
    while index < text.byte_length(value) {
        u8 octet = byte_at_or_zero(value, index);
        if octet == 37 {
            if index + 2 >= text.byte_length(value) || !is_hex_digit(byte_at_or_zero(value, index + 1)) || !is_hex_digit(byte_at_or_zero(value, index + 2)) { return false; }
            octet = cast(u8, hex_value(byte_at_or_zero(value, index + 1)) * 16 + hex_value(byte_at_or_zero(value, index + 2))); index = index + 2;
        }
        if octet < 32 || octet == 92 || octet == 58 { return false; }
        d_put_byte(output, octet); index = index + 1;
    }
    return output.ok;
}

unsafe bool sh39_links_resolve(text origin, text target, ref DBuffer output) {
    text combined = origin;
    if target != "" { combined = sh39_reference_path(path.directory(origin), target); }
    if starts_with_ascii(target, 0, "/") { return false; }
    usize length = text.byte_length(combined); ptr byte data = memory.alloc((length + 2) * record_stride());
    PackedBuffer segments = PackedBuffer{length = 0, capacity = length + 2}; usize start = 0; usize index = 0; bool ok = true;
    while index <= length {
        if index == length || byte_at_or_zero(combined, index) == 47 {
            usize count = index - start;
            if count > 0 && !span_equals_ascii(combined, start, count, ".") {
                if span_equals_ascii(combined, start, count, "..") {
                    if segments.length > 0 && !span_equals_ascii(combined, read_record_field(data, segments.length - 1, 0), read_record_field(data, segments.length - 1, 1), "..") { segments.length = segments.length - 1; }
                    else if segments.length == 0 { project_record_source(data, segments, TextSpan{start = start, length = count}); }
                    else { ok = false; }
                } else { project_record_source(data, segments, TextSpan{start = start, length = count}); }
            }
            start = index + 1;
        }
        index = index + 1;
    }
    index = 0;
    while ok && index < segments.length {
        if index != 0 { d_put(output, "/"); }
        d_put_slice(output, combined, read_record_field(data, index, 0), read_record_field(data, index, 1)); index = index + 1;
    }
    memory.free(data); return ok && output.ok;
}

unsafe bool sh39_links_anchor(text source, text expected) {
    Sh39ReferenceStrings seen = sh39_strings_create(); NativeCursor cursor = NativeCursor{value = 0}; bool fenced = false; bool found = false;
    while cursor.value < text.byte_length(source) {
        TextSpan line = native_next_line(source, cursor); usize start = line.start; usize end = start + line.length;
        while start < end && (byte_at_or_zero(source, start) == 32 || byte_at_or_zero(source, start) == 9) { start = start + 1; }
        if starts_with_ascii(source, start, "```") || starts_with_ascii(source, start, "~~~") { fenced = !fenced; continue; }
        if fenced { continue; }
        usize attribute = start;
        while attribute + 4 < end {
            usize prefix = 0;
            if starts_with_ascii(source, attribute, "id=\"") || starts_with_ascii(source, attribute, "id='") { prefix = 4; }
            if starts_with_ascii(source, attribute, "name=\"") || starts_with_ascii(source, attribute, "name='") { prefix = 6; }
            if prefix > 0 {
                u8 quote = byte_at_or_zero(source, attribute + prefix - 1); usize close = attribute + prefix;
                while close < end && byte_at_or_zero(source, close) != quote { close = close + 1; }
                if close < end && span_equals_ascii(source, attribute + prefix, close - attribute - prefix, expected) { found = true; }
            }
            attribute = attribute + 1;
        }
        usize first = start; while start < end && byte_at_or_zero(source, start) == 35 { start = start + 1; }
        if start > first && start - first <= 6 && is_space(byte_at_or_zero(source, start)) {
            while start < end && is_space(byte_at_or_zero(source, start)) { start = start + 1; }
            while end > start && (is_space(byte_at_or_zero(source, end - 1)) || byte_at_or_zero(source, end - 1) == 35) { end = end - 1; }
            DBuffer title = d_buffer_create(end - start + 1); d_put_slice(title, source, start, end - start);
            DBuffer slug = d_buffer_create(title.length + 32); sh39_topics_slug(d_buffer_text(title), slug);
            usize seen_index = 0;
            while seen_index < seen.records.length && sh39_strings_get(seen, seen_index) != d_buffer_text(slug) { seen_index = seen_index + 1; }
            if seen_index == seen.records.length { sh39_strings_add(seen, d_buffer_text(slug)); }
            usize count = read_record_field(seen.data, seen_index, 2); write_record_field(seen.data, seen_index, 2, count + 1);
            if count > 0 { d_put(slug, "-"); d_put_usize(slug, count); }
            if d_buffer_text(slug) == expected { found = true; }
            d_buffer_destroy(slug); d_buffer_destroy(title);
        }
    }
    sh39_strings_destroy(seen); return found;
}

unsafe bool sh39_links_external_anchor(text filename, text anchor) {
    ptr byte data; usize length;
    status read = file.read_bytes_raw(filename, out data, out length);
    if !read.ok { return false; }
    scope memory.free(data);
    if length > 4194304 { return false; }
    DBuffer input = DBuffer{data = data, length = length, capacity = length, ok = true};
    DBuffer normalized = d_buffer_create(length + 1);
    bool ok = sh39_ref_normalize(input, normalized) && sh39_links_anchor(d_buffer_text(normalized), anchor);
    d_buffer_destroy(normalized); return ok;
}

unsafe bool sh39_links_target(text root, text origin, text href, ref Sh39ReferenceBuild build) {
    if sh39_links_remote(href) { return true; }
    DBuffer decoded = d_buffer_create(text.byte_length(href) + 1);
    usize first = 0; usize end = text.byte_length(href);
    if byte_at_or_zero(href, first) == 60 && end > 1 && byte_at_or_zero(href, end - 1) == 62 { first = 1; end = end - 1; }
    DBuffer raw = d_buffer_create(end - first + 1); d_put_slice(raw, href, first, end - first);
    bool ok = sh39_links_decode(d_buffer_text(raw), decoded); d_buffer_destroy(raw);
    usize hash = 0; while hash < decoded.length && *(decoded.data + hash) != cast(byte, 35) { hash = hash + 1; }
    text target = text.from_utf8(decoded.data, hash); text anchor = "";
    if hash < decoded.length { anchor = text.from_utf8(decoded.data + hash + 1, decoded.length - hash - 1); }
    DBuffer resolved = d_buffer_create(8192); ok = ok && sh39_links_resolve(origin, target, resolved);
    text filename = sh39_reference_path(root, d_buffer_text(resolved)); usize attributes = 4294967295;
    if ok { attributes = sh39_links_attributes(filename); ok = attributes != 4294967295 && (attributes & 1024) == 0; }
    if ok && (attributes & 16) != 0 && anchor != "" {
        d_put(resolved, "/README.md"); filename = sh39_reference_path(root, d_buffer_text(resolved)); attributes = sh39_links_attributes(filename);
        ok = attributes != 4294967295 && (attributes & 1024) == 0 && (attributes & 16) == 0;
    }
    if ok && anchor != "" && cli_release_has_suffix(d_buffer_text(resolved), ".md") {
        text markdown = "";
        if starts_with_ascii(d_buffer_text(resolved), 0, "../") {
            ok = sh39_links_external_anchor(filename, anchor);
        } else { markdown = sh39_topics_read(root, d_buffer_text(resolved), build); ok = build.ok && sh39_links_anchor(markdown, anchor); }
    }
    if !ok { io.error("reference: broken/unsafe local link "); io.error(origin); io.error(" -> "); io.error(href); io.error("\n"); }
    d_buffer_destroy(decoded); d_buffer_destroy(resolved); return ok;
}

unsafe void sh39_topics_links(text root, ref Sh39ReferenceBuild build) {
    Sh39ReferenceStrings seen = sh39_strings_create(); DBuffer records = d_buffer_create(4194304); usize emitted = 0; usize topic_index = 0;
    d_put(records, "{\"schema\": \"openc.sh29.links.v1\", \"remote_urls\": \"retained; not network-checked\", \"local_links\": [");
    while build.ok && topic_index < build.topic_count {
        ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + topic_index * size_of(Sh39ReferenceTopic)));
        usize previous = seen.records.length; sh39_strings_add(seen, topic.origin);
        if previous != seen.records.length && cli_release_has_suffix(topic.origin, ".md") {
            text source = sh39_topics_read(root, topic.origin, build); NativeCursor cursor = NativeCursor{value = 0}; bool fenced = false;
            while build.ok && cursor.value < text.byte_length(source) {
                TextSpan line = native_next_line(source, cursor); usize position = line.start; usize end = position + line.length;
                while position < end && is_space(byte_at_or_zero(source, position)) { position = position + 1; }
                if starts_with_ascii(source, position, "```") || starts_with_ascii(source, position, "~~~") { fenced = !fenced; continue; }
                if fenced { continue; }
                while position + 2 < end {
                    if starts_with_ascii(source, position, "](") {
                        usize start = position + 2; usize close = start; while close < end && byte_at_or_zero(source, close) != 41 { close = close + 1; }
                        if close < end {
                            DBuffer href = d_buffer_create(close - start + 1); d_put_slice(href, source, start, close - start);
                            bool remote = sh39_links_remote(d_buffer_text(href));
                            build.ok = sh39_links_target(root, topic.origin, d_buffer_text(href), build);
                            if !remote {
                                if emitted != 0 { d_put(records, ", "); }
                                d_put(records, "{\"source\": "); sh39_json_text(records, topic.origin); d_put(records, ", \"target\": "); sh39_json_text(records, d_buffer_text(href)); d_put(records, "}"); emitted = emitted + 1;
                            }
                            d_buffer_destroy(href); position = close;
                        }
                    }
                    position = position + 1;
                }
            }
        }
        topic_index = topic_index + 1;
    }
    d_put(records, "]}\n"); sh39_topics_metadata(build, "links", records); d_buffer_destroy(records); sh39_strings_destroy(seen);
}

unsafe text sh39_topics_link(ref Sh39ReferenceBuild build, text origin, text href) {
    if sh39_links_remote(href) { return ""; }
    DBuffer decoded = d_buffer_create(text.byte_length(href) + 1);
    DBuffer raw = d_buffer_create(text.byte_length(href) + 1); usize first = 0; usize last = text.byte_length(href);
    while first < last && is_space(byte_at_or_zero(href, first)) { first = first + 1; }
    while last > first && is_space(byte_at_or_zero(href, last - 1)) { last = last - 1; }
    if last > first + 1 && byte_at_or_zero(href, first) == 60 && byte_at_or_zero(href, last - 1) == 62 { first = first + 1; last = last - 1; }
    d_put_slice(raw, href, first, last - first);
    bool decoded_ok = sh39_links_decode(d_buffer_text(raw), decoded); d_buffer_destroy(raw);
    if !decoded_ok { d_buffer_destroy(decoded); return ""; }
    usize split = 0; while split < decoded.length && *(decoded.data + split) != cast(byte, 35) { split = split + 1; }
    text anchor = ""; if split < decoded.length { anchor = text.from_utf8(decoded.data + split + 1, decoded.length - split - 1); }
    usize index = 0; text result = "";
    while index < build.alias_count {
        ref Sh39ReferenceAlias alias = *(reinterpret(ptr Sh39ReferenceAlias, build.aliases + index * size_of(Sh39ReferenceAlias)));
        if anchor != "" && alias.id == anchor { result = alias.id; break; } index = index + 1;
    }
    DBuffer resolved = d_buffer_create(8192);
    if result == "" && sh39_links_resolve(origin, text.from_utf8(decoded.data, split), resolved) {
        index = 0; text fallback = "";
        while index < build.topic_count {
            ref Sh39ReferenceTopic topic = *(reinterpret(ptr Sh39ReferenceTopic, build.topics + index * size_of(Sh39ReferenceTopic)));
            if topic.origin == d_buffer_text(resolved) {
                if fallback == "" { fallback = topic.id; }
                if anchor == "" || topic.anchor == anchor || sh39_links_anchor(topic.body, anchor) { result = topic.id; break; }
            }
            index = index + 1;
        }
        if result == "" { result = fallback; }
    }
    d_buffer_destroy(decoded); d_buffer_destroy(resolved); return result;
}
