# SH-38 scripting and automation reference

1. [Full reference](../REFERENCE.md) — language, libraries and tooling authority.
2. [Generated SH-38 API reference](generated/API_REFERENCE.md) — actual exports,
   fields, signatures, source identities and authored contract links.
3. [Practical scripting](SCRIPTING.md) — small programs and maintained examples.

The public source declarations define what exists. Detailed module READMEs
describe lifetime, limits, failure and platform policy. Generated inventory is
not a blanket execution guarantee. The final matrix must bind observations to
one binary under 12 MiB before the milestone is qualified.

`library_contracts.json` is authored declaration/field coverage with explicit
documentation bindings and signature hashes. `scripts/generate_sh38_contracts.py`
rejects unreviewed declaration/field changes, missing documentation, missing
multi-source membership, and undocumented compiler convenience families. Its
generated outputs stay under this directory; embedding is owned by the parent
reference/resource pipeline. Generating documentation never marks APIs executed.

The seven acceptance IDs are read from the proposal's `qualification.json`.
`verify_sh38_programs.py` exercises each maintained source in CLI-script and
native-compiled-script execution, including operational failures. Networking
load/ABI qualification and the full compiler matrix remain separate obligations.
