import system.memory;
import system.text;

struct Sh39ReleaseHash { WinmdSha256 state; ptr byte scratch; usize tail; usize bytes; usize library; usize algorithm; usize provider; bool ok; }

unsafe bool sh39_release_hash_api(usize library, text name, ptr byte arguments, usize count) {
    usize address; status resolved = sh28_platform_symbol(library, name, out address); if !resolved.ok { return false; }
    usize returned = sh28_platform_call(address, arguments, count); return (returned & 2147483648) == 0;
}

unsafe void sh39_release_hash_provider_close(ref Sh39ReleaseHash hash) {
    if hash.library == 0 { return; }
    usize[2] arguments = {hash.provider, 0};
    if hash.provider != 0 { sh39_release_hash_api(hash.library, "BCryptDestroyHash", reinterpret(ptr byte, &arguments), 1); }
    arguments[0] = hash.algorithm;
    if hash.algorithm != 0 { sh39_release_hash_api(hash.library, "BCryptCloseAlgorithmProvider", reinterpret(ptr byte, &arguments), 2); }
    sh28_platform_library_close(hash.library); hash.library = 0; hash.algorithm = 0; hash.provider = 0;
}

unsafe Sh39ReleaseHash sh39_release_hash_create_mode(bool accelerate) {
    ptr byte scratch = memory.alloc(640); bool allocated = scratch != null;
    Sh39ReleaseHash hash = Sh39ReleaseHash{state = WinmdSha256{a = 1779033703, b = 3144134277, c = 1013904242, d = 2773480762, e = 1359893119, f = 2600822924, g = 528734635, h = 1541459225},
        own scratch = scratch, tail = 0, bytes = 0, library = 0, algorithm = 0, provider = 0, ok = allocated};
    if accelerate && allocated {
        usize library; status opened = sh28_platform_library_open("bcrypt.dll", out library);
        if opened.ok {
            hash.library = library; u16[7] name = {83, 72, 65, 50, 53, 54, 0}; usize algorithm = 0; usize provider = 0;
            usize[7] arguments = {sh28_address(reinterpret(ptr byte, &algorithm)), sh28_address(reinterpret(ptr byte, &name)), 0, 0, 0, 0, 0};
            bool ready = sh39_release_hash_api(library, "BCryptOpenAlgorithmProvider", reinterpret(ptr byte, &arguments), 4) && algorithm != 0;
            hash.algorithm = algorithm;
            arguments[0] = algorithm; arguments[1] = sh28_address(reinterpret(ptr byte, &provider)); arguments[2] = 0;
            ready = ready && sh39_release_hash_api(library, "BCryptCreateHash", reinterpret(ptr byte, &arguments), 7) && provider != 0;
            hash.provider = provider; if !ready { sh39_release_hash_provider_close(hash); }
        }
    }
    return hash;
}

unsafe Sh39ReleaseHash sh39_release_hash_create() {
    return sh39_release_hash_create_mode(true);
}

unsafe void sh39_release_hash_destroy_owner(ptr byte owner) {
    if owner == null { return; } ref Sh39ReleaseHash hash = *reinterpret(ptr Sh39ReleaseHash, owner);
    sh39_release_hash_provider_close(hash);
    if hash.scratch != null { memory.free(hash.scratch); hash.scratch = null; } hash.ok = false;
}

unsafe bool sh39_release_hash_update(ref Sh39ReleaseHash hash, ptr byte data, usize length) {
    if !hash.ok || (data == null && length != 0) || hash.bytes > 2305843009213693951 || length > 2305843009213693951 - hash.bytes { hash.ok = false; return false; }
    if length == 0 { return true; }
    if hash.provider != 0 {
        if length > 4294967295 { hash.ok = false; return false; }
        usize[4] arguments = {hash.provider, sh28_address(data), length, 0};
        hash.ok = sh39_release_hash_api(hash.library, "BCryptHashData", reinterpret(ptr byte, &arguments), 4);
        if hash.ok { hash.bytes = hash.bytes + length; } return hash.ok;
    }
    usize cursor = 0; ptr byte tail = hash.scratch + 512;
    if hash.tail != 0 {
        while cursor < length && hash.tail < 64 { *(tail + hash.tail) = *(data + cursor); hash.tail = hash.tail + 1; cursor = cursor + 1; }
        if hash.tail == 64 { winmd_sha_process(hash.state, tail, hash.scratch); hash.tail = 0; }
    }
    while length - cursor >= 64 { winmd_sha_process(hash.state, data + cursor, hash.scratch); cursor = cursor + 64; }
    while cursor < length { *(tail + hash.tail) = *(data + cursor); hash.tail = hash.tail + 1; cursor = cursor + 1; }
    hash.bytes = hash.bytes + length; return true;
}

unsafe bool sh39_release_hash_finish(ref Sh39ReleaseHash hash, ref DBuffer output) {
    if !hash.ok { return false; }
    if hash.provider != 0 {
        usize[4] arguments = {hash.provider, sh28_address(hash.scratch), 32, 0};
        bool finished = sh39_release_hash_api(hash.library, "BCryptFinishHash", reinterpret(ptr byte, &arguments), 4); hash.ok = false;
        if !finished { return false; } usize provider_cursor = 0;
        while provider_cursor < 32 {
            u8 value = cast(u8, *(hash.scratch + provider_cursor));
            d_put(output, project_hex_digit(value / 16)); d_put(output, project_hex_digit(value % 16)); provider_cursor = provider_cursor + 1;
        }
        return output.ok;
    }
    ptr byte tail = hash.scratch + 512; usize final_length = 64; if hash.tail >= 56 { final_length = 128; }
    *(tail + hash.tail) = cast_unchecked(byte, cast(u8, 128)); usize cursor = hash.tail + 1;
    while cursor < final_length { *(tail + cursor) = cast(byte, 0); cursor = cursor + 1; }
    u64 bits = cast(u64, hash.bytes) * 8; cursor = 0;
    while cursor < 8 { *(tail + final_length - 1 - cursor) = cast_unchecked(byte, cast(u8, (bits >> (cursor * 8)) & 255)); cursor = cursor + 1; }
    winmd_sha_process(hash.state, tail, hash.scratch); if final_length == 128 { winmd_sha_process(hash.state, tail + 64, hash.scratch); }
    winmd_sha_put_word(output, hash.state.a); winmd_sha_put_word(output, hash.state.b); winmd_sha_put_word(output, hash.state.c); winmd_sha_put_word(output, hash.state.d);
    winmd_sha_put_word(output, hash.state.e); winmd_sha_put_word(output, hash.state.f); winmd_sha_put_word(output, hash.state.g); winmd_sha_put_word(output, hash.state.h);
    hash.ok = false; return output.ok;
}

unsafe void sh39_release_handle_close(usize handle) {
    if handle == 0 || handle == ~cast(usize, 0) { return; } usize result = 0; usize[1] arguments = {handle};
    sh39_host_call("CloseHandle", reinterpret(ptr byte, &arguments), 1, result);
}

unsafe status sh39_release_file_hash(text filename, usize limit, out usize length, out text digest) {
    return sh39_release_file_hash_mode(filename, limit, true, out length, out digest);
}

unsafe status sh39_release_file_hash_mode(text filename, usize limit, bool accelerate, out usize length, out text digest) {
    usize attributes = sh39_library_attributes(filename); if attributes == 4294967295 || (attributes & 1040) != 0 { return status{code = 2}; }
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return status{code = 3}; } scope memory.free(wide);
    usize[7] open_arguments = {sh28_platform_word(wide), 2147483648, 1, 0, 3, 136315008, 0}; usize handle = 0;
    status opened = sh39_host_call("CreateFileW", reinterpret(ptr byte, &open_arguments), 7, handle);
    if !opened.ok || handle == 0 || handle == ~cast(usize, 0) { return status{code = 3}; } scope sh39_release_handle_close(handle);
    u64 declared = 0; usize[2] size_arguments = {handle, sh28_platform_word(reinterpret(ptr byte, &declared))}; usize queried = 0;
    status sized = sh39_host_call("GetFileSizeEx", reinterpret(ptr byte, &size_arguments), 2, queried);
    if !sized.ok || queried == 0 { return status{code = 3}; } if declared > cast(u64, limit) { return status{code = 2}; }
    ptr byte buffer = memory.alloc(1048576); if buffer == null { return status{code = 3}; } scope memory.free(buffer);
    Sh39ReleaseHash hash = sh39_release_hash_create_mode(accelerate); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope sh39_release_hash_destroy_owner(hash_owner);
    if !hash.ok { return status{code = 3}; } usize used = 0;
    while true {
        u32 received = 0; usize returned = 0;
        usize[5] arguments = {handle, sh28_platform_word(buffer), 1048576, sh28_platform_word(reinterpret(ptr byte, &received)), 0};
        status read = sh39_host_call("ReadFile", reinterpret(ptr byte, &arguments), 5, returned);
        if !read.ok || returned == 0 || received > 1048576 { return status{code = 3}; } if received == 0 { break; }
        if cast(usize, received) > limit - used || cast(u64, used) + cast(u64, received) > declared { return status{code = 2}; }
        if !sh39_release_hash_update(hash, buffer, cast(usize, received)) { return status{code = 3}; } used = used + cast(usize, received);
    }
    if cast(u64, used) != declared { return status{code = 2}; }
    DBuffer hex = d_buffer_create(65); bool finished = sh39_release_hash_finish(hash, hex) && hex.length == 64;
    if !finished { d_buffer_destroy(hex); return status{code = 3}; }
    text result = text.concat(d_buffer_text(hex), ""); d_buffer_destroy(hex); length = used; digest = result; return status{code = 0};
}

unsafe bool sh39_release_file_matches(text filename, usize expected_bytes, text expected_hash) {
    if expected_bytes > 4294967294 || text.byte_length(expected_hash) != 64 { return false; }
    usize actual_bytes; text actual_hash;
    status read = sh39_release_file_hash(filename, expected_bytes, out actual_bytes, out actual_hash);
    if !read.ok { return false; }
    bool matched = actual_bytes == expected_bytes && actual_hash == expected_hash;
    sh28_platform_release_text(actual_hash); return matched;
}

unsafe status sh39_release_file_write_new(text filename, ptr byte data, usize length) {
    if data == null && length != 0 { return status{code = 2}; }
    ptr byte wide = sh28_platform_path_utf16(filename); if wide == null { return status{code = 3}; } scope memory.free(wide);
    usize[7] open_arguments = {sh28_platform_word(wide), 1073741824, 0, 0, 1, 128, 0}; usize handle = 0;
    status opened = sh39_host_call("CreateFileW", reinterpret(ptr byte, &open_arguments), 7, handle);
    if !opened.ok || handle == 0 || handle == ~cast(usize, 0) { return status{code = 2}; }
    bool valid = true; usize cursor = 0;
    while cursor < length {
        usize amount = length - cursor; if amount > 1048576 { amount = 1048576; } u32 written = 0; usize returned = 0;
        usize[5] arguments = {handle, sh28_platform_word(data + cursor), amount, sh28_platform_word(reinterpret(ptr byte, &written)), 0};
        status write = sh39_host_call("WriteFile", reinterpret(ptr byte, &arguments), 5, returned);
        if !write.ok || returned == 0 || written == 0 || cast(usize, written) > amount { valid = false; break; } cursor = cursor + cast(usize, written);
    }
    usize[1] close_arguments = {handle}; usize closed = 0; status released = sh39_host_call("CloseHandle", reinterpret(ptr byte, &close_arguments), 1, closed);
    valid = released.ok && closed != 0 && valid;
    if !valid { usize[1] remove_arguments = {sh28_platform_word(wide)}; usize removed = 0; sh39_host_call("DeleteFileW", reinterpret(ptr byte, &remove_arguments), 1, removed); return status{code = 3}; }
    return status{code = 0};
}

unsafe status sh39_release_file_copy_new(text source, text target, usize limit, out usize length, out text digest) {
    usize source_size; text source_hash; status read = sh39_release_file_hash(source, limit, out source_size, out source_hash); if !read.ok { return read; }
    if sh39_library_attributes(target) != 4294967295 { return status{code = 2}; }
    ptr byte from = sh28_platform_path_utf16(source); if from == null { return status{code = 3}; } scope memory.free(from);
    ptr byte to = sh28_platform_path_utf16(target); if to == null { return status{code = 3}; } scope memory.free(to);
    usize[3] arguments = {sh28_platform_word(from), sh28_platform_word(to), 1}; usize copied = 0;
    status transferred = sh39_host_call("CopyFileW", reinterpret(ptr byte, &arguments), 3, copied); if !transferred.ok || copied == 0 { return status{code = 3}; }
    usize actual_size; text actual_hash; status verified = sh39_release_file_hash(target, limit, out actual_size, out actual_hash);
    if verified.ok { if actual_size == source_size && actual_hash == source_hash { length = actual_size; digest = actual_hash; return status{code = 0}; } }
    usize[1] remove_arguments = {sh28_platform_word(to)}; usize removed = 0; sh39_host_call("DeleteFileW", reinterpret(ptr byte, &remove_arguments), 1, removed); return status{code = 3};
}

struct Sh39ReleaseFiles { DBuffer names; usize count; usize errors; }

unsafe void sh39_release_files(text root, text relative, usize depth, usize limit, ref Sh39ReleaseFiles files) {
    if depth > 32 { files.errors = files.errors + 1; return; }
    usize kernel; status opened = sh28_platform_library_open("kernel32.dll", out kernel); if !opened.ok { files.errors = files.errors + 1; return; } scope sh28_platform_library_close(kernel);
    usize first; status found_first = sh28_platform_symbol(kernel, "FindFirstFileW", out first); if !found_first.ok { files.errors = files.errors + 1; return; }
    usize next; status found_next = sh28_platform_symbol(kernel, "FindNextFileW", out next); if !found_next.ok { files.errors = files.errors + 1; return; }
    usize last; status found_last = sh28_platform_symbol(kernel, "GetLastError", out last); if !found_last.ok { files.errors = files.errors + 1; return; }
    text directory = root; if relative != "" { directory = sh39_library_join(root, relative); }
    usize attributes = sh39_library_attributes(directory); if attributes == 4294967295 || (attributes & 1040) != 16 { files.errors = files.errors + 1; return; }
    ptr byte wide = sh28_platform_utf16(text.concat(directory, "/*")); if wide == null { files.errors = files.errors + 1; return; } scope memory.free(wide);
    ptr byte data = memory.alloc(592); if data == null { files.errors = files.errors + 1; return; } scope memory.free(data);
    usize[2] arguments = {sh28_platform_word(wide), sh28_platform_word(data)}; usize handle = sh28_platform_call(first, reinterpret(ptr byte, &arguments), 2);
    if handle == ~cast(usize, 0) { usize error = sh28_platform_call(last, null, 0); if error != 2 && error != 18 { files.errors = files.errors + 1; } return; } scope sh39_audit_close(handle);
    DBuffer name = d_buffer_create(1041); ptr byte name_owner = reinterpret(ptr byte, &name); scope d_buffer_destroy_owner(name_owner);
    while true {
        if !sh39_audit_name(data, name) { files.errors = files.errors + 1; return; } text entry = d_buffer_text(name);
        if entry != "." && entry != ".." {
            text child = entry; if relative != "" { child = sh39_library_join(relative, entry); }
            usize flags = sh39_host_number(data, 0, 4);
            if !sh39_release_relative(child) || (flags & 1024) != 0 { files.errors = files.errors + 1; }
            else if (flags & 16) != 0 { sh39_release_files(root, child, depth + 1, limit, files); }
            else { d_put(files.names, child); d_put_byte(files.names, 10); files.count = files.count + 1; }
            if files.count > limit || !files.names.ok { files.errors = files.errors + 1; return; }
        }
        arguments[0] = handle; arguments[1] = sh28_platform_word(data); usize returned = sh28_platform_call(next, reinterpret(ptr byte, &arguments), 2);
        if returned == 0 { if sh28_platform_call(last, null, 0) != 18 { files.errors = files.errors + 1; } return; }
    }
}
