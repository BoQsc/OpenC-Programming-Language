import system.file;
import system.memory;
import system.text;

struct Sh39CacheCoff { text directory; text alpha_path; text beta_path; text entry; DBuffer entry_name; DBuffer alpha; DBuffer beta; DBuffer manifest; }

unsafe Sh39CacheCoff sh39_cc_coff_create(text directory) {
    return Sh39CacheCoff{directory = directory, alpha_path = "", beta_path = "", entry = "", entry_name = d_buffer_create(1024), alpha = d_buffer_create(16777216), beta = d_buffer_create(16777216), manifest = d_buffer_create(65536)};
}

unsafe void sh39_cc_coff_destroy(ptr byte owner) {
    ref Sh39CacheCoff fixture = *reinterpret(ptr Sh39CacheCoff, owner);
    d_buffer_destroy(fixture.entry_name); d_buffer_destroy(fixture.alpha); d_buffer_destroy(fixture.beta); d_buffer_destroy(fixture.manifest);
}

unsafe bool sh39_cc_symbols(ref DBuffer object, usize wanted_section, ref Sh39ContentSet names) {
    bool valid = object.ok && object.length >= 20;
    usize machine = cli_zip_read_u16(object.data, object.length, 0, valid);
    usize table = cli_zip_read_u32(object.data, object.length, 8, valid); usize count = cli_zip_read_u32(object.data, object.length, 12, valid);
    if !valid || machine != 34404 || table > object.length || count > (object.length - table) / 18 { return false; }
    usize strings = table + count * 18; usize extent = cli_zip_read_u32(object.data, object.length, strings, valid);
    if !valid || extent < 4 || strings > object.length || extent > object.length - strings { return false; }
    usize index = 0;
    while index < count {
        usize at = table + index * 18; usize start = at; usize length = 0;
        if cli_zip_read_u32(object.data, object.length, at, valid) == 0 {
            usize offset = cli_zip_read_u32(object.data, object.length, at + 4, valid);
            if !valid || offset < 4 || offset >= extent { return false; } start = strings + offset;
            while length < extent - offset && *(object.data + start + length) != cast(byte, 0) { length = length + 1; }
            if length == extent - offset { return false; }
        } else { while length < 8 && *(object.data + start + length) != cast(byte, 0) { length = length + 1; } }
        usize character = 0; while character < length { if cast(u8, *(object.data + start + character)) > 127 { return false; } character = character + 1; }
        text name = text.from_utf8(object.data + start, length);
        usize section = cli_zip_read_u16(object.data, object.length, at + 12, valid);
        usize storage_class = cast(usize, *(object.data + at + 16)); usize auxiliaries = cast(usize, *(object.data + at + 17));
        if section == wanted_section && storage_class == 2 && starts_with_ascii(name, 0, "$openc$") && !sh39_content_gate_add(names, name) { return false; }
        if auxiliaries >= count - index { return false; } index = index + 1 + auxiliaries;
    }
    return valid;
}

unsafe bool sh39_cc_coff_command(ref Sh39ContentGate gate, text directory, bool native_link, i32 expected, text diagnostic) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, gate.compiler); d_put(command, " artifact --kind=module-coff-set");
    sh39_content_gate_named(command, "--project=", sh39_resources_join(directory, "openc.project.json"));
    sh39_content_gate_named(command, "--output=", sh39_resources_join(directory, "bundle"));
    if native_link { sh39_content_gate_named(command, "--linked-exe=", sh39_resources_join(directory, "native-linked.exe")); }
    bool passed = sh39_cc_execute(gate, command, expected, 30000, diagnostic, false); d_buffer_destroy(command); return passed;
}

unsafe bool sh39_cc_coff_load(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture) {
    fixture.manifest.length = 0; fixture.alpha.length = 0; fixture.beta.length = 0;
    bool valid = sh39_content_gate_read(sh39_resources_join(fixture.directory, "bundle.modules.json"), 65536, fixture.manifest);
    text manifest = d_buffer_text(fixture.manifest);
    valid = valid && sh39_decoded_field(manifest, "schema") == "openc.module_coff_set.v1" && sh39_decoded_field(manifest, "status") == "COMPLETE";
    text rows = sh39_json_field(manifest, "modules"); JsonState state = JsonState{cursor = 0, failed = false}; usize count = 0;
    valid = valid && project_json_take(rows, state, 91);
    while valid {
        project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; }
        usize start = state.cursor; project_json_skip_value(rows, state); text row = project_slice(rows, start, state.cursor - start);
        text wanted = "alpha"; if count == 1 { wanted = "beta"; }
        text filename = sh39_decoded_field(row, "object"); DBuffer payload = d_buffer_create(16777216); DBuffer digest = d_buffer_create(65);
        valid = !state.failed && count < 2 && sh39_decoded_field(row, "module") == wanted && sh39_content_gate_read(filename, 16777216, payload);
        if valid { winmd_sha256_hex(payload.data, payload.length, digest); valid = digest.ok && d_buffer_text(digest) == sh39_decoded_field(row, "sha256"); }
        if valid && count == 0 { fixture.alpha_path = filename; d_put_raw(fixture.alpha, payload.data, payload.length); }
        if valid && count == 1 { fixture.beta_path = filename; d_put_raw(fixture.beta, payload.data, payload.length); }
        d_buffer_destroy(payload); d_buffer_destroy(digest); count = count + 1;
        project_json_skip_space(rows, state); if byte_at_or_zero(rows, state.cursor) == 93 { break; }
        valid = valid && project_json_take(rows, state, 44);
    }
    Sh39ContentSet definitions = sh39_content_gate_set(); ptr byte owner = reinterpret(ptr byte, &definitions); scope sh39_content_gate_set_destroy(owner);
    valid = valid && count == 2 && fixture.alpha.ok && fixture.beta.ok && sh39_cc_symbols(fixture.beta, 1, definitions) && definitions.count != 0;
    if valid { fixture.entry_name.length = 0; d_put(fixture.entry_name, sh39_content_gate_set_at(definitions, 0)); fixture.entry = d_buffer_text(fixture.entry_name); valid = fixture.entry_name.ok; }
    sh39_content_gate_assert(gate, valid, "complete sorted two-module COFF manifest, all object SHA-256 and defined entry symbol"); return valid;
}

unsafe bool sh39_cc_coff_build(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture, text alpha, text beta, bool reverse, bool native_link) {
    status made = sh28_template_create_directory(fixture.directory);
    text modules = "{\"alpha\":[\"alpha.p\"],\"beta\":[\"beta.p\"]}";
    if reverse { modules = "{\"beta\":[\"beta.p\"],\"alpha\":[\"alpha.p\"]}"; }
    DBuffer project = d_buffer_create(2048); d_put(project, "{\"name\":\"module-coff-probe\",\"version\":\"0.1.0\",\"edition\":\"OpenC 1.0\",\"profile\":\"standard\",\"target\":\"windows-x86_64\",\"modules\":"); d_put(project, modules); d_put(project, "}\n");
    bool prepared = made.ok && project.ok && sh39_content_gate_write(sh39_resources_join(fixture.directory, "alpha.p"), alpha) &&
        sh39_content_gate_write(sh39_resources_join(fixture.directory, "beta.p"), beta) && sh39_content_gate_write(sh39_resources_join(fixture.directory, "openc.project.json"), d_buffer_text(project));
    d_buffer_destroy(project); sh39_content_gate_assert(gate, prepared, "authored exact two-module fixture and project");
    return prepared && sh39_cc_coff_command(gate, fixture.directory, native_link, 0, "") && sh39_cc_coff_load(gate, fixture);
}

unsafe bool sh39_cc_program(ref Sh39ContentGate gate, text filename, i32 expected, bool empty) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, filename);
    DBuffer identity = d_buffer_create(65); bool admitted = sh39_cc_image_hash(filename, identity); d_buffer_destroy(identity);
    bool passed = admitted && sh39_cc_execute(gate, command, expected, 10000, "", empty); d_buffer_destroy(command); return passed;
}

unsafe bool sh39_cc_oracle(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture, i32 expected) {
    text linker = sh39_cc_search("lld-link.exe"); if linker == "" && sh39_cc_attributes("C:/Program Files/LLVM/bin/lld-link.exe") != 4294967295 { linker = "C:/Program Files/LLVM/bin/lld-link.exe"; }
    text library = sh39_cc_import_library(); bool available = linker != "" && sh39_cc_attributes(library) != 4294967295;
    sh39_content_gate_assert(gate, available, "independent lld-link and kernel32 import-library oracle available"); if !available { return false; }
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, linker); d_put(command, " /nologo /nodefaultlib /subsystem:console");
    sh39_content_gate_named(command, "/entry:", fixture.entry); text output = sh39_resources_join(fixture.directory, "linked.exe");
    sh39_content_gate_named(command, "/out:", output); sh39_content_gate_argument(command, fixture.alpha_path); sh39_content_gate_argument(command, fixture.beta_path); sh39_content_gate_argument(command, library);
    bool linked = sh39_cc_execute(gate, command, 0, 30000, "", false); d_buffer_destroy(command);
    return linked && sh39_cc_program(gate, output, expected, false);
}

unsafe bool sh39_cc_saved(ref Sh39ContentGate gate, ref Sh39CacheCoff fixture, text tool, text name, text alpha_path, text beta_path, text alpha_override, i32 expected, text diagnostic) {
    DBuffer command = d_buffer_create(32768); native_put_quoted(command, tool); d_put(command, " module-coff-link");
    text output = sh39_resources_join(fixture.directory, name); sh39_content_gate_named(command, "--entry=", fixture.entry); sh39_content_gate_named(command, "--output=", output);
    DBuffer alpha_hash = d_buffer_create(65); DBuffer beta_hash = d_buffer_create(65);
    bool valid = sh39_cc_hash(alpha_path, 16777216, alpha_hash) && sh39_cc_hash(beta_path, 16777216, beta_hash);
    if alpha_override != "" { alpha_hash.length = 0; d_put(alpha_hash, alpha_override); }
    sh39_content_gate_named(command, "--object=", alpha_path); sh39_content_gate_named(command, "--sha256=", d_buffer_text(alpha_hash));
    sh39_content_gate_named(command, "--object=", beta_path); sh39_content_gate_named(command, "--sha256=", d_buffer_text(beta_hash));
    valid = valid && sh39_cc_execute(gate, command, expected, 30000, diagnostic, false);
    if expected != 0 { bool absent = sh39_cc_attributes(output) == 4294967295; sh39_content_gate_assert(gate, absent, "rejected saved COFF link publishes no executable"); valid = valid && absent; }
    d_buffer_destroy(alpha_hash); d_buffer_destroy(beta_hash); d_buffer_destroy(command); return valid;
}

text sh39_cc_alpha() { return "export i32 add(i32 left, i32 right) { return left + right; }\n"; }
text sh39_cc_beta() { return "import alpha;\ni32 main() { return alpha.add(3, 4); }\n"; }
