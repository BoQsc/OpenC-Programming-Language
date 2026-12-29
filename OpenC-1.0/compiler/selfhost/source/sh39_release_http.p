import system.memory;
import system.process;
import system.text;

struct Sh39ReleaseWriter { usize procedure; usize target; usize arity; usize timeouts; usize piece; }

unsafe bool sh39_release_upload_path(text value) {
    text prefix = "/repos/BoQsc/OpenC-Programming-Language/releases/";
    if !cli_has_prefix(value, prefix) { return false; } usize cursor = text.byte_length(prefix); usize first = cursor;
    while is_digit(byte_at_or_zero(value, cursor)) { cursor = cursor + 1; }
    if cursor == first || byte_at_or_zero(value, first) == 48 { return false; }
    text suffix = "/assets?name="; if !starts_with_ascii(value, cursor, suffix) { return false; }
    cursor = cursor + text.byte_length(suffix); first = cursor;
    while cursor < text.byte_length(value) {
        u8 letter = byte_at_or_zero(value, cursor);
        if !is_digit(letter) && !(letter >= 65 && letter <= 90) && !(letter >= 97 && letter <= 122) && letter != 45 && letter != 46 && letter != 95 { return false; }
        cursor = cursor + 1;
    }
    return cursor > first && cursor - first <= 255 && sh39_library_slice(value, first, cursor - first) != "." && sh39_library_slice(value, first, cursor - first) != "..";
}

usize sh39_release_send_remaining(usize started, usize timeout) {
    usize now = process.monotonic_milliseconds(); if now < started || now - started >= timeout { return 0; }
    usize remaining = timeout - (now - started); if remaining > 30000 { remaining = 30000; } return remaining;
}

bool sh39_release_send_progress(usize requested, usize written, usize returned) { return returned != 0 && written != 0 && written <= requested; }

unsafe bool sh39_release_send_file(usize source, usize bytes, text expected, ref const Sh39ReleaseWriter writer, usize started, usize timeout) {
    if bytes > 536870912 || !sh39_release_hex(expected, 64) || writer.procedure == 0 || (writer.arity != 4 && writer.arity != 5) ||
        writer.piece == 0 || writer.piece > 1048576 || timeout == 0 || timeout > 300000 || sh39_release_send_remaining(started, timeout) == 0 { return false; }
    ptr byte buffer = memory.alloc(1048576); if buffer == null { return false; } scope memory.free(buffer);
    Sh39ReleaseHash hash = sh39_release_hash_create(); ptr byte hash_owner = reinterpret(ptr byte, &hash); scope sh39_release_hash_destroy_owner(hash_owner);
    DBuffer digest = d_buffer_create(65); ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    usize cursor = 0;
    while cursor < bytes {
        usize amount = bytes - cursor; if amount > 1048576 { amount = 1048576; }
        if !sh39_release_stream_read(source, buffer, amount) || !sh39_release_hash_update(hash, buffer, amount) { return false; }
        usize sent = 0;
        while sent < amount {
            usize remaining = sh39_release_send_remaining(started, timeout); if remaining == 0 { return false; }
            if writer.timeouts != 0 {
                usize[5] timing = {writer.target, remaining, remaining, remaining, remaining};
                if sh28_platform_call(writer.timeouts, reinterpret(ptr byte, &timing), 5) == 0 { return false; }
            }
            usize piece = amount - sent; if piece > writer.piece { piece = writer.piece; } u32 written = 0;
            usize[5] arguments = {writer.target, sh28_address(buffer + sent), piece, sh28_address(reinterpret(ptr byte, &written)), 0};
            usize returned = sh28_platform_call(writer.procedure, reinterpret(ptr byte, &arguments), writer.arity);
            if !sh39_release_send_progress(piece, cast(usize, written), returned) { return false; } sent = sent + cast(usize, written);
        }
        cursor = cursor + amount;
    }
    return sh39_release_send_remaining(started, timeout) != 0 && sh39_release_hash_finish(hash, digest) && d_buffer_text(digest) == expected;
}

unsafe status sh39_release_upload_open(ref const Sh39ReleaseHttpOptions options, out usize handle) {
    usize opened; usize length; status read = sh39_release_stream_open(options.body_file, out opened, out length); if !read.ok { return read; }
    if length != options.body_bytes || !sh39_release_file_matches(options.body_file, length, options.body_sha256) { sh39_release_handle_close(opened); return status{code = 2}; }
    handle = opened; return status{code = 0};
}

unsafe bool sh39_release_http_call(text name, ptr byte arguments, usize count, ref usize result) {
    status called = sh39_network_call("winhttp.dll", name, arguments, count, result);
    return called.ok && result != 0;
}

unsafe void sh39_release_http_close(usize handle) {
    if handle == 0 { return; }
    usize returned = 0; usize[1] arguments = {handle};
    sh39_release_http_call("WinHttpCloseHandle", reinterpret(ptr byte, &arguments), 1, returned);
}

bool sh39_release_http_path(text host, text request_path) {
    if host != "api.github.com" && host != "github.com" { return false; }
    if text.byte_length(request_path) == 0 || text.byte_length(request_path) > 16384 || byte_at_or_zero(request_path, 0) != 47 { return false; }
    usize cursor = 0;
    while cursor < text.byte_length(request_path) {
        u8 value = byte_at_or_zero(request_path, cursor);
        if value <= 32 || value >= 127 || value == 35 || value == 92 { return false; }
        cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_release_http_exchange(ref const Sh39ReleaseHttpOptions options, text target,
    ref usize response, ref usize length, ref DBuffer digest, ref DBuffer location) {
    response = 0; length = 0; digest.length = 0; location.length = 0;
    if !sh39_release_exchange_policy(options, target) { return false; }
    if options.expected_status != 302 && sh39_library_attributes(target) != 4294967295 { return false; }
    text host = options.host; text request_path = options.request_path; usize limit = options.limit; usize timeout = options.timeout;
    usize started = process.monotonic_milliseconds();
    usize source_handle = 0;
    if options.body_file != "" {
        usize upload_handle; status upload = sh39_release_upload_open(options, out upload_handle); if !upload.ok { return false; } source_handle = upload_handle;
    }
    scope sh39_release_handle_close(source_handle);
    usize library; status opened = sh28_platform_library_open("winhttp.dll", out library); if !opened.ok { return false; }
    scope sh28_platform_library_close(library);
    ptr byte agent = sh28_platform_utf16("OpenC-SH39-release-verifier/1");
    ptr byte server = sh28_platform_utf16(host); ptr byte object = sh28_platform_utf16(request_path);
    DBuffer header_text = d_buffer_create(16384); ptr byte header_owner = reinterpret(ptr byte, &header_text); scope sh39_release_secret_destroy(header_owner);
    if header_text.data == null { memory.free(agent); memory.free(server); memory.free(object); return false; }
    d_put(header_text, "Accept: "); if options.asset_download { d_put(header_text, "application/octet-stream"); } else { d_put(header_text, "application/vnd.github+json"); }
    d_put(header_text, "\r\nAccept-Encoding: identity\r\nX-GitHub-Api-Version: 2026-03-10\r\n");
    if options.token != "" { d_put(header_text, "Authorization: Bearer "); d_put(header_text, options.token); d_put(header_text, "\r\n"); }
    if options.content_type != "" { d_put(header_text, "Content-Type: "); d_put(header_text, options.content_type); d_put(header_text, "\r\n"); }
    if !header_text.ok { memory.free(agent); memory.free(server); memory.free(object); return false; }
    usize header_bytes = (header_text.length + 1) * 2;
    ptr byte method = sh28_platform_utf16(options.method);
    ptr byte headers = sh28_platform_utf16(d_buffer_text(header_text));
    if agent == null || server == null || object == null || method == null || headers == null {
        memory.free(agent); memory.free(server); memory.free(object); memory.free(method); sh39_release_wipe_free(headers, header_bytes); return false;
    }
    scope memory.free(agent); scope memory.free(server); scope memory.free(object); scope memory.free(method); scope sh39_release_wipe_free(headers, header_bytes);
    usize session = 0; usize[7] arguments = {sh28_address(agent), 0, 0, 0, 0, 0, 0};
    if !sh39_release_http_call("WinHttpOpen", reinterpret(ptr byte, &arguments), 5, session) { return false; }
    scope sh39_release_http_close(session);
    usize returned = 0; u32 protocols = 2048; u32 retries = 1;
    arguments[0] = session; arguments[1] = 84; arguments[2] = sh28_address(reinterpret(ptr byte, &protocols)); arguments[3] = 4;
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    arguments[1] = 4; arguments[2] = sh28_address(reinterpret(ptr byte, &retries));
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    usize interval = timeout; if interval > 30000 { interval = 30000; }
    arguments[1] = interval; arguments[2] = interval; arguments[3] = interval; arguments[4] = interval;
    if !sh39_release_http_call("WinHttpSetTimeouts", reinterpret(ptr byte, &arguments), 5, returned) { return false; }
    usize connection = 0;
    arguments[0] = session; arguments[1] = sh28_address(server); arguments[2] = 443; arguments[3] = 0;
    if !sh39_release_http_call("WinHttpConnect", reinterpret(ptr byte, &arguments), 4, connection) { return false; }
    scope sh39_release_http_close(connection);
    usize request = 0;
    arguments[0] = connection; arguments[1] = sh28_address(method); arguments[2] = sh28_address(object);
    arguments[3] = 0; arguments[4] = 0; arguments[5] = 0; arguments[6] = 8388608;
    if !sh39_release_http_call("WinHttpOpenRequest", reinterpret(ptr byte, &arguments), 7, request) { return false; }
    scope sh39_release_http_close(request);
    u32 redirects = 5; u32 policy = 1; if !options.redirects { policy = 0; }
    arguments[0] = request; arguments[1] = 89; arguments[2] = sh28_address(reinterpret(ptr byte, &redirects)); arguments[3] = 4;
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    arguments[1] = 88; arguments[2] = sh28_address(reinterpret(ptr byte, &policy));
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    u32 disabled = 5; if !options.redirects { disabled = 7; }
    arguments[1] = 63; arguments[2] = sh28_address(reinterpret(ptr byte, &disabled)); arguments[3] = 4;
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    u32 maximum_headers = 65536; arguments[1] = 91; arguments[2] = sh28_address(reinterpret(ptr byte, &maximum_headers));
    if !sh39_release_http_call("WinHttpSetOption", reinterpret(ptr byte, &arguments), 4, returned) { return false; }
    arguments[1] = sh28_address(headers); arguments[2] = 4294967295; arguments[3] = sh28_address(options.body);
    arguments[4] = options.body_bytes; arguments[5] = options.body_bytes; arguments[6] = 0;
    if options.body_file != "" { arguments[3] = 0; arguments[4] = 0; }
    if !sh39_release_http_call("WinHttpSendRequest", reinterpret(ptr byte, &arguments), 7, returned) { return false; }
    if options.body_file != "" {
        usize write; usize timeouts;
        status write_found = sh28_platform_symbol(library, "WinHttpWriteData", out write);
        status timing_found = sh28_platform_symbol(library, "WinHttpSetTimeouts", out timeouts);
        if !write_found.ok || !timing_found.ok { return false; }
        Sh39ReleaseWriter writer = Sh39ReleaseWriter{procedure = write, target = request, arity = 4, timeouts = timeouts, piece = 1048576};
        if !sh39_release_send_file(source_handle, options.body_bytes, options.body_sha256, writer, started, timeout) { return false; }
    }
    usize response_timeout = sh39_release_send_remaining(started, timeout); if response_timeout == 0 { return false; }
    arguments[1] = response_timeout; arguments[2] = response_timeout; arguments[3] = response_timeout; arguments[4] = response_timeout;
    if !sh39_release_http_call("WinHttpSetTimeouts", reinterpret(ptr byte, &arguments), 5, returned) { return false; }
    arguments[1] = 0;
    if !sh39_release_http_call("WinHttpReceiveResponse", reinterpret(ptr byte, &arguments), 2, returned) { return false; }
    u32 code = 0; u32 code_bytes = 4;
    arguments[1] = 536870931; arguments[2] = 0; arguments[3] = sh28_address(reinterpret(ptr byte, &code));
    arguments[4] = sh28_address(reinterpret(ptr byte, &code_bytes)); arguments[5] = 0;
    if !sh39_release_http_call("WinHttpQueryHeaders", reinterpret(ptr byte, &arguments), 6, returned) || code_bytes != 4 { return false; }
    response = cast(usize, code);
    bool accepted_status = response == options.expected_status; if options.asset_download { accepted_status = response == 200 || response == 302; }
    if !accepted_status || process.monotonic_milliseconds() - started >= timeout { return false; }
    if response == 302 { return sh39_release_location(request, location); }
    usize handle; status created = sh39_release_stream_create(target, out handle); if !created.ok { return false; }
    ptr byte buffer = memory.alloc(1048576); Sh39ReleaseHash hash = sh39_release_hash_create();
    bool complete = buffer != null && hash.ok;
    while complete {
        usize elapsed = process.monotonic_milliseconds() - started;
        if elapsed >= timeout { complete = false; break; }
        usize remaining = timeout - elapsed; if remaining > 30000 { remaining = 30000; }
        arguments[0] = request; arguments[1] = remaining; arguments[2] = remaining; arguments[3] = remaining; arguments[4] = remaining;
        if !sh39_release_http_call("WinHttpSetTimeouts", reinterpret(ptr byte, &arguments), 5, returned) { complete = false; break; }
        u32 received = 0;
        arguments[1] = sh28_address(buffer); arguments[2] = 1048576; arguments[3] = sh28_address(reinterpret(ptr byte, &received));
        if !sh39_release_http_call("WinHttpReadData", reinterpret(ptr byte, &arguments), 4, returned) || received > 1048576 { complete = false; break; }
        if received == 0 { break; }
        if cast(usize, received) > limit - length || !sh39_release_stream_write(handle, buffer, cast(usize, received)) ||
            !sh39_release_hash_update(hash, buffer, cast(usize, received)) { complete = false; break; }
        length = length + cast(usize, received);
    }
    usize[1] flush = {handle}; usize flushed = 0;
    status synced = sh39_host_call("FlushFileBuffers", reinterpret(ptr byte, &flush), 1, flushed);
    sh39_release_handle_close(handle); memory.free(buffer);
    complete = complete && synced.ok && flushed != 0 && process.monotonic_milliseconds() - started < timeout && sh39_release_hash_finish(hash, digest);
    sh39_release_hash_destroy_owner(reinterpret(ptr byte, &hash));
    if !complete { sh39_release_stream_remove(target); }
    return complete && digest.ok && digest.length == 64;
}

unsafe bool sh39_release_http_download(text host, text request_path, text target, usize limit, usize timeout,
    ref usize response, ref usize length, ref DBuffer digest) {
    response = 0; length = 0; digest.length = 0;
    if !sh39_release_http_path(host, request_path) { return false; }
    Sh39ReleaseHttpOptions options = Sh39ReleaseHttpOptions{host = host, request_path = request_path, method = "GET", token = "", content_type = "",
        body = null, body_bytes = 0, limit = limit, timeout = timeout, expected_status = 200, redirects = true, body_file = "", body_sha256 = "", asset_download = false};
    DBuffer location = d_buffer_create(1);
    bool complete = sh39_release_http_exchange(options, target, response, length, digest, location);
    d_buffer_destroy(location); return complete;
}

unsafe bool sh39_release_public_remove(text filename, bool valid) {
    bool removed = sh39_library_remove(filename);
    return removed && valid;
}

unsafe bool sh39_release_http_contract(text directory, ref DBuffer report) {
    text existing = sh39_resources_join(directory, "transport-existing.bin");
    text missing = sh39_resources_join(directory, "transport-rejected.bin");
    DBuffer original = d_buffer_create(65); DBuffer digest = d_buffer_create(65); usize response = 0; usize length = 0;
    bool created = sh39_write_new(existing, "owned transport sentinel; never replace\n");
    bool prepared = created && cli_workflow_sha256(existing, original);
    bool preserved = prepared && !sh39_release_http_download("api.github.com", "/repos/BoQsc/OpenC-Programming-Language", existing, 65536, 30000, response, length, digest) &&
        response == 0 && length == 0 && sh39_hash_matches(existing, d_buffer_text(original));
    bool policy = !sh39_release_http_download("api.github.com.evil.example", "/repos/test", missing, 65536, 30000, response, length, digest) &&
        !sh39_release_http_download("api.github.com", "/repos/test", missing, 0, 30000, response, length, digest) &&
        !sh39_release_http_download("api.github.com", "/repos/test", missing, 65536, 0, response, length, digest) &&
        !sh39_release_http_download("api.github.com", "/repos/test#fragment", missing, 65536, 30000, response, length, digest) &&
        sh39_library_attributes(missing) == 4294967295;
    bool capped = !sh39_release_http_download("api.github.com", "/repos/BoQsc/OpenC-Programming-Language/releases/tags/v1.0.0", missing, 1, 120000, response, length, digest) &&
        response == 200 && length == 0 && digest.length == 0 && sh39_library_attributes(missing) == 4294967295;
    usize cap_code = response;
    bool status_rejected = !sh39_release_http_download("api.github.com", "/repos/BoQsc/OpenC-Programming-Language/releases/tags/OpenC-SH39-absent-47d1e8e2c36a4cd6871d639e4ffb9abb", missing, 65536, 120000, response, length, digest) &&
        response == 404 && length == 0 && digest.length == 0 && sh39_library_attributes(missing) == 4294967295;
    usize missing_code = response;
    usize locked_handle; usize locked_length; status locked = sh39_release_stream_open(existing, out locked_handle, out locked_length);
    bool cleanup_rejected = false;
    if locked.ok {
        cleanup_rejected = !sh39_release_public_remove(existing, true) && sh39_hash_matches(existing, d_buffer_text(original));
        sh39_release_handle_close(locked_handle);
    }
    bool removed = false;
    if created { removed = sh39_release_public_remove(existing, false); }
    bool cleaned = created && !removed && sh39_library_attributes(existing) == 4294967295;
    bool complete = preserved && policy && capped && status_rejected && original.ok && digest.ok && cleanup_rejected && cleaned;
    d_put(report, "{\"schema\":\"openc.sh39.release_transport_contract.v1\",\"implementation_language\":\"OpenC\",\"existing_destination_preserved\":"); native_put_bool(report, preserved);
    d_put(report, ",\"untrusted_host_invalid_path_and_zero_limits_rejected\":"); native_put_bool(report, policy);
    d_put(report, ",\"real_oversized_https_body_rejected_and_partial_file_removed\":"); native_put_bool(report, capped);
    d_put(report, ",\"oversized_body_http_status\":"); d_put_usize(report, cap_code);
    d_put(report, ",\"real_http_404_rejected_without_file\":"); native_put_bool(report, status_rejected);
    d_put(report, ",\"missing_release_http_status\":"); d_put_usize(report, missing_code);
    d_put(report, ",\"owned_sentinel_removed\":"); native_put_bool(report, cleaned);
    d_put(report, ",\"locked_cleanup_failure_rejected_and_prior_failure_does_not_skip_removal\":"); native_put_bool(report, cleanup_rejected && cleaned);
    d_put(report, ",\"foreign_runtime_invoked\":false,\"qualification_claimed\":false,\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    sh28_platform_release_text(existing); sh28_platform_release_text(missing); d_buffer_destroy(original); d_buffer_destroy(digest); return complete && report.ok;
}
