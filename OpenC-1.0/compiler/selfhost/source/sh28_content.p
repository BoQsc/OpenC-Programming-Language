import system.memory;
import system.text;
import system.io;
import system.file;

// Native integration replaces these two compiler-owned hooks. Returning null
// makes unsupported old compilers fail closed rather than leak decoded buffers.
unsafe ptr byte sh38_content_cache_acquire() { return null; }
unsafe void sh28_content_cache_release() { }

bool sh28_content_is_virtual(text value) {
    return starts_with_ascii(value, 0, "@openc/");
}

// Forward the status carrier directly. Conditional assignment to an existing
// status variable cannot carry out initialization through the Core flow rules.
unsafe status sh28_content_read_source(text source_path, out text contents) {
    if sh28_content_is_virtual(source_path) {
        text embedded;
        status embedded_read = sh28_content_read(source_path, out embedded);
        if !embedded_read.ok { return embedded_read; }
        contents = embedded;
        return status{ code = 0 };
    }
    text disk;
    status disk_read = file.read_text(source_path, out disk);
    if !disk_read.ok { return disk_read; }
    contents = disk;
    return status{ code = 0 };
}

unsafe status sh28_content_read_source_cached(text source_path, out text contents) {
    if sh28_content_is_virtual(source_path) {
        text embedded;
        status embedded_read = sh28_content_read(source_path, out embedded);
        if !embedded_read.ok { return embedded_read; }
        contents = embedded;
        return status{ code = 0 };
    }
    text disk;
    status disk_read = file.read_text_cached(source_path, out disk);
    if !disk_read.ok { return disk_read; }
    contents = disk;
    return status{ code = 0 };
}

bool sh28_content_valid_path(text value) {
    usize length = text.byte_length(value);
    if length <= 7 || length > 240 || !sh28_content_is_virtual(value) {
        return false;
    }
    usize component = 7;
    usize at = 7;
    while at <= length {
        if at == length || byte_at_or_zero(value, at) == 47 {
            usize size = at - component;
            if size == 0 { return false; }
            if size == 1 && byte_at_or_zero(value, component) == 46 {
                return false;
            }
            if size == 2 && byte_at_or_zero(value, component) == 46 &&
                byte_at_or_zero(value, component + 1) == 46 { return false; }
            component = at + 1;
        } else {
            u8 octet = byte_at_or_zero(value, at);
            if !((octet >= 65 && octet <= 90) ||
                (octet >= 97 && octet <= 122) ||
                (octet >= 48 && octet <= 57) ||
                octet == 46 || octet == 45 || octet == 95) { return false; }
        }
        at = at + 1;
    }
    return true;
}

usize sh28_content_find(text logical_path) {
    usize first = 0; usize end = sh28_content_count();
    while first < end {
        usize middle = first + (end - first) / 2;
        i32 order = text.compare(logical_path, sh28_content_path(middle));
        if order == 0 { return middle; }
        if order < 0 { end = middle; } else { first = middle + 1; }
    }
    return sh28_content_count();
}

usize sh28_content_nibble(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); }
    return 256;
}

usize sh28_content_octet(text packed, usize at) {
    if starts_with_ascii(packed, 0, "a85:") || starts_with_ascii(packed, 0, "q85:") {
        usize word = sh39_content_ascii85_word(packed, 5 + at / 4 * 5);
        if word > 4294967295 { return 256; }
        return (word >> ((3 - at % 4) * 8)) & 255;
    }
    if starts_with_ascii(packed, 0, "b64:") {
        usize group = 4 + at / 3 * 4;
        usize first = sh39_content_base64_digit(byte_at_or_zero(packed, group));
        usize second = sh39_content_base64_digit(byte_at_or_zero(packed, group + 1));
        if first > 63 || second > 63 { return 256; }
        if at % 3 == 0 { return first * 4 + second / 16; }
        usize third = sh39_content_base64_digit(byte_at_or_zero(packed, group + 2));
        if third > 63 { return 256; }
        if at % 3 == 1 { return (second & 15) * 16 + third / 4; }
        usize fourth = sh39_content_base64_digit(byte_at_or_zero(packed, group + 3));
        if fourth > 63 { return 256; }
        return (third & 3) * 64 + fourth;
    }
    usize high = sh28_content_nibble(byte_at_or_zero(packed, at * 2));
    usize low = sh28_content_nibble(byte_at_or_zero(packed, at * 2 + 1));
    if high > 15 || low > 15 { return 256; }
    return high * 16 + low;
}

// Caller owns output until publication. Every error keeps it unpublished.
unsafe bool sh28_content_decode(text packed, usize expected, ref DBuffer output) {
    usize size = sh39_content_packed_size(packed);
    if expected > 262144 || size > 262144 ||
        output.capacity < expected || output.length != 0 || !output.ok {
        return false;
    }
    usize at = 0;
    while at < size {
        usize token = sh28_content_octet(packed, at);
        if token > 255 { return false; }
        at = at + 1;
        usize count = token + 1;
        if token >= 128 { count = token - 128 + 3; }
        if output.length > expected || count > expected - output.length {
            return false;
        }
        if token < 128 {
            if count > size - at { return false; }
            usize end = at + count;
            while at < end {
                usize value = sh28_content_octet(packed, at);
                if value > 255 { return false; }
                d_put_byte(output, cast(u8, value));
                at = at + 1;
            }
        } else {
            if size - at < 2 { return false; }
            usize low = sh28_content_octet(packed, at);
            usize high = sh28_content_octet(packed, at + 1);
            if low > 255 || high > 255 { return false; }
            usize distance = low + high * 256;
            at = at + 2;
            if distance == 0 || distance > output.length { return false; }
            usize end = output.length + count;
            while output.length < end {
                // Overlapping copies are intentional (e.g. a repeated space).
                u8 value = cast_unchecked(u8, *(output.data + output.length - distance));
                d_put_byte(output, value);
            }
        }
        if !output.ok { return false; }
    }
    return output.length == expected && output.ok;
}

// contents is process-owned read-only data, never an explicit lease.
unsafe status sh28_content_read(text logical_path, out text contents) {
    if !sh28_content_valid_path(logical_path) { return status{ code = 2 }; }
    usize id = sh28_content_find(logical_path);
    if id >= sh28_content_count() { return status{ code = 1 }; }
    if sh28_content_count() > 192 || sh28_content_total_decoded_bytes() > 3145728 {
        return status{ code = 3 };
    }
    usize expected = sh28_content_decoded_bytes(id);
    if expected > 262144 { return status{ code = 3 }; }
    ptr byte table = sh38_content_cache_acquire();
    if table == null { return status{ code = 4 }; }
    ptr byte slot = table + id * 16;
    usize data = read_usize(slot, 0);
    if data == 0 {
        text packed = sh28_content_packed(id);
        if sh39_content_packed_size(packed) != sh28_content_packed_bytes(id) {
            sh28_content_cache_release();
            return status{ code = 3 };
        }
        DBuffer decoded = d_buffer_create(expected + 1);
        if decoded.data == null {
            sh28_content_cache_release();
            return status{ code = 3 };
        }
        bool valid = sh28_content_decode(packed, expected, decoded);
        if valid {
            DBuffer digest = d_buffer_create(64);
            if digest.data == null {
                valid = false;
            } else {
                winmd_sha256_hex(decoded.data, decoded.length, digest);
                valid = digest.ok && d_buffer_text(digest) == sh28_content_sha256(id);
                d_buffer_destroy(digest);
            }
        }
        if !valid {
            d_buffer_destroy(decoded);
            sh28_content_cache_release();
            return status{ code = 3 };
        }
        *(decoded.data + decoded.length) = cast(byte, 0);
        text published = d_buffer_text(decoded);
        ptr byte published_representation = reinterpret(ptr byte, &published);
        write_usize(slot, 0, read_usize(published_representation, 0));
        write_usize(slot, 8, expected);
    }
    if read_usize(slot, 8) != expected {
        sh28_content_cache_release();
        return status{ code = 3 };
    }
    text view = "";
    ptr byte representation = reinterpret(ptr byte, &view);
    write_usize(representation, 0, read_usize(slot, 0));
    write_usize(representation, 8, expected);
    sh28_content_cache_release();
    contents = view;
    return status{ code = 0 };
}

unsafe i32 sh28_content_print_help() {
    text help;
    status read = sh28_content_read("@openc/help/workbench.txt", out help);
    if !read.ok { return 1; }
    io.print(help);
    return 0;
}
