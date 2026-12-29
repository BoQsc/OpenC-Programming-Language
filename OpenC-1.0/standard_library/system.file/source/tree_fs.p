import system.memory;
import system.text;

bool tree_separator(u8 character) { return character == 47 || character == 92; }

bool tree_ascii_name(text value, usize start, usize end, text expected) {
    if end - start != text.byte_length(expected) { return false; }
    unsafe {
        usize cursor = start;
        while cursor < end {
            u8 character = text.byte_at_unchecked(value, cursor);
            if character >= 97 && character <= 122 { character = character - 32; }
            if character != text.byte_at_unchecked(expected, cursor - start) { return false; }
            cursor = cursor + 1;
        }
    }
    return true;
}

bool tree_component(text value, usize start, usize end) {
    if start == end { return false; }
    unsafe {
        u8 last = text.byte_at_unchecked(value, end - 1);
        if last == 46 || last == 32 { return false; }
        usize cursor = start; usize base_end = end;
        while cursor < end {
            u8 character = text.byte_at_unchecked(value, cursor);
            if character < 32 || character == 127 || character == 58 || character == 42 || character == 63 || character == 34 || character == 60 || character == 62 || character == 124 { return false; }
            if character == 46 && base_end == end { base_end = cursor; }
            cursor = cursor + 1;
        }
        usize size = base_end - start;
        if size > 0 && text.byte_at_unchecked(value, base_end - 1) == 32 { return false; }
        if tree_ascii_name(value, start, base_end, "CONIN$") || tree_ascii_name(value, start, base_end, "CONOUT$") || tree_ascii_name(value, start, base_end, "CLOCK$") { return false; }
        if size == 5 && (tree_ascii_name(value, start, start + 3, "COM") || tree_ascii_name(value, start, start + 3, "LPT")) {
            u8 lead = text.byte_at_unchecked(value, start + 3); u8 digit = text.byte_at_unchecked(value, start + 4);
            if lead == 194 && (digit == 185 || digit == 178 || digit == 179) { return false; }
        }
        if size == 3 || size == 4 {
            u8 first = text.byte_at_unchecked(value, start); u8 second = text.byte_at_unchecked(value, start + 1); u8 third = text.byte_at_unchecked(value, start + 2);
            if first >= 97 && first <= 122 { first = first - 32; }
            if second >= 97 && second <= 122 { second = second - 32; }
            if third >= 97 && third <= 122 { third = third - 32; }
            if size == 3 && ((first == 67 && second == 79 && third == 78) || (first == 80 && second == 82 && third == 78) || (first == 65 && second == 85 && third == 88) || (first == 78 && second == 85 && third == 76)) { return false; }
            if size == 4 && ((first == 67 && second == 79 && third == 77) || (first == 76 && second == 80 && third == 84)) {
                u8 digit = text.byte_at_unchecked(value, start + 3); if digit >= 48 && digit <= 57 { return false; }
            }
        }
    }
    return true;
}

bool tree_relative_valid(text value) {
    usize length = text.byte_length(value); if length == 0 || length > 16000 { return false; }
    usize start = 0; usize cursor = 0; usize components = 0;
    unsafe {
        while cursor <= length {
            bool boundary = cursor == length;
            if !boundary { boundary = tree_separator(text.byte_at_unchecked(value, cursor)); }
            if boundary {
                if !tree_component(value, start, cursor) { return false; }
                components = components + 1; if components > 64 { return false; }
                start = cursor + 1;
            }
            cursor = cursor + 1;
        }
    }
    return true;
}

status tree_attributes(text path, out u32 attributes) {
    if !transfer_path_valid(path) { return status{code = 2}; }
    memory.Bytes wide; status encoded = windows_path(path, out wide); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(wide);
    u32 found; unsafe { found = path_attributes(wide.data); }
    if found == 4294967295 { unsafe { return directory_failure(directory_error()); } }
    attributes = found; return status{code = 0};
}

status tree_directory(text path) {
    u32 attributes; status found = tree_attributes(path, out attributes); if !found.ok { return found; }
    if (attributes & 16) == 0 || (attributes & 1024) != 0 { return status{code = 2}; }
    return status{code = 0};
}

status tree_resolve(text root, text relative, bool create, out text result) {
    if !tree_relative_valid(relative) { return status{code = 2}; }
    status rooted = tree_directory(root); if !rooted.ok { return rooted; }
    text current = root; usize cursor = 0; usize start = 0; usize length = text.byte_length(relative);
    while cursor <= length {
        bool boundary = cursor == length;
        if !boundary { unsafe { boundary = tree_separator(text.byte_at_unchecked(relative, cursor)); } }
        if boundary {
            text component; status sliced = text.slice_bytes(relative, start, cursor, out component); if !sliced.ok { return sliced; }
            current = text.concat(text.concat(current, "/"), component);
            if text.byte_length(current) > 16000 { return status{code = 2}; }
            status checked = tree_directory(current);
            if !checked.ok {
                if !create || (checked.code != 1002 && checked.code != 1003) { return checked; }
                status created = create_directory(current); if !created.ok && created.code != 1183 { return created; }
                status verified = tree_directory(current); if !verified.ok { return verified; }
            }
            start = cursor + 1;
        }
        cursor = cursor + 1;
    }
    result = current; return status{code = 0};
}

export status create_directories(text root, text relative) {
    text result; status resolved = tree_resolve(root, relative, true, out result);
    if !resolved.ok { return resolved; } return status{code = 0};
}

export status temporary_directory(text parent, out text result) {
    status rooted = tree_directory(parent); if !rooted.ok { return rooted; }
    u32 identity; u64 ticks; unsafe { identity = transfer_process(); ticks = transfer_ticks(); }
    text process; status identified = text.format_u64(cast(u64, identity), out process); if !identified.ok { return identified; }
    text time; status timed = text.format_u64(ticks, out time); if !timed.ok { return timed; }
    text base = text.concat(text.concat(parent, "/.openc-dir-"), text.concat(process, text.concat("-", time)));
    usize attempt = 0;
    while attempt < 32 {
        text digits; status numbered = text.format_u64(cast(u64, attempt), out digits); if !numbered.ok { return numbered; }
        text candidate = text.concat(base, text.concat("-", digits));
        if text.byte_length(candidate) > 16000 { return status{code = 2}; }
        status created = create_directory(candidate);
        if created.ok { result = candidate; return status{code = 0}; }
        if created.code != 1183 && created.code != 1080 { return created; }
        attempt = attempt + 1;
    }
    return status{code = 1080};
}

status tree_remove_node(text path, usize depth, usize max_depth, ref usize remaining) {
    if depth > max_depth || remaining == 0 { return status{code = 2}; }
    remaining = remaining - 1;
    u32 attributes; status found = tree_attributes(path, out attributes); if !found.ok { return found; }
    if (attributes & 1024) != 0 { return status{code = 2}; }
    if (attributes & 16) != 0 {
        status emptied = tree_remove_children(path, depth, max_depth, remaining); if !emptied.ok { return emptied; }
    }
    u32 final_attributes; status verified = tree_attributes(path, out final_attributes); if !verified.ok { return verified; }
    if (final_attributes & 1024) != 0 { return status{code = 2}; }
    return remove(path);
}

status tree_remove_children(text path, usize depth, usize max_depth, ref usize remaining) {
    Directory directory; status opened = open_directory(path, out directory); if !opened.ok { return opened; }
    scope close_directory(directory);
    while true {
        DirectoryEntry entry; status next = next_entry(directory, out entry);
        if !next.ok { if next.code == 1 { return status{code = 0}; } return next; }
        if entry.is_symlink || !tree_component(entry.name, 0, text.byte_length(entry.name)) { return status{code = 2}; }
        text child = text.concat(text.concat(path, "/"), entry.name);
        status removed = tree_remove_node(child, depth + 1, max_depth, remaining); if !removed.ok { return removed; }
    }
    return status{code = 0};
}

export status remove_tree(text root, text relative, usize max_depth, usize entry_limit) {
    if max_depth > 64 || entry_limit == 0 || entry_limit > 1000000 || !tree_relative_valid(relative) { return status{code = 2}; }
    status rooted = tree_directory(root); if !rooted.ok { return rooted; }
    usize cursor = 0; usize last = 0; usize length = text.byte_length(relative);
    unsafe { while cursor < length { if tree_separator(text.byte_at_unchecked(relative, cursor)) { last = cursor; } cursor = cursor + 1; } }
    if last != 0 {
        text parent; status sliced = text.slice_bytes(relative, 0, last, out parent); if !sliced.ok { return sliced; }
        text resolved; status checked = tree_resolve(root, parent, false, out resolved); if !checked.ok { return checked; }
    }
    text target = text.concat(text.concat(root, "/"), relative);
    usize remaining = entry_limit; return tree_remove_node(target, 0, max_depth, remaining);
}
