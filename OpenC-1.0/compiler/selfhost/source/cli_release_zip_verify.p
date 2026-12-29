import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe bool cli_zip_stream_read(usize handle, usize bytes, usize offset, ptr byte target, usize count) {
    return offset <= bytes && count <= bytes - offset && sh39_release_stream_seek(handle, offset) && sh39_release_stream_read(handle, target, count);
}

unsafe bool cli_zip_verify_extract(text archive_path, text root_name, text extraction_root, bool extract,
    usize expected_entries, ref usize archive_bytes, ref usize entries, ref usize peak_entry_bytes) {
    usize bytes; status measured = sh39_file_size(archive_path, out bytes);
    if !measured.ok || bytes > 67108864 { return false; }
    return cli_zip_verify_extract_stream(archive_path, root_name, extraction_root, extract, expected_entries, archive_bytes, entries, peak_entry_bytes);
}

unsafe bool cli_zip_verify_extract_stream(text archive_path, text root_name, text extraction_root, bool extract,
    usize expected_entries, ref usize archive_bytes, ref usize entries, ref usize peak_entry_bytes) {
    usize handle; usize length;
    status opened = sh39_release_stream_open(archive_path, out handle, out length);
    if !opened.ok { return false; } scope sh39_release_handle_close(handle);
    if length < 22 || expected_entries > 65535 { return false; }
    archive_bytes = length;
    DBuffer records = d_buffer_create(expected_entries * 40 + 1);
    ptr byte records_owner = reinterpret(ptr byte, &records); scope d_buffer_destroy_owner(records_owner);
    DBuffer previous = d_buffer_create(65536); ptr byte previous_owner = reinterpret(ptr byte, &previous); scope d_buffer_destroy_owner(previous_owner);
    ptr byte data = memory.alloc(131200); if data == null || !records.ok || !previous.ok { memory.free(data); return false; } scope memory.free(data);
    usize cursor = 0; usize count = 0; usize peak = 0; bool valid = true;
    while valid && cursor < length {
        if !cli_zip_stream_read(handle, length, cursor, data, 4) { return false; }
        if sh39_host_number(data, 0, 4) != 67324752 { break; }
        if count >= expected_entries || !cli_zip_stream_read(handle, length, cursor, data, 30) { return false; }
        usize flags = sh39_host_number(data, 6, 2); usize method = sh39_host_number(data, 8, 2);
        usize crc = sh39_host_number(data, 14, 4); usize size = sh39_host_number(data, 18, 4);
        usize unpacked = sh39_host_number(data, 22, 4); usize name_length = sh39_host_number(data, 26, 2);
        usize extra = sh39_host_number(data, 28, 2); usize payload = cursor + 30 + name_length + extra;
        if (flags != 0 && flags != 2048) || method != 0 || size != unpacked || size > 16777216 || payload > length || size > length - payload ||
            !cli_zip_stream_read(handle, length, cursor + 30, data + 64, name_length) { return false; }
        text name = text.from_utf8(data + 64, name_length);
        if !sh28_utf8_valid(name) || !cli_zip_safe_name(name, root_name) || name == d_buffer_text(previous) { return false; }
        previous.length = 0; d_put(previous, name);
        pe32_put_u64(records, cast(u64, cursor)); pe32_put_u64(records, cast(u64, size));
        pe32_put_u64(records, cast(u64, crc)); pe32_put_u64(records, cast(u64, name_length)); pe32_put_u64(records, cast(u64, cursor + 30));
        if !previous.ok || !records.ok { return false; }
        text destination = "";
        if extract {
            destination = path.join(extraction_root, name);
            if !cli_release_ensure_directory(path.directory(destination)) { return false; }
        }
        text digest; status verified = sh39_release_unpack_slice(archive_path, payload, size, size, 0, crc, destination, out digest);
        if !verified.ok { return false; } sh28_platform_release_text(digest);
        if size > peak { peak = size; } cursor = payload + size; count = count + 1;
    }
    usize central_offset = cursor; usize ordinal = 0;
    while ordinal < count {
        if !cli_zip_stream_read(handle, length, cursor, data, 46) { return false; }
        usize size = sh39_host_number(data, 20, 4); usize name_length = sh39_host_number(data, 28, 2);
        usize extra = sh39_host_number(data, 30, 2); usize comment = sh39_host_number(data, 32, 2);
        usize next = cursor + 46 + name_length + extra + comment;
        ptr byte record = records.data + ordinal * 40;
        usize central_flags = sh39_host_number(data, 8, 2);
        if sh39_host_number(data, 0, 4) != 33639248 || (central_flags != 0 && central_flags != 2048) || sh39_host_number(data, 10, 2) != 0 ||
            sh39_host_number(data, 16, 4) != memory.load_usize(record + 16) || size != memory.load_usize(record + 8) ||
            sh39_host_number(data, 24, 4) != size || name_length != memory.load_usize(record + 24) ||
            sh39_host_number(data, 42, 4) != memory.load_usize(record) || next > length ||
            !cli_zip_stream_read(handle, length, cursor + 46, data + 64, name_length) ||
            !cli_zip_stream_read(handle, length, memory.load_usize(record + 32), data + 65600, name_length) ||
            !cli_zip_bytes_equal(data + 64, data + 65600, name_length) { return false; }
        if !cli_zip_stream_read(handle, length, memory.load_usize(record), data, 8) || sh39_host_number(data, 6, 2) != central_flags { return false; }
        cursor = next; ordinal = ordinal + 1;
    }
    usize central_length = cursor - central_offset;
    if !cli_zip_stream_read(handle, length, cursor, data, 22) { return false; }
    valid = sh39_host_number(data, 0, 4) == 101010256 && sh39_host_number(data, 4, 2) == 0 && sh39_host_number(data, 6, 2) == 0 &&
        sh39_host_number(data, 8, 2) == count && sh39_host_number(data, 10, 2) == count &&
        sh39_host_number(data, 12, 4) == central_length && sh39_host_number(data, 16, 4) == central_offset &&
        sh39_host_number(data, 20, 2) == 0 && cursor + 22 == length && count == expected_entries;
    entries = count; peak_entry_bytes = peak; return valid;
}
