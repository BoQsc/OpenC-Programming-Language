import system.memory;
import system.text;

export resource Walk {
    own ptr byte data;
    text root;
    text directory;
    text pending;
    usize depth;
    usize max_depth;
    usize visited;
    usize entry_limit;
    i32 terminal;
}

export struct WalkEntry {
    text relative_path;
    DirectoryEntry entry;
    usize depth;
}

status walk_acquire(ptr byte state, text path) {
    status checked = tree_directory(path); if !checked.ok { return checked; }
    memory.Bytes wide; status encoded = windows_path(text.concat(path, "/*"), out wide); if !encoded.ok { return encoded; }
    scope memory.bytes_destroy(wide);
    unsafe {
        usize handle = directory_first(wide.data, state + 16);
        if handle == ~cast(usize, 0) { return directory_failure(directory_error()); }
        memory.store_usize(state, handle); memory.store_usize(state + 8, 1);
    }
    return status{code = 0};
}

export status open_walk(text root, usize max_depth, usize entry_limit, out Walk result) {
    if max_depth > 64 || entry_limit == 0 || entry_limit > 1000000 { return status{code = 2}; }
    ptr byte data = directory_allocate((max_depth + 1) * 608, 8);
    unsafe { usize cursor = 0; while cursor <= max_depth { memory.store_usize(data + cursor * 608, 0); cursor = cursor + 1; } }
    status opened = walk_acquire(data, root); if !opened.ok { directory_release(data); return opened; }
    result = Walk{own data = data, root = root, directory = "", pending = "", depth = 0, max_depth = max_depth, visited = 0, entry_limit = entry_limit, terminal = 0};
    return status{code = 0};
}

export void close_walk(own Walk walk) {
    unsafe {
        usize cursor = 0;
        while cursor <= walk.max_depth {
            usize handle = memory.load_usize(walk.data + cursor * 608);
            if handle != 0 { directory_close(handle); }
            cursor = cursor + 1;
        }
    }
    directory_release(walk.data);
}

status walk_decode(ptr byte state, out DirectoryEntry result) {
    unsafe { return directory_entry(state + 16, out result); }
}

export status next_walk(ref Walk walk, out WalkEntry result) {
    if walk.terminal != 0 { return status{code = walk.terminal}; }
    if walk.pending != "" {
        if walk.depth == walk.max_depth { walk.terminal = 2; return status{code = 2}; }
        status opened;
        unsafe { opened = walk_acquire(walk.data + (walk.depth + 1) * 608, text.concat(text.concat(walk.root, "/"), walk.pending)); }
        if !opened.ok { walk.terminal = opened.code; return opened; }
        walk.depth = walk.depth + 1; walk.directory = walk.pending; walk.pending = "";
    }
    DirectoryEntry selected = DirectoryEntry{name = "", is_directory = false, is_symlink = false, size = 0};
    text selected_path = ""; usize selected_depth = 0;
    while true {
        ptr byte state; unsafe { state = walk.data + walk.depth * 608; }
        u32 error = 0; bool found = true;
        unsafe {
            if memory.load_usize(state + 8) != 0 { memory.store_usize(state + 8, 0); }
            else if directory_next(memory.load_usize(state), state + 16) == 0 { found = false; error = directory_error(); }
        }
        if !found {
            if error != 18 { status failure = directory_failure(error); walk.terminal = failure.code; return failure; }
            unsafe { directory_close(memory.load_usize(state)); memory.store_usize(state, 0); }
            if walk.depth == 0 { walk.terminal = 1; return status{code = 1}; }
            usize cursor = 0; usize last = 0;
            unsafe { while cursor < text.byte_length(walk.directory) { if text.byte_at_unchecked(walk.directory, cursor) == 47 { last = cursor; } cursor = cursor + 1; } }
            text parent; status sliced = text.slice_bytes(walk.directory, 0, last, out parent); if !sliced.ok { walk.terminal = sliced.code; return sliced; }
            walk.directory = parent; walk.depth = walk.depth - 1; continue;
        }
        DirectoryEntry entry; status decoded = walk_decode(state, out entry);
        if !decoded.ok { walk.terminal = decoded.code; return decoded; }
        if entry.name == "." || entry.name == ".." { continue; }
        if !tree_component(entry.name, 0, text.byte_length(entry.name)) { walk.terminal = 2; return status{code = 2}; }
        if walk.visited == walk.entry_limit { walk.terminal = 2; return status{code = 2}; }
        walk.visited = walk.visited + 1;
        text relative = entry.name; if walk.directory != "" { relative = text.concat(text.concat(walk.directory, "/"), entry.name); }
        if text.byte_length(walk.root) + text.byte_length(relative) + 1 > 16000 { walk.terminal = 2; return status{code = 2}; }
        if entry.is_directory && !entry.is_symlink { walk.pending = relative; }
        selected = entry; selected_path = relative; selected_depth = walk.depth; break;
    }
    result = WalkEntry{relative_path = selected_path, entry = selected, depth = selected_depth}; return status{code = 0};
}

export status glob_match(text pattern, text value, out bool matched) {
    usize count = text.byte_length(pattern); usize length = text.byte_length(value);
    if count > 1024 || length > 16000 { return status{code = 2}; }
    memory.Bytes rows; status allocated = memory.allocate((length + 1) * 2, out rows); if !allocated.ok { return allocated; }
    scope memory.bytes_destroy(rows); memory.clear(rows);
    unsafe {
        ptr byte previous = rows.data; ptr byte current = rows.data + length + 1; *previous = cast(byte, 1);
        usize cursor = 0;
        while cursor < count {
            usize index = 0; while index <= length { *(current + index) = cast(byte, 0); index = index + 1; }
            u8 token = text.byte_at_unchecked(pattern, cursor);
            if token == 0 || token == 92 { return status{code = 2}; }
            usize advance = 1;
            if token == 42 {
                bool recursive = cursor + 1 < count && text.byte_at_unchecked(pattern, cursor + 1) == 42;
                if recursive { advance = 2; }
                bool directories = recursive && cursor + 2 < count && text.byte_at_unchecked(pattern, cursor + 2) == 47;
                if directories { advance = 3; }
                index = 0; bool reachable = false;
                while index <= length {
                    if *(previous + index) != cast(byte, 0) { reachable = true; *(current + index) = cast(byte, 1); }
                    if index > 0 {
                        u8 character = text.byte_at_unchecked(value, index - 1);
                        if directories { if reachable && character == 47 { *(current + index) = cast(byte, 1); } }
                        else if *(current + index - 1) != cast(byte, 0) && (recursive || character != 47) { *(current + index) = cast(byte, 1); }
                    }
                    index = index + 1;
                }
            } else if token == 63 {
                index = 0;
                while index < length {
                    u8 character = text.byte_at_unchecked(value, index); usize width = 0;
                    if character < 128 { width = 1; } else if character >= 194 && character < 224 { width = 2; } else if character >= 224 && character < 240 { width = 3; } else if character >= 240 { width = 4; }
                    if character != 47 && width != 0 && width <= length - index && *(previous + index) != cast(byte, 0) { *(current + index + width) = cast(byte, 1); }
                    index = index + 1;
                }
            } else {
                index = 0;
                while index < length {
                    if text.byte_at_unchecked(value, index) == token && *(previous + index) != cast(byte, 0) { *(current + index + 1) = cast(byte, 1); }
                    index = index + 1;
                }
            }
            ptr byte saved = previous; previous = current; current = saved; cursor = cursor + advance;
        }
        matched = *(previous + length) != cast(byte, 0);
    }
    return status{code = 0};
}

export status next_glob(ref Walk walk, text pattern, out WalkEntry result) {
    bool valid; status checked = glob_match(pattern, "", out valid); if !checked.ok { return checked; }
    while true {
        WalkEntry entry; status next = next_walk(walk, out entry); if !next.ok { return next; }
        bool matched; status tested = glob_match(pattern, entry.relative_path, out matched); if !tested.ok { return tested; }
        if matched { result = entry; return status{code = 0}; }
    }
    return status{code = 1};
}
