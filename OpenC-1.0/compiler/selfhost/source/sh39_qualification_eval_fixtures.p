import system.memory;
import system.text;

struct Sh39EvalLife { text name; text mode; text argument; text input; text expected; text diagnostic; text secondary; i32 exit_code; bool stdout_exact; bool stderr_empty; bool nonzero_exit; }

usize sh39_eval_life_count() { return 45; }

unsafe bool sh39_eval_fixture_bool(ref Sh39ReferenceJson inputs, usize row, text name) {
    text raw = sh39_jraw(inputs, sh39_jfield(inputs, row, name));
    if raw != "true" && raw != "false" { inputs.ok = false; }
    return raw == "true";
}

unsafe Sh39ReferenceJson sh39_eval_fixture_inputs(text root) {
    DBuffer raw = sh39_gate_read(sh39_reference_path(root, "tests/sh39/evaluator-gates/cases.author.json"), 65536);
    DBuffer digest = d_buffer_create(65); if raw.ok { winmd_sha256_hex(raw.data, raw.length, digest); }
    Sh39ReferenceJson inputs = sh39_jcreate(d_buffer_text(raw));
    inputs.ok = inputs.ok && raw.ok && digest.ok && d_buffer_text(digest) == "579bf377189d0339c842594dbfebc75227d08c15bca7f9c47bdf02bcb59200a9" &&
        sh39_jcount(inputs, 0) == 4 && sh39_jget(inputs, 0, "schema") == "openc.sh39.evaluator_fixture_inputs.v1" &&
        sh39_jcount(inputs, sh39_jfield(inputs, 0, "lifecycle")) == 45 && sh39_jcount(inputs, sh39_jfield(inputs, 0, "vectors")) == 92;
    d_buffer_destroy(digest); d_buffer_destroy(raw); return inputs;
}

unsafe Sh39EvalLife sh39_eval_life(ref Sh39ReferenceJson inputs, usize index) {
    usize row = sh39_jat(inputs, sh39_jfield(inputs, 0, "lifecycle"), index);
    if sh39_jcount(inputs, row) != 11 { inputs.ok = false; }
    return Sh39EvalLife{name = sh39_jget(inputs, row, "name"), mode = sh39_jget(inputs, row, "mode"), argument = sh39_jget(inputs, row, "argument"), input = sh39_jget(inputs, row, "input"), expected = sh39_jget(inputs, row, "expected"), diagnostic = sh39_jget(inputs, row, "diagnostic"), secondary = sh39_jget(inputs, row, "secondary"), exit_code = cast(i32, sh39_jnumber(inputs, row, "exit_code")), stdout_exact = sh39_eval_fixture_bool(inputs, row, "stdout_exact"), stderr_empty = sh39_eval_fixture_bool(inputs, row, "stderr_empty"), nonzero_exit = sh39_eval_fixture_bool(inputs, row, "nonzero_exit")};
}

