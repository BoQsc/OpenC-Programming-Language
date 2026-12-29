import system.io;
import system.memory;
import system.path;
import system.text;

struct Sh39Resource {
    DBuffer logical;
    DBuffer origin;
    DBuffer raw;
    DBuffer packed;
    DBuffer digest;
    DBuffer packed_digest;
}

struct Sh39ResourceBundle {
    ptr byte entries;
    usize count;
    usize decoded;
    usize packed;
    usize literals;
    DBuffer sdk;
    usize modules;
}

usize sh39_resources_max_count() { return 192; }
usize sh39_resources_max_decoded() { return 3145728; }
usize sh39_resources_max_packed() { return 1048576; }

unsafe void sh39_resources_destroy(ref Sh39ResourceBundle bundle) {
    usize index = 0;
    while index < bundle.count {
        ref Sh39Resource entry = *reinterpret(ptr Sh39Resource, bundle.entries + index * size_of(Sh39Resource));
        d_buffer_destroy(entry.logical); d_buffer_destroy(entry.origin);
        d_buffer_destroy(entry.raw); d_buffer_destroy(entry.packed);
        d_buffer_destroy(entry.digest); d_buffer_destroy(entry.packed_digest);
        index = index + 1;
    }
    memory.free(bundle.entries); d_buffer_destroy(bundle.sdk); bundle.count = 0;
}

unsafe void sh39_resources_destroy_owner(ptr byte owner) {
    ref Sh39ResourceBundle bundle = *reinterpret(ptr Sh39ResourceBundle, owner);
    sh39_resources_destroy(bundle);
}

unsafe bool sh39_resources_add(ref Sh39ResourceBundle bundle, text logical, text origin, ptr byte raw, usize length) {
    if bundle.entries == null || bundle.count >= sh39_resources_max_count() || length > 262144 ||
        !starts_with_ascii(logical, 0, "@openc/") ||
        !sh39_resources_relative(project_slice(logical, 7, text.byte_length(logical) - 7)) { return false; }
    usize index = 0;
    while index < bundle.count {
        ref Sh39Resource prior = *reinterpret(ptr Sh39Resource, bundle.entries + index * size_of(Sh39Resource));
        if d_buffer_text(prior.logical) == logical { return false; }
        index = index + 1;
    }
    ref Sh39Resource entry = *reinterpret(ptr Sh39Resource, bundle.entries + bundle.count * size_of(Sh39Resource));
    entry = Sh39Resource{
        logical = d_buffer_create(text.byte_length(logical) + 1),
        origin = d_buffer_create(text.byte_length(origin) + 1),
        raw = d_buffer_create(length + 1), packed = d_buffer_create(length + length / 128 + 16),
        digest = d_buffer_create(65), packed_digest = d_buffer_create(65)
    };
    bundle.count = bundle.count + 1;
    if entry.logical.data == null || entry.origin.data == null || entry.raw.data == null ||
        entry.packed.data == null || entry.digest.data == null || entry.packed_digest.data == null { return false; }
    d_put(entry.logical, logical); d_put(entry.origin, origin); d_put_raw(entry.raw, raw, length);
    if !sh39_resources_compress_compact(entry.raw.data, entry.raw.length, entry.packed) { return false; }
    DBuffer decoded = d_buffer_create(length + 1);
    ptr byte decoded_owner = reinterpret(ptr byte, &decoded); scope d_buffer_destroy_owner(decoded_owner);
    if !sh39_resources_decompress(entry.packed.data, entry.packed.length, length, decoded) ||
        d_buffer_text(decoded) != d_buffer_text(entry.raw) { return false; }
    winmd_sha256_hex(entry.raw.data, entry.raw.length, entry.digest);
    winmd_sha256_hex(entry.packed.data, entry.packed.length, entry.packed_digest);
    bundle.decoded = bundle.decoded + length;
    bundle.packed = bundle.packed + entry.packed.length;
    bundle.literals = bundle.literals + 5 + 5 * ((entry.packed.length + 3) / 4);
    return entry.logical.ok && entry.origin.ok && entry.raw.ok && entry.digest.ok && entry.packed_digest.ok;
}

unsafe bool sh39_resources_add_text(ref Sh39ResourceBundle bundle, text logical, text origin, text value) {
    DBuffer raw = d_buffer_create(text.byte_length(value) + 1);
    ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    if raw.data == null { return false; }
    d_put(raw, value);
    return sh39_resources_add(bundle, logical, origin, raw.data, raw.length);
}

unsafe bool sh39_resources_add_file(ref Sh39ResourceBundle bundle, text root, text logical, text origin) {
    DBuffer input = d_buffer_create(262148); DBuffer raw = d_buffer_create(262145);
    ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner); ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    if input.data == null || raw.data == null || !sh39_resources_read(root, origin, 262147, input) ||
        !sh39_resources_normalize(input, raw) { return false; }
    return sh39_resources_add(bundle, logical, origin, raw.data, raw.length);
}

unsafe bool sh39_resources_add_reference_file(ref Sh39ResourceBundle bundle, text root, text object, text logical, text origin) {
    DBuffer input = d_buffer_create(262148); DBuffer raw = d_buffer_create(262145);
    DBuffer expected = d_buffer_create(65); DBuffer digest = d_buffer_create(65);
    ptr byte input_owner = reinterpret(ptr byte, &input); scope d_buffer_destroy_owner(input_owner);
    ptr byte raw_owner = reinterpret(ptr byte, &raw); scope d_buffer_destroy_owner(raw_owner);
    ptr byte expected_owner = reinterpret(ptr byte, &expected); scope d_buffer_destroy_owner(expected_owner);
    ptr byte digest_owner = reinterpret(ptr byte, &digest); scope d_buffer_destroy_owner(digest_owner);
    if input.data == null || raw.data == null || expected.data == null || digest.data == null ||
        !sh39_resources_read(root, origin, 262147, input) || !sh39_resources_string(object, "sha256", expected) { return false; }
    winmd_sha256_hex(input.data, input.length, digest);
    if d_buffer_text(digest) != d_buffer_text(expected) {
        io.error("stale SH-29 reference input; regenerate reference stage first: "); io.error(origin); io.error("\n"); return false;
    }
    if !sh39_resources_normalize(input, raw) { return false; }
    return sh39_resources_add(bundle, logical, origin, raw.data, raw.length);
}



unsafe bool sh39_resources_reference(ref Sh39ResourceBundle bundle, text root) {
    DBuffer manifest = d_buffer_create(1048576);
    ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    if manifest.data == null || !sh39_resources_read(root, "docs/reference/sh29_manifest.json", 1048575, manifest) { return false; }
    text source = d_buffer_text(manifest);
    TextSpan resources = sh39_resources_field(source, "resources");
    if resources.length == 0 { return false; }
    JsonState state = JsonState{cursor = resources.start, failed = false};
    if !project_json_take(source, state, 91) { return false; }
    while !state.failed {
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 93 { return true; }
        usize start = state.cursor; project_json_skip_value(source, state);
        if state.failed { return false; }
        text object = project_slice(source, start, state.cursor - start);
        DBuffer logical = d_buffer_create(2048); DBuffer origin = d_buffer_create(2048);
        bool valid = logical.data != null && origin.data != null &&
            sh39_resources_string(object, "virtual_path", logical) && sh39_resources_string(object, "path", origin) &&
            starts_with_ascii(d_buffer_text(logical), 0, "@openc/docs/") &&
            starts_with_ascii(d_buffer_text(origin), 0, "docs/reference/sh29/resources/") &&
            sh39_resources_add_reference_file(bundle, root, object, d_buffer_text(logical), d_buffer_text(origin));
        d_buffer_destroy(logical); d_buffer_destroy(origin);
        if !valid { return false; }
        project_json_skip_space(source, state);
        if byte_at_or_zero(source, state.cursor) == 93 { return true; }
        if !project_json_take(source, state, 44) { return false; }
    }
    return false;
}

unsafe bool sh39_resources_collect(ref Sh39ResourceBundle bundle, text root) {
    if !sh39_resources_sdk_load(bundle, root) { return false; }
    if !sh39_resources_add_file(bundle, root, "@openc/standard/core/metadata/OpenC_Core_Rule_Index.json", "standard/core/metadata/OpenC_Core_Rule_Index.json") ||
        !sh39_resources_add_file(bundle, root, "@openc/standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json", "standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json") ||
        !sh39_resources_add_file(bundle, root, "@openc/conformance/fixtures/NATIVE_PLAN.tsv", "conformance/fixtures/NATIVE_PLAN.tsv") ||
        !sh39_resources_add_text(bundle, "@openc/help/workbench.txt", "generator:HELP", sh39_resources_help()) ||
        !sh39_resources_add_text(bundle, "@openc/templates/console/main.p", "generator:console", sh39_resources_console()) ||
        !sh39_resources_add_text(bundle, "@openc/templates/script/main.p", "generator:script", sh39_resources_script()) ||
        !sh39_resources_add_text(bundle, "@openc/templates/window/main.p", "generator:window", sh39_resources_window()) ||
        !sh39_resources_add_text(bundle, "@openc/templates/script/task.p", "generator:script-task", sh39_resources_script_task()) { return false; }
    usize kind = 0;
    while kind < 3 {
        text name = "console";
        if kind == 1 { name = "script"; }
        if kind == 2 { name = "window"; }
        DBuffer project = d_buffer_create(16384); DBuffer logical = d_buffer_create(1024); DBuffer origin = d_buffer_create(1024);
        sh39_resources_project(bundle, project, name);
        d_put(logical, "@openc/templates/"); d_put(logical, name); d_put(logical, "/openc.project.json");
        d_put(origin, "generator:project:"); d_put(origin, name);
        bool added = project.ok && sh39_resources_add_text(bundle, d_buffer_text(logical), d_buffer_text(origin), d_buffer_text(project));
        d_buffer_destroy(project); d_buffer_destroy(logical); d_buffer_destroy(origin);
        if !added { return false; }
        kind = kind + 1;
    }
    return sh39_resources_reference(bundle, root);
}

bool sh39_resources_less(text left, text right) {
    usize index = 0;
    while index < text.byte_length(left) && index < text.byte_length(right) {
        u8 first = byte_at_or_zero(left, index); u8 second = byte_at_or_zero(right, index);
        if first != second { return first < second; }
        index = index + 1;
    }
    return text.byte_length(left) < text.byte_length(right);
}

unsafe void sh39_resources_sort(ref Sh39ResourceBundle bundle) {
    usize index = 1;
    while index < bundle.count {
        usize cursor = index;
        while cursor > 0 {
            ref Sh39Resource current = *reinterpret(ptr Sh39Resource, bundle.entries + cursor * size_of(Sh39Resource));
            ref Sh39Resource prior = *reinterpret(ptr Sh39Resource, bundle.entries + (cursor - 1) * size_of(Sh39Resource));
            if !sh39_resources_less(d_buffer_text(current.logical), d_buffer_text(prior.logical)) { break; }
            Sh39Resource saved = current; current = prior; prior = saved;
            cursor = cursor - 1;
        }
        index = index + 1;
    }
}

unsafe i32 sh39_resources_command() {
    text root = "."; bool check = false;
    if !sh39_resources_options(root, check) {
        io.error("usage: openc tool resources [--root=ROOT] [--check]\n"); return 64;
    }
    Sh39ResourceBundle bundle = Sh39ResourceBundle{entries = memory.alloc(sh39_resources_max_count() * size_of(Sh39Resource)), count = 0, decoded = 0, packed = 0, literals = 0, sdk = d_buffer_create(32768), modules = 0};
    ptr byte bundle_owner = reinterpret(ptr byte, &bundle); scope sh39_resources_destroy_owner(bundle_owner);
    if !sh39_resources_collect(bundle, root) { io.error("resource input/codec validation failed\n"); return 1; }
    io.print("resources="); io.print(bundle.count); io.print(" decoded="); io.print(bundle.decoded);
    io.print(" packed="); io.print(bundle.packed); io.print(" literal_bytes="); io.println(bundle.literals);
    if bundle.decoded > sh39_resources_max_decoded() || bundle.packed > sh39_resources_max_packed() {
        io.error("resource bundle exceeds decoded/packed policy; no outputs written\n"); return 1;
    }
    sh39_resources_sort(bundle);
    if !sh39_resources_generate(bundle, root, check) { return 1; }
    return 0;
}
