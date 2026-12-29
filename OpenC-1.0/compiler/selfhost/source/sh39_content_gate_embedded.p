import system.memory;
import system.text;

unsafe bool sh39_content_gate_embedded_bundle(ref Sh39ContentGate gate) {
    Sh39ResourceBundle first = Sh39ResourceBundle{entries = memory.alloc(sh39_resources_max_count() * size_of(Sh39Resource)), count = 0, decoded = 0, packed = 0, literals = 0, sdk = d_buffer_create(32768), modules = 0};
    Sh39ResourceBundle second = Sh39ResourceBundle{entries = memory.alloc(sh39_resources_max_count() * size_of(Sh39Resource)), count = 0, decoded = 0, packed = 0, literals = 0, sdk = d_buffer_create(32768), modules = 0};
    ptr byte first_owner = reinterpret(ptr byte, &first); scope sh39_resources_destroy_owner(first_owner);
    ptr byte second_owner = reinterpret(ptr byte, &second); scope sh39_resources_destroy_owner(second_owner);
    bool loaded = sh39_resources_collect(first, gate.root) && sh39_resources_collect(second, gate.root);
    sh39_content_gate_assert(gate, loaded, "two independent source-derived bundle generations");
    if !loaded { return false; }
    sh39_resources_sort(first); sh39_resources_sort(second);
    DBuffer first_rows = d_buffer_create(262144); DBuffer second_rows = d_buffer_create(262144);
    sh39_resources_rows(first, first_rows, true); sh39_resources_rows(second, second_rows, true);
    bool deterministic = first_rows.ok && second_rows.ok && d_buffer_text(first_rows) == d_buffer_text(second_rows);
    d_buffer_destroy(first_rows); d_buffer_destroy(second_rows);
    sh39_content_gate_assert(gate, deterministic, "all generated entry identities and compression hashes deterministic");
    bool fresh = sh39_resources_generate(first, gate.root, true);
    sh39_content_gate_assert(gate, fresh, "every generated file byte-current and no orphan data units");
    usize index = 0;
    while index < first.count {
        ref Sh39Resource entry = *reinterpret(ptr Sh39Resource, first.entries + index * size_of(Sh39Resource));
        text raw = d_buffer_text(entry.raw);
        bool clean = !cli_contains_byte(raw, 13) && !starts_with_ascii(raw, 0, "\u{FEFF}") &&
            !native_contains(raw, "-----BEGIN PRIVATE KEY-----");
        DBuffer lower = d_buffer_create(entry.raw.length + 1); DBuffer root = d_buffer_create(text.byte_length(gate.root) + 1);
        usize cursor = 0;
        while cursor < entry.raw.length {
            u8 value = cast(u8, *(entry.raw.data + cursor)); if value >= 65 && value <= 90 { value = value + 32; }
            d_put_byte(lower, value); cursor = cursor + 1;
        }
        cursor = 0;
        while cursor < text.byte_length(gate.root) {
            u8 value = byte_at_or_zero(gate.root, cursor); if value == 92 { value = 47; }
            if value >= 65 && value <= 90 { value = value + 32; } d_put_byte(root, value); cursor = cursor + 1;
        }
        clean = clean && lower.ok && root.ok && !native_contains(d_buffer_text(lower), d_buffer_text(root));
        d_buffer_destroy(lower); d_buffer_destroy(root);
        bool roundtrip = sh39_content_gate_roundtrip(entry.raw);
        sh39_content_gate_assert(gate, clean && roundtrip, d_buffer_text(entry.logical));
        if !clean || !roundtrip { return false; }
        if starts_with_ascii(d_buffer_text(entry.logical), 0, "@openc/standard_library/") {
            cursor = 0;
            while cursor < entry.raw.length {
                if starts_with_ascii(raw, cursor, "import ") {
                    usize start = cursor + 7; usize end = start;
                    while end < entry.raw.length && byte_at_or_zero(raw, end) != 59 && byte_at_or_zero(raw, end) != 10 { end = end + 1; }
                    text imported = project_slice(raw, start, end - start);
                    bool available = imported == "windows.raw.foundation" || imported == "windows.raw.window";
                    usize ordinal = 0;
                    while ordinal < first.modules { Sh39ResourceModule module = sh39_resources_sdk_at(first, ordinal); if module.name == imported { available = true; } ordinal = ordinal + 1; }
                    sh39_content_gate_assert(gate, available, "all hosted source imports embedded or permitted raw builtins");
                    if !available { return false; }
                }
                while cursor < entry.raw.length && byte_at_or_zero(raw, cursor) != 10 { cursor = cursor + 1; }
                cursor = cursor + 1;
            }
        }
        if starts_with_ascii(d_buffer_text(entry.logical), 0, "@openc/templates/") && native_contains(d_buffer_text(entry.logical), "/openc.project.json") {
            Sh39ContentSet paths = sh39_content_gate_set();
            bool parsed = sh39_content_gate_groups(sh39_json_field(raw, "modules"), paths, "");
            sh39_content_gate_assert(gate, parsed, "starter project module arrays decode");
            usize member = 0;
            while parsed && member < paths.count {
                text needed = sh39_content_gate_set_at(paths, member); bool found = needed == "main.p"; usize resource_index = 0;
                while resource_index < first.count {
                    ref Sh39Resource candidate = *reinterpret(ptr Sh39Resource, first.entries + resource_index * size_of(Sh39Resource));
                    if d_buffer_text(candidate.logical) == needed { found = true; }
                    resource_index = resource_index + 1;
                }
                sh39_content_gate_assert(gate, found, "every starter module path is main.p or an embedded resource");
                if !found { parsed = false; }
                member = member + 1;
            }
            ptr byte paths_owner = reinterpret(ptr byte, &paths); sh39_content_gate_set_destroy(paths_owner);
            if !parsed { return false; }
        }
        index = index + 1;
    }
    return deterministic && fresh;
}

unsafe bool sh39_content_gate_probe_project(ref Sh39ContentGate gate, bool cache, text directory) {
    status created = sh28_template_create_directory(directory); if !created.ok { return false; }
    DBuffer fixture = d_buffer_create(65536);
    DBuffer decoder_buffer = d_buffer_create(32768); DBuffer cache_buffer = d_buffer_create(32768); DBuffer thread_buffer = d_buffer_create(32768);
    bool loaded = sh39_content_fixture(gate.root, "decoder", decoder_buffer);
    if cache { loaded = loaded && sh39_content_fixture(gate.root, "cache", cache_buffer) && sh39_content_fixture(gate.root, "cache_thread", thread_buffer); }
    text decoder = d_buffer_text(decoder_buffer);
    if cache {
        usize main = native_find(decoder, "unsafe i32 main()");
        d_put_slice(fixture, decoder, 0, main); d_put(fixture, d_buffer_text(cache_buffer)); d_put(fixture, d_buffer_text(thread_buffer));
        usize extras = native_find(decoder, "usize sh39_content_base64_digit("); d_put_slice(fixture, decoder, extras, text.byte_length(decoder) - extras);
    } else { d_put(fixture, decoder); }
    d_buffer_destroy(decoder_buffer); d_buffer_destroy(cache_buffer); d_buffer_destroy(thread_buffer);
    bool valid = loaded && fixture.ok && sh39_content_gate_write(sh39_resources_join(directory, "probe.p"), d_buffer_text(fixture)); d_buffer_destroy(fixture);
    DBuffer project = d_buffer_create(65536);
    d_put(project, "{\"modules\":{\"openc.selfhost.main\":[\"probe.p\"");
    text[3] fixed = {"winmd_sha256.p", "sh28_content.p", "sh28_content_index.p"};
    usize index = 0;
    while valid && index < 3 {
        text origin = sh39_resources_join(sh39_resources_join(gate.root, "compiler/selfhost/source"), fixed[index]);
        text target = sh39_resources_join(directory, fixed[index]);
        valid = sh39_content_gate_copy(origin, target); d_put(project, ","); cli_json_text(project, fixed[index]); index = index + 1;
    }
    DBuffer names = d_buffer_create(65536);
    valid = valid && sh39_resources_files(gate.root, "compiler/selfhost/source", "sh28_content_data_*.p", names);
    usize cursor = 0;
    while valid && cursor < names.length {
        usize start = cursor; while cursor < names.length && *(names.data + cursor) != cast(byte, 10) { cursor = cursor + 1; }
        text name = project_slice(d_buffer_text(names), start, cursor - start); cursor = cursor + 1;
        valid = sh39_content_gate_copy(sh39_resources_join(sh39_resources_join(gate.root, "compiler/selfhost/source"), name), sh39_resources_join(directory, name));
        d_put(project, ","); cli_json_text(project, name);
    }
    d_buffer_destroy(names); d_put(project, "]}}");
    valid = valid && project.ok && sh39_content_gate_write(sh39_resources_join(directory, "openc.project.json"), d_buffer_text(project)); d_buffer_destroy(project); return valid;
}

unsafe bool sh39_content_gate_decoder(ref Sh39ContentGate gate) {
    text source = sh39_resources_join(gate.output, "decoder-source");
    bool prepared = sh39_content_gate_probe_project(gate, false, source);
    sh39_content_gate_assert(gate, prepared, "complete frozen native decoder fixture"); if !prepared { return false; }
    DBuffer command = d_buffer_create(32768);
    native_put_quoted(command, gate.compiler); d_put(command, " build");
    sh39_content_gate_named(command, "--project=", sh39_resources_join(source, "openc.project.json"));
    text exe = sh39_resources_join(gate.output, "decoder.exe"); sh39_content_gate_named(command, "--output=", exe); d_put(command, " --no-cache");
    bool built = sh39_content_gate_execute(gate, command, gate.output, 0, "");
    text foreign = sh39_resources_join(gate.output, "decoder-alone"); status created = sh28_template_create_directory(foreign);
    text alone = sh39_resources_join(foreign, "decoder.exe"); bool copied = built && created.ok && sh39_content_gate_copy(exe, alone);
    sh39_content_gate_assert(gate, copied, "only decoder executable copied to foreign directory");
    command.length = 0; native_put_quoted(command, alone);
    DBuffer stdout = d_buffer_create(4194304); DBuffer stderr = d_buffer_create(4194304);
    bool ran = copied && sh39_content_gate_run(gate, command, foreign, "", 0, 60000, stdout, stderr) &&
        (cli_release_has_suffix(d_buffer_text(stdout), "SH28-CONTENT-NATIVE PASS\r\n") || cli_release_has_suffix(d_buffer_text(stdout), "SH28-CONTENT-NATIVE PASS\n"));
    sh39_content_gate_assert(gate, ran, "native decoder output ends with exact retained PASS marker");
    d_buffer_destroy(command); d_buffer_destroy(stdout); d_buffer_destroy(stderr);
    bool single = sh39_content_gate_only(foreign, "decoder.exe\n");
    sh39_content_gate_assert(gate, single, "foreign decoder directory contains no sources or content"); return ran && single;
}
