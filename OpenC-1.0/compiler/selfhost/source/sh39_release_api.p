import system.io;
import system.memory;
import system.process;
import system.text;

struct Sh39ReleaseHttpOptions {
    text host; text request_path; text method; text token; text content_type;
    ptr byte body; usize body_bytes; usize limit; usize timeout; usize expected_status; bool redirects;
    text body_file; text body_sha256; bool asset_download;
}

unsafe void sh39_release_wipe_free(ptr byte data, usize bytes) {
    if data == null { return; } usize cursor = 0;
    while cursor < bytes { *(data + cursor) = cast(byte, 0); cursor = cursor + 1; }
    memory.free(data);
}

unsafe void sh39_release_secret_destroy(ptr byte owner) {
    if owner == null { return; } ref DBuffer buffer = *reinterpret(ptr DBuffer, owner);
    sh39_release_wipe_free(buffer.data, buffer.capacity); buffer.data = null; buffer.capacity = 0; buffer.length = 0; buffer.ok = false;
}

bool sh39_release_token_valid(text token) {
    usize length = text.byte_length(token); if length > 4096 { return false; } usize index = 0;
    while index < length { u8 value = byte_at_or_zero(token, index); if value <= 32 || value >= 127 { return false; } index = index + 1; }
    return true;
}

bool sh39_release_exchange_host(text host) {
    if host == "api.github.com" || host == "github.com" || host == "uploads.github.com" || host == "codeload.github.com" ||
        host == "release-assets.githubusercontent.com" || host == "objects.githubusercontent.com" { return true; }
    if !sh39_audit_suffix(host, ".blob.core.windows.net") && !sh39_audit_suffix(host, ".actions.githubusercontent.com") { return false; }
    usize cursor = 0; if text.byte_length(host) > 253 || byte_at_or_zero(host, 0) == 46 { return false; }
    while cursor < text.byte_length(host) {
        u8 value = byte_at_or_zero(host, cursor);
        if !is_digit(value) && !(value >= 97 && value <= 122) && value != 45 && value != 46 { return false; } cursor = cursor + 1;
    }
    return true;
}

unsafe bool sh39_release_exchange_policy(ref const Sh39ReleaseHttpOptions options, text target) {
    if !sh39_release_exchange_host(options.host) || !sh39_release_http_path("api.github.com", options.request_path) ||
        !sh39_release_token_valid(options.token) || options.limit == 0 || options.limit > 536870912 || options.timeout == 0 || options.timeout > 300000 ||
        options.body_bytes > 536870912 { return false; }
    if options.body_file == "" {
        if options.body_sha256 != "" || options.body_bytes > 4194304 || (options.body_bytes != 0 && options.body == null) { return false; }
    } else if options.body != null || !sh39_release_hex(options.body_sha256, 64) || native_contains(options.body_file, "\0") ||
        options.host != "uploads.github.com" || options.token == "" || options.redirects || options.method != "POST" ||
        options.expected_status != 201 || options.content_type != "application/octet-stream" || !sh39_release_upload_path(options.request_path) { return false; }
    if options.token != "" && (options.redirects || (options.host != "api.github.com" && options.host != "uploads.github.com")) { return false; }
    if options.content_type != "" && options.content_type != "application/json" && options.content_type != "application/octet-stream" { return false; }
    bool method = options.method == "GET" && (options.expected_status == 200 || options.expected_status == 302) && options.body_bytes == 0;
    if options.asset_download {
        text prefix = "/repos/BoQsc/OpenC-Programming-Language/releases/assets/";
        if !cli_has_prefix(options.request_path, prefix) { return false; }
        usize identifier; status parsed = sh39_release_uint(cli_remove_prefix(options.request_path, prefix), out identifier);
        if !parsed.ok { return false; }
        if identifier == 0 || options.host != "api.github.com" || options.method != "GET" || options.expected_status != 0 || options.redirects || options.body_bytes != 0 { return false; }
        method = true;
    }
    if options.method == "POST" || options.method == "PATCH" {
        usize expected = 201; if options.method == "PATCH" { expected = 200; }
        method = options.token != "" && options.expected_status == expected && options.content_type != "";
    }
    if options.method == "DELETE" { method = options.token != "" && options.expected_status == 204 && options.body_bytes == 0; }
    if !method { return false; }
    if options.expected_status == 302 { return !options.redirects && options.host == "api.github.com" && target == ""; }
    return target != "";
}

unsafe Sh39ReleaseHttpOptions sh39_release_api_options(text request_path) {
    return Sh39ReleaseHttpOptions{host = "api.github.com", request_path = request_path, method = "GET", token = "", content_type = "",
        body = null, body_bytes = 0, limit = 4194304, timeout = 120000, expected_status = 200, redirects = false, body_file = "", body_sha256 = "", asset_download = false};
}

unsafe bool sh39_release_api_policy_contracts() {
    Sh39ReleaseHttpOptions options = sh39_release_api_options("/repos/BoQsc/OpenC-Programming-Language");
    bool valid = sh39_release_exchange_policy(options, "owned-response");
    options.token = "fixture-not-a-credential"; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.redirects = true; valid = !sh39_release_exchange_policy(options, "owned-response") && valid; options.redirects = false;
    options.host = "uploads.github.com"; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.host = "evil.example.blob.core.windows.net"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.token = ""; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.host = "api.github.com.evil.example"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.host = "api.github.com"; options.token = "invalid\r\nInjected: value"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.token = "contains space"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.token = ""; options.method = "POST"; options.expected_status = 201; options.content_type = "application/json";
    valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.token = "fixture-not-a-credential"; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.method = "PATCH"; options.expected_status = 200; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.method = "DELETE"; options.expected_status = 204; options.content_type = ""; valid = sh39_release_exchange_policy(options, "owned-response") && valid;
    options.method = "GET"; options.expected_status = 302; valid = sh39_release_exchange_policy(options, "") && valid;
    valid = !sh39_release_exchange_policy(options, "must-not-be-a-redirect-file") && valid;
    options.redirects = true; valid = !sh39_release_exchange_policy(options, "") && valid; options.redirects = false;
    options.token = ""; options.expected_status = 200; options.method = "TRACE"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.method = "GET"; options.body_bytes = 1; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.body_bytes = 0; options.limit = 0; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.limit = 536870913; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.limit = 4194304; options.timeout = 0; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.timeout = 120000; options.request_path = "/repo#fragment"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    options.request_path = "/repo\\invalid"; valid = !sh39_release_exchange_policy(options, "owned-response") && valid;
    return valid && !sh39_release_exchange_host("a.blob.core.windows.net.evil.example") && !sh39_release_exchange_host("user@a.blob.core.windows.net") &&
        !sh39_release_token_valid("embedded\0zero");
}

unsafe i32 sh39_release_api_check_command() {
    if process.argument_count() != 3 || !cli_has_prefix(process.argument(2), "--output=") { return 64; }
    text output = cli_remove_prefix(process.argument(2), "--output=");
    if output == "" || sh39_library_attributes(output) != 4294967295 || !sh39_library_mkdir(output) { return 1; }
    DBuffer image = d_buffer_create(65); DBuffer digest = d_buffer_create(65); DBuffer location = d_buffer_create(16385);
    ptr byte location_owner = reinterpret(ptr byte, &location); scope sh39_release_secret_destroy(location_owner);
    bool identified = cli_workflow_sha256(process.executable_path(), image); bool policies = sh39_release_api_policy_contracts();
    Sh39ReleaseHttpOptions options = sh39_release_api_options("/repos/BoQsc/OpenC-Programming-Language");
    text metadata = sh39_library_join(output, "repository.json"); usize response = 0; usize bytes = 0;
    bool received = sh39_release_http_exchange(options, metadata, response, bytes, digest, location);
    DBuffer json = sh39_library_read(metadata, 4194304);
    bool anonymous = received && response == 200 && json.ok && sh39_release_object(d_buffer_text(json), "", 0) &&
        sh39_library_field(d_buffer_text(json), "full_name") == "BoQsc/OpenC-Programming-Language"; d_buffer_destroy(json);
    usize metadata_code = response; usize metadata_bytes = bytes;
    options.token = "OpenC-SH39-intentionally-invalid-credential"; text rejected_path = sh39_library_join(output, "must-not-exist.json");
    bool rejected = !sh39_release_http_exchange(options, rejected_path, response, bytes, digest, location) && response == 401 &&
        bytes == 0 && digest.length == 0 && sh39_library_attributes(rejected_path) == 4294967295;
    usize auth_code = response; options.token = ""; options.request_path = "/repos/BoQsc/OpenC-Programming-Language/zipball/master"; options.expected_status = 302;
    bool redirect = sh39_release_http_exchange(options, "", response, bytes, digest, location) && response == 302 && bytes == 0 && digest.length == 0 &&
        cli_has_prefix(d_buffer_text(location), "https://codeload.github.com/BoQsc/OpenC-Programming-Language/");
    bool immutable = identified && sh39_hash_matches(process.executable_path(), d_buffer_text(image));
    bool complete = policies && anonymous && rejected && redirect && immutable;
    DBuffer report = d_buffer_create(16384);
    d_put(report, "{\"schema\":\"openc.sh39.release_api_contract.v1\",\"implementation_language\":\"OpenC\",\"http_api_version\":\"2026-03-10\",\"scope\":\"read-only-transport-and-policy-not-hosted-provenance-or-publication\",\"executing_tool_sha256\":");
    cli_json_text(report, d_buffer_text(image)); d_put(report, ",\"policy_contracts\":"); native_put_bool(report, policies);
    d_put(report, ",\"real_anonymous_repository_get\":"); native_put_bool(report, anonymous);
    d_put(report, ",\"anonymous_http_status\":"); d_put_usize(report, metadata_code);
    d_put(report, ",\"anonymous_response_bytes\":"); d_put_usize(report, metadata_bytes);
    d_put(report, ",\"real_invalid_bearer_rejected_without_response_file\":"); native_put_bool(report, rejected);
    d_put(report, ",\"invalid_bearer_http_status\":"); d_put_usize(report, auth_code);
    d_put(report, ",\"real_302_location_received_without_automatic_follow\":"); native_put_bool(report, redirect);
    d_put(report, ",\"redirect_http_status\":"); d_put_usize(report, response);
    d_put(report, ",\"compiler_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"credential_environment_read\":false,\"publication_attempted\":false,\"mutating_http_request_sent\":false,\"qualification_claimed\":false,\"status\":");
    sh39_put_status(report, complete); d_put(report, "}\n");
    text report_path = sh39_library_join(output, "report.json"); bool written = report.ok && sh39_write_new(report_path, d_buffer_text(report));
    io.print(d_buffer_text(report)); d_buffer_destroy(report); d_buffer_destroy(image); d_buffer_destroy(digest);
    sh28_platform_release_text(metadata); sh28_platform_release_text(rejected_path); sh28_platform_release_text(report_path);
    if complete && written { return 0; } return 1;
}

unsafe bool sh39_release_location(usize request, ref DBuffer location) {
    ptr byte buffer = memory.alloc(32770); if buffer == null { return false; }
    usize bytes = 32770; scope sh39_release_wipe_free(buffer, bytes);
    u32 available = 32768; usize returned = 0;
    usize[6] arguments = {request, 33, 0, sh28_address(buffer), sh28_address(reinterpret(ptr byte, &available)), 0};
    if !sh39_release_http_call("WinHttpQueryHeaders", reinterpret(ptr byte, &arguments), 6, returned) || available == 0 || available > 32768 || (available & 1) != 0 { return false; }
    usize cursor = 0;
    while cursor < cast(usize, available) {
        usize value = sh39_host_number(buffer, cursor, 2);
        if value <= 32 || value >= 127 || value == 35 || value == 92 { return false; }
        d_put_byte(location, cast(u8, value)); cursor = cursor + 2;
    }
    return location.ok && location.length > 8 && cli_has_prefix(d_buffer_text(location), "https://");
}
