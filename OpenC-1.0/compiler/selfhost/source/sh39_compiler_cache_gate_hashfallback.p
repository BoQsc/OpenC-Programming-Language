import system.memory;
import system.text;

unsafe bool sh39_cc_sha_fault(text source, ref DBuffer output, ref text original_api) {
    text[2] libraries = {"\"crypt32.dll\"", "\"bcrypt.dll\""}; text[2] apis = {"\"CryptHashCertificate2\"", "\"BCryptHash\""};
    usize matches = 0; usize start = 0; usize end = 0; usize variant = 0;
    while variant < 2 {
        usize cursor = 0;
        while cursor < text.byte_length(source) {
            if starts_with_ascii(source, cursor, libraries[variant]) {
                usize at = cursor + text.byte_length(libraries[variant]); while byte_at_or_zero(source, at) == 32 || byte_at_or_zero(source, at) == 9 || byte_at_or_zero(source, at) == 10 || byte_at_or_zero(source, at) == 13 { at = at + 1; }
                if byte_at_or_zero(source, at) == 44 {
                    at = at + 1; while byte_at_or_zero(source, at) == 32 || byte_at_or_zero(source, at) == 9 || byte_at_or_zero(source, at) == 10 || byte_at_or_zero(source, at) == 13 { at = at + 1; }
                    if starts_with_ascii(source, at, apis[variant]) { matches = matches + 1; start = at; end = at + text.byte_length(apis[variant]); original_api = project_slice(apis[variant], 1, text.byte_length(apis[variant]) - 2); }
                }
            }
            cursor = cursor + 1;
        }
        variant = variant + 1;
    }
    if matches != 1 { return false; } d_put_slice(output, source, 0, start); d_put(output, "\"OpenC_SH27_MissingHash\""); d_put_slice(output, source, end, text.byte_length(source) - end); return output.ok;
}

unsafe bool sh39_cc_hashfallback(ref Sh39ContentGate gate, text source_project) {
    text directory = sh39_resources_join(gate.output, "compiler-input"); DBuffer project = d_buffer_create(2097152); usize count = 0;
    bool prepared = sh39_cc_snapshot(gate, source_project, directory, project, count); d_buffer_destroy(project);
    text runtime_path = sh39_resources_join(directory, "source/backend_native_cache.p"); DBuffer runtime = d_buffer_create(1048576); DBuffer normalized = d_buffer_create(1048576); DBuffer changed = d_buffer_create(2097152); text api = "";
    prepared = prepared && sh39_content_gate_read(runtime_path, 1048576, runtime) && sh39_resources_normalize(runtime, normalized) && sh39_cc_sha_fault(d_buffer_text(normalized), changed, api) && sh39_content_gate_write(runtime_path, d_buffer_text(changed));
    sh39_content_gate_assert(gate, prepared, "exactly one recognized library/API SHA callsite replaced, preserving all other isolated source bytes");
    d_buffer_destroy(runtime); d_buffer_destroy(normalized); d_buffer_destroy(changed); if !prepared { return false; }
    text compiler = ""; DBuffer fixed_hash = d_buffer_create(65); bool closed = sh39_cc_fault_chain(gate, sh39_resources_join(directory, "openc.project.json"), "fault-stage", true, compiler, fixed_hash); d_buffer_destroy(fixed_hash);
    DBuffer image = d_buffer_create(33554432); DBuffer old = d_buffer_create(256); d_put(old, api); d_put_byte(old, 0);
    DBuffer missing = d_buffer_create(256); d_put(missing, "OpenC_SH27_MissingHash"); d_put_byte(missing, 0);
    bool fault = closed && sh39_content_gate_read(compiler, 33554432, image) && !native_contains(d_buffer_text(image), d_buffer_text(old)) && native_contains(d_buffer_text(image), d_buffer_text(missing));
    sh39_content_gate_assert(gate, fault, "closed fault compiler omits real optional SHA API NUL literal and includes missing API NUL literal");
    d_buffer_destroy(image); d_buffer_destroy(old); d_buffer_destroy(missing); if !fault { return false; }
    DBuffer beta = d_buffer_create(16384); d_put(beta, "import alpha;\ni32 main() { i32 x = 0;\n"); usize index = 0;
    while index < 64 { d_put(beta, "x = x + alpha.add(0, 1);\n"); index = index + 1; } d_put(beta, "return x; }\n");
    Sh39CacheCoff fixture = sh39_cc_coff_create(sh39_resources_join(gate.output, "fixture")); ptr byte owner = reinterpret(ptr byte, &fixture); scope sh39_cc_coff_destroy(owner);
    bool built = beta.ok && sh39_cc_coff_build(gate, fixture, sh39_cc_alpha(), d_buffer_text(beta), false, true); d_buffer_destroy(beta);
    bool accelerated = built && fixture.beta.length >= 4096; sh39_content_gate_assert(gate, accelerated, "real 64-call beta COFF fixture enters at-least-4096-byte accelerated hash range");
    bool all = accelerated; index = 0;
    while all && index < 2 {
        text label = "accelerated.exe"; text tool = gate.compiler; if index == 1 { label = "unavailable_api.exe"; tool = compiler; }
        bool linked = sh39_cc_saved(gate, fixture, tool, label, fixture.alpha_path, fixture.beta_path, "", 0, "");
        text output = sh39_resources_join(fixture.directory, label); bool exact = linked && cli_release_files_equal(output, sh39_resources_join(fixture.directory, "native-linked.exe"));
        sh39_content_gate_assert(gate, exact, "accelerated and unavailable-API saved links each equal native reference complete PE SHA-256");
        all = all && exact && sh39_cc_program(gate, output, 64, true); index = index + 1;
    }
    return all && index == 2;
}
