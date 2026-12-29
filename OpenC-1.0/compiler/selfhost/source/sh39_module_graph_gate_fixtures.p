import system.memory;
import system.text;
struct Sh39ModuleGraphCase {
    text name; text source; text modules; text files; text expected;
    text rule; text effects; usize kind; bool oracle; bool critical;
}

text sh39_module_fixture_digest() { return "cb3ae5379ec9d512676b014600c5242efdc534205f929b3477392cd63e050270"; }

unsafe Sh39ReferenceJson sh39_module_fixture_inputs(text root) {
    DBuffer source = sh39_gate_read(sh39_reference_path(root, "tests/sh39/module-gates/cases.author.json"), 65536);
    DBuffer digest = d_buffer_create(65); if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    Sh39ReferenceJson inputs = sh39_jcreate(d_buffer_text(source));
    inputs.ok = inputs.ok && source.ok && digest.ok && d_buffer_text(digest) == sh39_module_fixture_digest() &&
        sh39_jget(inputs, 0, "schema") == "openc.sh39.module_fixture_inputs.v1" && sh39_jcount(inputs, 0) == 3 &&
        sh39_jcount(inputs, sh39_jfield(inputs, 0, "cases")) == 27;
    d_buffer_destroy(digest); d_buffer_destroy(source); return inputs;
}
unsafe Sh39ModuleGraphCase sh39_module_graph_fixture(ref Sh39ReferenceJson inputs, usize index) {
    usize row = sh39_jat(inputs, sh39_jfield(inputs, 0, "cases"), index);
    if sh39_jcount(inputs, row) != 10 { inputs.ok = false; }
    return Sh39ModuleGraphCase{name = sh39_jget(inputs, row, "name"), source = sh39_jget(inputs, row, "source"),
        modules = sh39_jget(inputs, row, "modules"), files = sh39_jget(inputs, row, "files"), expected = sh39_jget(inputs, row, "expected"),
        rule = sh39_jget(inputs, row, "rule"), effects = sh39_jget(inputs, row, "effects"), kind = sh39_jnumber(inputs, row, "kind"),
        oracle = sh39_eval_fixture_bool(inputs, row, "oracle"), critical = sh39_eval_fixture_bool(inputs, row, "critical")};
}
