# Retained native semantics and ABI-output gates

## Hosted Differential Fixture Inputs

The hosted differential verifier remains embedded native OpenC. Its 133 program
and expected-result records are authored input data in
`tests/sh39/hosted-gates/cases.author.json`, not compiled fixture-getter code.
The verifier authenticates that file, owns one bounded parsed document for the
run, checks every record and consumes all 133 cases plus the existing cross-cell
case. The final SDK utility case also exercises `path.native`; no earlier
assertion or direct ABI case is removed. Native/evaluator execution, comparison,
resource guards, alias coverage and source/compiler binding remain in the EXE.

These records are test subjects and expectations, not an extracted verifier,
interpreter or helper executable. Qualification already requires repository
inputs through `--root`; ordinary compilation, scripting, editor/reference and
the SDK do not require this fixture file. Moving data out of generated code
reduces both the executable and the compiler's aggregate source-cache input.
It does not retire a first-party implementation or waive a required gate.

## Native Semantics And ABI Outputs

The embedded `sh39_native_gate` runner ports all 45 `native-semantics` and
all 14 `native-outputs` cases. No case-selection option is provided. The JSON
inventories are reviewed golden inputs, not reports from a previous compiler.
Their complete digests and the retained Python source digests are bound by the
native implementation. Python is not imported or executed by the runner.

Each case creates a fresh directory, writes its exact source, compiles with
the supplied executable and executes the resulting program under pre-resume
Job, memory, output and deadline guards. The output gate explicitly imports
the six public wrapper modules, rather than testing only builtin shortcuts.
It also verifies the ten original fixture files against the frozen inventory.
The four extra cases retain their renamed ABI, forwarding, raw-out and
embedded-NUL expectations. Only this gate normalizes CRLF program output,
matching its retained contract; semantics output remains byte exact.

Rejected sources must produce a recognized diagnostic and no executable.
Checked failures must exit 70 with the exact checked-failure transcript.
All ordinary exit values, including negative values, are compared as Windows
32-bit process results. Compiler and golden-input identities are rechecked
after execution. Reports record all guarded child observations and require
every case to pass. Source presence is not a qualification result.

## Component checkpoint

The integrated development image `openc-ports.exe`, SHA-256
`704a106691030b341d8409d3b0a73170ddc943f1001fadfb8d32dbadbc5bd8c2`,
passes all 45 semantics and all 14 output cases with unchanged source/compiler
bindings. Evidence is under
`build-output/z28/sh39/initial/ports-native-semantics/native-semantics/` and
`build-output/z28/sh39/initial/ports-native-outputs/native-outputs/`.
It also passes the six compiler-runtime cases and twelve internal live-graph
contracts. This is component evidence, not the complete SH-39 matrix.
