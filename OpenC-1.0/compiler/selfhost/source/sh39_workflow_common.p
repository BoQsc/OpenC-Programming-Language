import system.file;
import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

struct Sh39Options {
    text root;
    text output;
    text seed;
    text seed_hash;
    text compiler;
    text baseline;
    text source_project;
    text network_profile;
    text git_executable;
    text freeze;
    text bootstrap;
    text gate;
    bool freeze_only;
    bool inventory_only;
}

unsafe Sh39Options sh39_options() {
    return Sh39Options{root = process.current_directory(), output = "", seed = "", seed_hash = "",
        compiler = cli_self_executable(), baseline = "", source_project = "", network_profile = "", git_executable = "", freeze = "", bootstrap = "", gate = "", freeze_only = false, inventory_only = false};
}

unsafe text sh39_workflow_join(text left, text right) {
    bool rooted = byte_at_or_zero(right, 0) == 47 || byte_at_or_zero(right, 0) == 92 ||
        (text.byte_length(right) >= 3 && byte_at_or_zero(right, 1) == 58 &&
            (byte_at_or_zero(right, 2) == 47 || byte_at_or_zero(right, 2) == 92));
    DBuffer result = d_buffer_create(text.byte_length(left) + text.byte_length(right) + 2);
    if !rooted && left != "" {
        d_put(result, left);
        u8 last = byte_at_or_zero(left, text.byte_length(left) - 1);
        if right != "" && last != 47 && last != 92 { d_put(result, "/"); }
    }
    d_put(result, right);
    return d_buffer_text(result);
}

unsafe void sh39_workflow_release_owned(text value, bool owned) {
    if owned { sh28_platform_release_text(value); }
}

unsafe void sh39_workflow_put_i32(ref DBuffer target, i32 value) {
    if value < 0 { d_put(target, "-"); d_put_usize(target, cast(usize, -cast(i64, value))); }
    else { d_put_usize(target, cast(usize, value)); }
}

bool sh39_digest_valid(text value) {
    if text.byte_length(value) != 64 { return false; }
    usize index = 0;
    while index < 64 {
        u8 digit = byte_at_or_zero(value, index);
        if !(digit >= 48 && digit <= 57) && !(digit >= 97 && digit <= 102) { return false; }
        index = index + 1;
    }
    return true;
}

bool sh39_relative_safe(text value) {
    usize length = text.byte_length(value);
    if length == 0 || length > 24000 || byte_at_or_zero(value, 0) == 47 { return false; }
    usize segment = 0;
    usize index = 0;
    while index <= length {
        u8 octet = byte_at_or_zero(value, index);
        if index == length || octet == 47 {
            usize size = index - segment;
            if size == 0 || span_equals_ascii(value, segment, size, ".") ||
                span_equals_ascii(value, segment, size, "..") { return false; }
            segment = index + 1;
        } else if octet < 32 || octet == 92 || octet == 58 || octet == 34 ||
            octet == 42 || octet == 63 || octet == 124 { return false; }
        index = index + 1;
    }
    return true;
}

unsafe bool sh39_parse_options(ref Sh39Options options) {
    options.root = process.current_directory();
    options.output = "";
    options.seed = "";
    options.seed_hash = "";
    options.compiler = cli_self_executable();
    options.baseline = "";
    options.source_project = "";
    options.network_profile = "";
    options.git_executable = "";
    options.freeze = "";
    options.bootstrap = "";
    options.gate = "";
    options.freeze_only = false;
    options.inventory_only = false;
    usize seen = 0;
    usize index = 2;
    while index < process.argument_count() {
        text value = process.argument(index);
        if cli_has_prefix(value, "--root=") && (seen & 1) == 0 {
            options.root = cli_remove_prefix(value, "--root=");
            seen = seen | 1;
        } else if cli_has_prefix(value, "--output=") && (seen & 2) == 0 {
            options.output = cli_remove_prefix(value, "--output=");
            seen = seen | 2;
        } else if cli_has_prefix(value, "--seed=") && (seen & 4) == 0 {
            options.seed = cli_remove_prefix(value, "--seed=");
            seen = seen | 4;
        } else if cli_has_prefix(value, "--seed-sha256=") && (seen & 8) == 0 {
            options.seed_hash = cli_remove_prefix(value, "--seed-sha256=");
            seen = seen | 8;
        } else if cli_has_prefix(value, "--compiler=") && (seen & 16) == 0 {
            options.compiler = cli_remove_prefix(value, "--compiler=");
            seen = seen | 16;
        } else if cli_has_prefix(value, "--source-freeze=") && (seen & 32) == 0 {
            options.freeze = cli_remove_prefix(value, "--source-freeze=");
            seen = seen | 32;
        } else if cli_has_prefix(value, "--bootstrap-report=") && (seen & 64) == 0 {
            options.bootstrap = cli_remove_prefix(value, "--bootstrap-report=");
            seen = seen | 64;
        } else if cli_has_prefix(value, "--gate=") && (seen & 128) == 0 {
            options.gate = cli_remove_prefix(value, "--gate=");
            seen = seen | 128;
        } else if cli_has_prefix(value, "--baseline=") && (seen & 256) == 0 {
            options.baseline = cli_remove_prefix(value, "--baseline=");
            seen = seen | 256;
        } else if cli_has_prefix(value, "--source-project=") && (seen & 512) == 0 {
            options.source_project = cli_remove_prefix(value, "--source-project=");
            seen = seen | 512;
        } else if cli_has_prefix(value, "--load-profile=") && (seen & 1024) == 0 {
            options.network_profile = cli_remove_prefix(value, "--load-profile="); seen = seen | 1024;
        } else if cli_has_prefix(value, "--git-exe=") && (seen & 2048) == 0 {
            options.git_executable = cli_remove_prefix(value, "--git-exe="); seen = seen | 2048;
        } else if value == "--freeze-source" && !options.freeze_only {
            options.freeze_only = true;
        } else if value == "--inventory" && !options.inventory_only {
            options.inventory_only = true;
        } else { return false; }
        index = index + 1;
    }
    if options.root == "" || options.output == "" || ((seen & 4) != 0) != ((seen & 8) != 0) ||
        ((seen & 128) != 0 && options.gate == "") { return false; }
    options.root = sh39_workflow_absolute(options.root);
    options.output = sh39_workflow_absolute(options.output);
    options.compiler = sh39_workflow_absolute(options.compiler);
    if (seen & 4) != 0 { options.seed = sh39_workflow_absolute(options.seed); if options.seed == "" { return false; } }
    if (seen & 32) != 0 { options.freeze = sh39_workflow_absolute(options.freeze); if options.freeze == "" { return false; } }
    if (seen & 64) != 0 { options.bootstrap = sh39_workflow_absolute(options.bootstrap); if options.bootstrap == "" { return false; } }
    if (seen & 256) != 0 { options.baseline = sh39_workflow_absolute(options.baseline); if options.baseline == "" { return false; } }
    if (seen & 512) != 0 {
        if process.argument(1) != "qualify" || options.gate == "" { return false; }
        options.source_project = sh39_workflow_absolute(options.source_project); if options.source_project == "" { return false; }
    }
    if (seen & 1024) != 0 {
        if process.argument(1) != "qualify" && process.argument(1) != "workflow" { return false; }
        options.network_profile = sh39_workflow_absolute(options.network_profile); if options.network_profile == "" { return false; }
    }
    if (seen & 2048) != 0 {
        if process.argument(1) != "workflow" || options.git_executable == "" { return false; }
        options.git_executable = sh39_workflow_absolute(options.git_executable); if options.git_executable == "" { return false; }
    }
    return options.root != "" && options.output != "" && options.compiler != "";
}

unsafe text sh39_workflow_absolute(text value) {
    usize index = 0;
    if value == "" || text.byte_length(value) > 24000 { return ""; }
    while index < text.byte_length(value) {
        u8 token = byte_at_or_zero(value, index);
        if token < 32 || token == 34 || token == 42 || token == 63 || token == 124 || token == 60 || token == 62 { return ""; }
        index = index + 1;
    }
    usize library;
    status opened = sh28_platform_library_open("kernel32.dll", out library);
    if !opened.ok { return ""; }
    scope sh28_platform_library_close(library);
    usize procedure;
    status found = sh28_platform_symbol(library, "GetFullPathNameW", out procedure);
    if !found.ok { return ""; }
    ptr byte wide = sh28_platform_utf16(value);
    if wide == null { return ""; }
    scope memory.free(wide);
    ptr byte result = memory.alloc(65536);
    ptr byte arguments = memory.alloc(32);
    if result == null || arguments == null { memory.free(result); memory.free(arguments); return ""; }
    scope memory.free(result); scope memory.free(arguments);
    write_usize(arguments, 0, sh28_platform_word(wide)); write_usize(arguments, 8, 32768);
    write_usize(arguments, 16, sh28_platform_word(result)); write_usize(arguments, 24, 0);
    usize units = sh28_platform_call(procedure, arguments, 4);
    if units == 0 || units >= 32768 { return ""; }
    Sh28Bytes decoded = sh28_bytes(units * 4 + 1); sh28_from_wide(decoded, result, units);
    if !decoded.ok { sh28_free(decoded); return ""; }
    index = 0;
    while index < decoded.length {
        if cast(u8, *(decoded.data + index)) == 92 { *(decoded.data + index) = cast(byte, 47); }
        index = index + 1;
    }
    return sh28_view(decoded);
}

unsafe bool sh39_json_value(text source, ref JsonState state, usize depth) {
    if depth > 64 { state.failed = true; return false; }
    project_json_skip_space(source, state);
    u8 first = byte_at_or_zero(source, state.cursor);
    if first == 34 {
        project_json_string(source, state);
        return !state.failed;
    }
    if first == 123 || first == 91 {
        state.cursor = state.cursor + 1;
        project_json_skip_space(source, state);
        u8 close = 93;
        if first == 123 { close = 125; }
        if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
        while !state.failed {
            if first == 123 {
                TextSpan key = project_json_string(source, state);
                if state.failed || key.length == 0 { return false; }
                if !project_json_take(source, state, 58) { return false; }
            }
            if !sh39_json_value(source, state, depth + 1) { return false; }
            project_json_skip_space(source, state);
            if byte_at_or_zero(source, state.cursor) == close { state.cursor = state.cursor + 1; return true; }
            if !project_json_take(source, state, 44) { return false; }
            project_json_skip_space(source, state);
        }
        return false;
    }
    text literal = "";
    if first == 116 { literal = "true"; }
    if first == 102 { literal = "false"; }
    if first == 110 { literal = "null"; }
    if literal != "" {
        if !starts_with_ascii(source, state.cursor, literal) { state.failed = true; return false; }
        state.cursor = state.cursor + text.byte_length(literal);
        return true;
    }
    if first == 45 { state.cursor = state.cursor + 1; }
    usize start = state.cursor;
    if byte_at_or_zero(source, state.cursor) == 48 { state.cursor = state.cursor + 1; }
    else {
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
    }
    if state.cursor == start { state.failed = true; return false; }
    if byte_at_or_zero(source, state.cursor) == 46 {
        state.cursor = state.cursor + 1;
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    if byte_at_or_zero(source, state.cursor) == 101 || byte_at_or_zero(source, state.cursor) == 69 {
        state.cursor = state.cursor + 1;
        if byte_at_or_zero(source, state.cursor) == 43 || byte_at_or_zero(source, state.cursor) == 45 { state.cursor = state.cursor + 1; }
        start = state.cursor;
        while byte_at_or_zero(source, state.cursor) >= 48 && byte_at_or_zero(source, state.cursor) <= 57 {
            state.cursor = state.cursor + 1;
        }
        if state.cursor == start { state.failed = true; return false; }
    }
    return true;
}

unsafe bool sh39_json_valid(text source) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !sh39_json_value(source, state, 0) { return false; }
    project_json_skip_space(source, state);
    return !state.failed && state.cursor == text.byte_length(source);
}

unsafe text sh39_json_field(text source, text name) {
    JsonState state = JsonState{cursor = 0, failed = false};
    if !project_json_take(source, state, 123) { return ""; }
    text result = "";
    bool found = false;
    project_json_skip_space(source, state);
    while byte_at_or_zero(source, state.cursor) != 125 && !state.failed {
        TextSpan key = project_json_string(source, state);
        text spelling = project_slice(source, key.start, key.length);
        if cli_contains_byte(spelling, 92) { return ""; }
        if !project_json_take(source, state, 58) { return ""; }
        project_json_skip_space(source, state);
        usize start = state.cursor;
        if !sh39_json_value(source, state, 1) { return ""; }
        if spelling == name {
            if found { return ""; }
            found = true;
            result = project_slice(source, start, state.cursor - start);
        }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 125 { break; }
        if !project_json_take(source, state, 44) { return ""; }
    }
    if !project_json_take(source, state, 125) { return ""; }
    project_json_skip_space(source, state);
    if state.failed || state.cursor != text.byte_length(source) { return ""; }
    return result;
}

unsafe bool sh39_json_string(text raw, ref DBuffer output) {
    output.length = 0;
    if text.byte_length(raw) < 2 || byte_at_or_zero(raw, 0) != 34 || byte_at_or_zero(raw, text.byte_length(raw) - 1) != 34 { return false; }
    usize cursor = 1;
    usize end = text.byte_length(raw) - 1;
    while cursor < end {
        u8 token = byte_at_or_zero(raw, cursor);
        if token < 32 || token == 34 { return false; }
        if token != 92 { d_put_byte(output, token); cursor = cursor + 1; }
        else {
            cursor = cursor + 1;
            if cursor >= end { return false; }
            token = byte_at_or_zero(raw, cursor);
            if token == 117 {
                if cursor + 4 >= end { return false; }
                usize scalar = sh39_json_quad(raw, cursor + 1);
                if scalar > 65535 { return false; }
                cursor = cursor + 5;
                if scalar >= 55296 && scalar <= 56319 {
                    if cursor + 5 >= end || byte_at_or_zero(raw, cursor) != 92 || byte_at_or_zero(raw, cursor + 1) != 117 { return false; }
                    usize low = sh39_json_quad(raw, cursor + 2);
                    if low < 56320 || low > 57343 { return false; }
                    scalar = 65536 + (scalar - 55296) * 1024 + low - 56320;
                    cursor = cursor + 6;
                } else if scalar >= 56320 && scalar <= 57343 { return false; }
                if !lsp_put_utf8(output, scalar) { return false; }
            } else {
                if token == 98 { d_put_byte(output, 8); }
                else if token == 102 { d_put_byte(output, 12); }
                else if token == 110 { d_put_byte(output, 10); }
                else if token == 114 { d_put_byte(output, 13); }
                else if token == 116 { d_put_byte(output, 9); }
                else if token == 34 || token == 92 || token == 47 { d_put_byte(output, token); }
                else { return false; }
                cursor = cursor + 1;
            }
        }
    }
    return output.ok;
}

usize sh39_json_quad(text source, usize cursor) {
    usize result = 0;
    usize index = 0;
    while index < 4 {
        usize digit = lsp_hex_value(byte_at_or_zero(source, cursor + index));
        if digit > 15 { return 65536; }
        result = result * 16 + digit; index = index + 1;
    }
    return result;
}

unsafe text sh39_decoded_field(text source, text name) {
    text raw = sh39_json_field(source, name);
    DBuffer decoded = d_buffer_create(text.byte_length(raw) + 1);
    if !sh39_json_string(raw, decoded) { d_buffer_destroy(decoded); return d_buffer_text(decoded); }
    return d_buffer_text(decoded);
}

unsafe bool sh39_decoded_field_contracts() {
    usize before = compiler_live_allocation_bytes();
    text[8] invalid = {"{}", "{\"value\":null}", "{\"value\":true}", "{\"value\":7}",
        "{\"value\":[]}", "{\"value\":{}}", "{\"value\":\"a\",\"value\":\"b\"}", "{\"value\":\"bad\\q\"}"};
    usize index = 0;
    while index < 8 {
        text value = sh39_decoded_field(invalid[index], "value");
        if text.byte_length(value) != 0 || memory.load_usize(reinterpret(ptr byte, &value)) != 0 { return false; }
        sh28_platform_release_text(value); index = index + 1;
    }
    text empty = sh39_decoded_field("{\"value\":\"\"}", "value");
    bool valid = text.byte_length(empty) == 0;
    sh28_platform_release_text(empty);
    text ordinary = sh39_decoded_field("{\"value\":\"abc\"}", "value");
    valid = ordinary == "abc" && valid; sh28_platform_release_text(ordinary);
    return valid && compiler_live_allocation_bytes() == before;
}

unsafe bool sh39_controller_contract_tests() {
    if !sh39_decoded_field_contracts() { return false; }
    return sh39_json_valid("{\"status\":\"PASS\",\"partial\":false,\"rows\":[1,2,3]}") &&
        !sh39_json_valid("{\"status\":\"PASS\",}") &&
        !sh39_json_valid("{\"rows\":[1,]}") &&
        !sh39_json_valid("{\"value\":01}") &&
        !sh39_json_valid("{\"value\":NaN}") &&
        !sh39_json_valid("{\"value\":true} trailing") &&
        sh39_json_field("{\"status\":\"PASS\",\"status\":\"FAIL\"}", "status") == "" &&
        sh39_json_field("{\"nested\":{\"status\":\"PASS\"},\"status\":\"FAIL\"}", "status") == "\"FAIL\"" &&
        sh39_json_integer("{\"count\":18446744073709551616}", "count") == ~cast(usize, 0) &&
        sh39_relative_safe("compiler/selfhost/source/main.p") &&
        !sh39_relative_safe("source/../main.p") && !sh39_relative_safe("C:/source.p") &&
        !sh39_relative_safe("source\\main.p") &&
        sh39_digest_valid("96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7") &&
        !sh39_digest_valid("96F9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7");
}

unsafe usize sh39_json_integer(text source, text name) {
    text raw = sh39_json_field(source, name);
    usize index = 0;
    usize result = 0;
    if raw == "" { return ~cast(usize, 0); }
    while index < text.byte_length(raw) {
        u8 digit = byte_at_or_zero(raw, index);
        if digit < 48 || digit > 57 || result > (~cast(usize, 0) - 9) / 10 { return ~cast(usize, 0); }
        result = result * 10 + cast(usize, digit - 48);
        index = index + 1;
    }
    return result;
}

unsafe bool sh39_hash_matches(text filename, text expected) {
    DBuffer hash = d_buffer_create(65);
    bool passed = sh39_digest_valid(expected) && cli_workflow_sha256(filename, hash) && d_buffer_text(hash) == expected;
    d_buffer_destroy(hash);
    return passed;
}

unsafe bool sh39_write_new(text filename, text contents) {
    DBuffer bytes = d_buffer_create(text.byte_length(contents) + 1);
    d_put(bytes, contents);
    status written = cli_cache_write_exclusive(filename, bytes.data, bytes.length);
    bool passed = bytes.ok && written.ok;
    d_buffer_destroy(bytes);
    return passed;
}

unsafe void sh39_put_status(ref DBuffer output, bool passed) {
    if passed { d_put(output, "\"PASS\""); } else { d_put(output, "\"FAIL\""); }
}
