import system.memory;
import system.text;

unsafe bool sh39_content_fixture(text root, text name, ref DBuffer destination) {
    DBuffer source = sh39_gate_read(sh39_reference_path(root, "tests/sh39/content-gates/cases.author.json"), 32768);
    DBuffer digest = d_buffer_create(65); if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    Sh39ReferenceJson document = sh39_jcreate(d_buffer_text(source));
    usize fixtures = sh39_jfield(document, 0, "fixtures");
    bool valid = source.ok && digest.ok && d_buffer_text(digest) == "98503edca00d87cc67106fff4fae0253d5bb92437ebc1bc681a23ced25c1d88b" &&
        document.ok && sh39_jget(document, 0, "schema") == "openc.sh39.content_fixture_inputs.v1" &&
        sh39_jcount(document, 0) == 3 && sh39_jcount(document, fixtures) == 5;
    if valid { d_put(destination, sh39_jget(document, fixtures, name)); valid = document.ok && destination.ok && destination.length != 0; }
    sh39_jdestroy(document); d_buffer_destroy(digest); d_buffer_destroy(source); return valid;
}


