import system.text;

struct Sh39EvalVector { text name; text expression; text body; text declarations; text expected; bool expected_present; bool checked_failure; }

usize sh39_eval_vector_count() { return 92; }
text sh39_eval_vector_authority_hash() { return "3706723ded619d0c3705721baf6649aa91598dd01482bd8f080dbe402ecb87cd"; }

unsafe Sh39EvalVector sh39_eval_vector(ref Sh39ReferenceJson inputs, usize index) {
    usize row = sh39_jat(inputs, sh39_jfield(inputs, 0, "vectors"), index);
    if sh39_jcount(inputs, row) != 7 { inputs.ok = false; }
    return Sh39EvalVector{name = sh39_jget(inputs, row, "name"), expression = sh39_jget(inputs, row, "expression"), body = sh39_jget(inputs, row, "body"), declarations = sh39_jget(inputs, row, "declarations"), expected = sh39_jget(inputs, row, "expected"), expected_present = sh39_eval_fixture_bool(inputs, row, "expected_present"), checked_failure = sh39_eval_fixture_bool(inputs, row, "checked_failure")};
}

