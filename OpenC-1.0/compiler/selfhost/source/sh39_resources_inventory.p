import system.io;
import system.memory;
import system.text;

unsafe usize sh39_resources_os(usize function, usize count, usize first, usize second) {
    usize[2] arguments = {first, second};
    return sh28_platform_call(function, reinterpret(ptr byte, &arguments), count);
}

unsafe void sh39_resources_find_close(usize function, usize handle) {
    sh39_resources_os(function, 1, handle, 0);
}

unsafe bool sh39_resources_files(text root, text directory, text pattern, ref DBuffer names) {
    usize kernel;
    status opened = sh28_platform_library_open("kernel32.dll", out kernel);
    if !opened.ok { return false; }
    scope sh28_platform_library_close(kernel);
    usize first; usize next; usize close; usize last_error;
    status got_first = sh28_platform_symbol(kernel, "FindFirstFileW", out first);
    status got_next = sh28_platform_symbol(kernel, "FindNextFileW", out next);
    status got_close = sh28_platform_symbol(kernel, "FindClose", out close);
    status got_error = sh28_platform_symbol(kernel, "GetLastError", out last_error);
    if !got_first.ok || !got_next.ok || !got_close.ok || !got_error.ok { return false; }
    text full_directory = sh39_resources_join(root, directory);
    text wildcard = sh39_resources_join(full_directory, pattern);
    ptr byte wide = sh28_platform_path_utf16(wildcard); ptr byte record = memory.alloc(592);
    if wide == null || record == null { memory.free(wide); memory.free(record); return false; }
    scope memory.free(wide); scope memory.free(record);
    usize handle = sh39_resources_os(first, 2, sh28_platform_word(wide), sh28_platform_word(record));
    if handle == ~cast(usize, 0) {
        usize error = sh39_resources_os(last_error, 0, 0, 0);
        return error == 2 || error == 3;
    }
    scope sh39_resources_find_close(close, handle);
    while true {
        if (cast(usize, *record) & 16) != 0 { return false; }
        usize index = 0;
        while index < 260 {
            usize value = cast(usize, *(record + 44 + index * 2));
            usize high = cast(usize, *(record + 45 + index * 2));
            if value == 0 && high == 0 { break; }
            if high != 0 || value < 32 || value > 126 { return false; }
            d_put_byte(names, cast(u8, value)); index = index + 1;
        }
        if index == 260 { return false; }
        d_put(names, "\n");
        if !names.ok { return false; }
        if sh39_resources_os(next, 2, handle, sh28_platform_word(record)) == 0 {
            return sh39_resources_os(last_error, 0, 0, 0) == 18;
        }
    }
    return false;
}

unsafe bool sh39_resources_no_orphans(text root, text prefix, usize count, bool padded) {
    DBuffer names = d_buffer_create(65536); DBuffer pattern = d_buffer_create(1024);
    ptr byte names_owner = reinterpret(ptr byte, &names); scope d_buffer_destroy_owner(names_owner);
    ptr byte pattern_owner = reinterpret(ptr byte, &pattern); scope d_buffer_destroy_owner(pattern_owner);
    d_put(pattern, prefix); d_put(pattern, "*.p");
    if names.data == null || pattern.data == null || !sh39_resources_files(root, "compiler/selfhost/source", d_buffer_text(pattern), names) { return false; }
    usize cursor = 0;
    while cursor < names.length {
        usize start = cursor;
        while cursor < names.length && *(names.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(names), start, cursor - start); cursor = cursor + 1;
        bool expected = false; usize index = 0;
        while index < count {
            DBuffer candidate = d_buffer_create(1024);
            d_put(candidate, prefix);
            if padded && index < 10 { d_put(candidate, "0"); }
            d_put_usize(candidate, index); d_put(candidate, ".p");
            if candidate.ok && d_buffer_text(candidate) == name { expected = true; }
            d_buffer_destroy(candidate); index = index + 1;
        }
        if !expected { io.error("orphaned generated source: "); io.error(name); io.error("\n"); return false; }
    }
    return true;
}

unsafe bool sh39_resources_sdk_inventory(ref Sh39ResourceBundle bundle, text root) {
    usize index = 0;
    while index < bundle.modules {
        Sh39ResourceModule module = sh39_resources_sdk_at(bundle, index);
        DBuffer directory = d_buffer_create(2048); DBuffer names = d_buffer_create(65536);
        d_put(directory, "standard_library/"); d_put(directory, module.name); d_put(directory, "/source");
        bool valid = directory.ok && names.data != null && sh39_resources_files(root, d_buffer_text(directory), "*.p", names);
        usize cursor = 0;
        while valid && cursor < names.length {
            usize start = cursor;
            while cursor < names.length && *(names.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
            text name = project_slice(d_buffer_text(names), start, cursor - start); cursor = cursor + 1;
            DBuffer relative = d_buffer_create(2048);
            d_put(relative, d_buffer_text(directory)); d_put(relative, "/"); d_put(relative, name);
            bool registered = false; usize member = 0;
            while member < module.count {
                if sh39_resources_sdk_source(module, member) == d_buffer_text(relative) { registered = true; }
                member = member + 1;
            }
            if !registered { io.error("unregistered SDK source: "); io.error(d_buffer_text(relative)); io.error("\n"); valid = false; }
            d_buffer_destroy(relative);
        }
        d_buffer_destroy(directory); d_buffer_destroy(names);
        if !valid { return false; }
        index = index + 1;
    }
    return true;
}
