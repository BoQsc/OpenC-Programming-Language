import system.io;
import system.memory;
import system.process;
import system.text;

unsafe bool sh39_cases37_environment(text root, ref DBuffer destination) {
    DBuffer raw = d_buffer_create(65536); DBuffer digest = d_buffer_create(65);
    bool loaded = sh39_ref_read(root, "tests/sh39/library-gates/cases.author.json", 65535, raw);
    if loaded { winmd_sha256_hex(raw.data, raw.length, digest); }
    Sh39ReferenceJson inputs = sh39_jcreate(d_buffer_text(raw));
    bool ok = loaded && digest.ok && d_buffer_text(digest) == "b5e9a84d75016f6d3ebd89a219453136817368d3cac78844e2cfe03e4d7cf2c5" &&
        inputs.ok && sh39_jcount(inputs, 0) == 5 && sh39_jget(inputs, 0, "schema") == "openc.sh39.library_fixture_inputs.v1" &&
        sh39_jcount(inputs, sh39_jfield(inputs, 0, "cases")) == 19;
    if ok { d_put(destination, sh39_jget(inputs, 0, "environment")); ok = inputs.ok && destination.ok && destination.length != 0; }
    sh39_jdestroy(inputs); d_buffer_destroy(digest); d_buffer_destroy(raw); return ok;
}

unsafe bool sh39_reference_cases37(text root, ref Sh39ReferenceOutputs outputs) {
    DBuffer raw = d_buffer_create(65536); DBuffer digest = d_buffer_create(65);
    bool loaded = sh39_ref_read(root, "tests/sh39/library-gates/cases.author.json", 65535, raw);
    if loaded { winmd_sha256_hex(raw.data, raw.length, digest); }
    Sh39ReferenceJson inputs = sh39_jcreate(d_buffer_text(raw));
    usize cases = sh39_jfield(inputs, 0, "cases");
    bool ok = loaded && digest.ok && d_buffer_text(digest) == "b5e9a84d75016f6d3ebd89a219453136817368d3cac78844e2cfe03e4d7cf2c5" &&
        inputs.ok && sh39_jcount(inputs, 0) == 5 && sh39_jget(inputs, 0, "schema") == "openc.sh39.library_fixture_inputs.v1" && sh39_jcount(inputs, cases) == 19;
    text prefix = sh39_jget(inputs, 0, "prefix"); text environment = sh39_jget(inputs, 0, "environment");
    usize index = 0; usize emitted = 0;
    while ok && index < 19 {
        usize record = sh39_jat(inputs, cases, index);
        text name = sh39_jget(inputs, record, "name"); text body = sh39_jget(inputs, record, "body");
        ok = inputs.ok && name != "" && sh39_jcount(inputs, record) == 2;
        if ok && name != "invalid-input" && name != "environment" {
            DBuffer source = d_buffer_create(65536); d_put(source, prefix); d_put(source, "\ni32 main() {\n");
            d_put(source, body); d_put(source, "\nreturn 0;\n}\n");
            Sh39MetadataUnit unit = sh39_unit_create(d_buffer_text(source));
            ok = unit.ok && source.ok && sh39_ref_add(outputs, text.concat(text.concat("tests/sh28_core_differential/sh37_", name), ".p"), source);
            sh39_unit_destroy(unit); d_buffer_destroy(source); emitted = emitted + 1;
        }
        index = index + 1;
    }
    DBuffer helper = d_buffer_create(65536); d_put(helper, environment);
    Sh39MetadataUnit helper_unit = sh39_unit_create(d_buffer_text(helper));
    ok = ok && inputs.ok && helper_unit.ok && helper.ok && emitted == 17 && sh39_ref_add(outputs, "tests/sh28_core_differential/sh37_environment_child.p", helper);
    sh39_unit_destroy(helper_unit); d_buffer_destroy(helper);
    sh39_jdestroy(inputs); d_buffer_destroy(digest); d_buffer_destroy(raw); return ok;
}

unsafe i32 sh39_reference_cases_command() {
    text root = "."; bool check = false; usize index = 2;
    while index < process.argument_count() {
        text option = process.argument(index);
        if starts_with_ascii(option, 0, "--root=") { root = sh39_reference_option(option, 7); }
        else if option == "--phase=cases37" { }
        else if option == "--check" && !check { check = true; }
        else { return 64; }
        index = index + 1;
    }
    if root == "" { return 64; }
    Sh39ReferenceOutputs outputs = sh39_ref_outputs(); bool ok = sh39_reference_cases37(root, outputs);
    if ok { ok = sh39_ref_publish(root, outputs, check); } sh39_ref_outputs_destroy(outputs);
    if !ok { io.error("reference: native shared SH37 case generation/check failed\n"); return 1; }
    io.println("Native SH37 shared Core cases complete; no execution qualification claimed"); return 0;
}
