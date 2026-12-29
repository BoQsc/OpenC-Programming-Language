import system.memory;
import system.text;

struct Sh39HostedWindowsCase { text name; text body; text expected; text alias; bool dialog; }

unsafe Sh39ReferenceJson sh39_hosted_windows_inputs(text root) {
    DBuffer source = sh39_gate_read(sh39_reference_path(root, "tests/sh39/hosted-windows/cases.author.json"), 32768);
    DBuffer digest = d_buffer_create(65); if source.ok { winmd_sha256_hex(source.data, source.length, digest); }
    Sh39ReferenceJson inputs = sh39_jcreate(d_buffer_text(source));
    inputs.ok = inputs.ok && source.ok && digest.ok && d_buffer_text(digest) == "4dc36c6d6044c267cb3cbe9a0adfc71ba7ea188186ae560bb1da9dc7c76b2932" &&
        sh39_jget(inputs, 0, "schema") == "openc.sh39.hosted_windows_fixture_inputs.v1" && sh39_jcount(inputs, 0) == 6 &&
        sh39_jcount(inputs, sh39_jfield(inputs, 0, "cases")) == 19;
    d_buffer_destroy(digest); d_buffer_destroy(source); return inputs;
}

unsafe Sh39HostedWindowsCase sh39_hosted_windows_fixture(ref Sh39ReferenceJson inputs, usize index, text error) {
    usize row = sh39_jat(inputs, sh39_jfield(inputs, 0, "cases"), index);
    if sh39_jcount(inputs, row) != 6 { inputs.ok = false; }
    text expected = sh39_jget(inputs, row, "expected");
    if sh39_eval_fixture_bool(inputs, row, "runtime_error") { expected = error; }
    return Sh39HostedWindowsCase{name = sh39_jget(inputs, row, "name"), body = sh39_jget(inputs, row, "body"), expected = expected,
        alias = sh39_jget(inputs, row, "alias"), dialog = sh39_eval_fixture_bool(inputs, row, "dialog")};
}
