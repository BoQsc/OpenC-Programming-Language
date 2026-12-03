# SH-28 same-binary Core/Hosted differential gate

Run from `OpenC-1.0`, supplying an immutable canonical compiler:

```powershell
& 'C:/Users/windows10/AppData/Local/Python/pythoncore-3.15-64/python.exe' compiler/selfhost/verify_sh28_core_differential.py --native build-output/z28/resume-switch-entry-25/stage3/openc.exe --no-project-fallback --jobs 3 --output build-output/z28/core-differential-gate
```

Substitute the latest frozen shipping candidate for `--native`. `--script` defaults
to the same artifact. A different evaluator is allowed for diagnosis, but cannot
pass the same-binary gate. `--select REGEX` makes an explicitly partial run and
returns nonzero. `--native-mode project` is a diagnostic alternative; shipping
file-CLI verification uses the default file mode and `--no-project-fallback`.
Project fallback, when enabled, is recorded and never erases a file-CLI failure.

## Evidence and gate

All 278 NATIVE_PLAN/MANIFEST IDs are retained, including runtime cases under
`invalid/`. Owned supplements add complete runtime programs, independent value
anchors, public Hosted probes, and persistent-session tests. Each child has a
bounded build/run timeout (20/10 seconds by default); Windows timeouts kill the
process tree. Every run creates a new evidence directory containing a frozen
harness, generated sources/manifests/native programs, raw base64 and readable
process streams, source hashes, filesystem content hashes, and `report.json`.
The inventory is also written as `support-inventory.json` and `.md`.

`strict_pass` and `qualification_pass` are computed from named `gate_checks`:
complete selection, same immutable binary, real module sources, shipping file-CLI mode, unchanged compiler/test inputs,
program/session outcomes, completed supplements for frontend-only fixtures,
actual diagnostic identity/source/span/phase parity, Hosted operation names,
emitted Core IR evidence in passing full programs, rule-to-fixture evidence,
and same-binary native catalog/command/record contracts. The executable invokes
`validate MANIFEST.json native-conformance.json` itself; it does not borrow a
report from another compiler. Every failed check remains visible and the exit
status is nonzero. Qualification here means this declared matrix; release
size, RAM guards, fixed-point builds, dynamic branch tracing, and complete API
ABI/overload coverage remain separately reported requirements.

## Runtime programs and frontend-only fixtures

Full programs retain their original declarations and main bodies as real module
source files. A separate script driver in the same logical module contains an
explicitly unsafe call to `main` and a uniquely hashed typed result trailer.
This preserves module grammar: a prohibited module-level mutable declaration
does not accidentally become a permitted script local. `--entry-mode
script-body` keeps the legacy transform for diagnosis and cannot qualify. Only that trailer is removed from user stdout. The runner
compares the i32 return value, byte-exact stdout/stderr, checked versus target
fault evidence, prior filesystem mutations, and observable cleanup output.
A raw checked/target fault from the evaluator process is an unhandled executor
fault, distinct from a reported interpreter fault. A positive program that
faults on both sides does not pass merely because the faults agree.

Declaration-only or unresolved-prototype positive fixtures receive
`frontend-pass`, never an execution pass. Their source is checked without
calling unimplemented functions or adding a fake main returning zero.
`completes` links separately authored full programs to canonical fixtures. The
gate requires actual passing runtime evidence for each such fixture. The
resource initializer, resource return transfer, cleanup-owner borrow, module
`when`, enum switch, parameter modes, nested resources, resource operations,
byte representation, and type-shape variants have concrete return/output
anchors. Canonical `done(R r)` is an invalid unmarked by-value resource
parameter under OPENC-RESOURCE-NOCOPY-001; its meaningful complete variant
uses `done(own R r)` and records this correction explicitly.

The three canonical finite loops `flow_loop_preinitialized`, `slice_sum`, and
`subslice` must complete with values 4, 6, and 5. Their historical timeouts are
failures. Only `infinite_budget.p`, whose source explicitly loops forever, may
receive `budget-observed` for a native timeout and a VM SH28-STEPS diagnostic.
That status is a resource-budget test, never a successful execution claim.
`compound_update.p` independently requires `1 += 2` to produce 3, preventing
matching native/VM mistakes from being counted as correct.

## Actual diagnostics and the catalog contract

The parser consumes actual native `ERROR` flow/project records and shared
`ACCEPTANCE_DETAIL category reason source byte length` records. It compares
them with VM OPENC records and `error[SH28-ACCEPTANCE]: category=... reason=...`
records. Source paths are mapped through real native UNIT records and the VM's
reported original/imported source identities. Byte offsets, lengths, logical
lines, Unicode-scalar columns, explicit flow phases, and ordered detail records
are compared. Parser records follow the primary causal identity/span contract
(OPENC-DIAG-PRIMARY-001); differing recovery cascades are retained separately.
Shared acceptance/flow detail identities are compared in order with identical
repetitions collapsed for identity comparison; duplicate counts and raw streams
remain in the report. Catalog phases supply the interpretation of parser records that
do not carry an explicit phase field. Generated locations do not substitute
for an original source span. Aggregate category counts without the necessary
detail spans remain unproven.

`diagnostic_gap_details` identifies observed missing categories/spans,
unmapped sources, unknown catalog phases, and differing wire identities. An
unknown wire ID is retained literally; its category never manufactures a Core
catalog ID or phase. Both raw streams remain available for compiler handoff.

A parser-only wire ID can obtain its actual producer phase from an additional
same-binary `--parse` observation with identical original source, rule, byte
offset, length, line, and column. The VM's `SH28-MODULE-SYNTAX` wrapper supplies
the corresponding producer. This does not add a normative catalog entry;
`wire_rules_without_catalog_entry` retains that independent limitation.

Structured compiler warnings are compared separately by rule/source/span/phase
and excluded from program stderr. Their raw streams and the VM's initial
diagnostic-buffer newline are retained. The standard warning fixture requires
an actual warning from both executors with the expected primary ID; equal
streams carrying a different ID cannot pass. The legacy fixture
`invalid/flow_unreachable_after_return` now expects
`OPENC-STMT-UNREACHABLE-001`, the normative ordinary-code warning.
`OPENC-FLOW-REACHABLE-001` instead has canonical evidence in
`valid/flow_out_early_return` and a required independent runtime probe,
`core/flow-returning-branch`. The latter calls both paths of a function whose
returning branch leaves a local uninitialized while its continuing branch
initializes that local; the sum must be 18. A shared native/VM rejection of this
valid program fails qualification.

For module-cycle diagnostics the native diagnostic project includes the exact
same import-only adapter source as the VM project. The VM attributes a cyclic
module to every member source; native diagnostics identify the original
import-bearing sources. The harness explicitly normalizes a cycle record on
its own generated `import system.io;` stub only when its rule, name phase,
source identity, byte zero, full 18-byte length, line one and column one all
match. Any other generated record fails. The raw comparison, including the
extra VM record and its mismatch, remains in
`diagnostic_adapter_contract.generated_diagnostic_normalization.raw_comparison`.
The normalized comparison independently requires identical original-file
diagnostics in native and VM, and unchanged original diagnostics against an
additional canonical native project observation. Generated records cannot
supply original-file evidence. The shipping native build still checks the
original project.

These structured lines are compiler diagnostics and are removed from program
stderr before comparing user effects. Arbitrary continuation text is retained.
The harness never creates an OPENC rule ID from a category, reason, or source
pattern. `diagnostic_gaps` is the actual native/VM wire-parity gate.
`core_rule_identity_not_directly_matched` separately identifies fixtures whose
raw wire records do not directly carry the catalog primary ID. Each row's
`native_catalog_contract` retains the independent same-binary CLI adapter
result, including whether the rule was directly observed or matched through
the fixture contract. These two forms of evidence are not interchangeable.

Modules are never flattened. The VM adjacent manifest adds the script driver
to the original entry module while retaining every original source. Diagnostics
from original files keep their source identities; driver diagnostics never
stand in for a fixture location. Multi-source cases pass only on their observed behavior/diagnostics.
Public resource-API probes explicitly load all six embedded public modules for
VM execution and native IR observation. The actual native file-CLI build still
receives only its source file, so an unavailable public API cannot be hidden
by a project fallback.

## Inventory limits and regressions

Only IR in the conservative static call graph from the actual entry function
can supply full-program IR/API candidates. Uncalled library wrappers and dead
helpers remain in the full emitted inventory but cannot close coverage gaps.
Hosted API names also require a matching source call in that same passing
program. Calls do not carry overload identities, so functions sharing an
emitted name remain candidates; dynamic execution and branch hits are unknown.

Four public Hosted boundary programs independently anchor empty/invalid UTF-8,
scalar/byte endpoint status, zero/oversized/exact buffer copies and moves,
buffer clearing, missing-file status, file append/empty content, path join
content and lexical normalization. They require fixed successful returns and
stdout in addition to native/VM parity and filesystem content hashes. These
representative branches do not claim exhaustive API/ABI coverage.

For staged canonical builds, compiler inventory sources are auto-detected at
`input/snapshot/compiler/selfhost/source`. `--source-inventory` can select an
explicit frozen directory. Emitted IR comes from the actual candidate's
`--semantic-ir-native` output by default, using the native backend's actual
compact-update mode. `--ir-observation-mode shared` selects the ordinary
`--semantic-ir` observer for diagnosis; it cannot provide native optimized
opcode evidence. `compact_update_full.p` independently requires return 146 and
stdout `15:128:3`, and its observed entry IR must actually contain
`local.update.immediate` to supply that opcode's coverage. Static source
dispatch, emitted opcodes, and call-name
presence are reported as candidates, not dynamic opcode/branch hits or proof
of every overload. No missing Core/Hosted operation is silently treated as
supported. Filesystem hashes do not observe handles, registry, network, or
unrelated external process mutations. Persistent sessions use explicit
expectations rather than a fictitious persistent native-session oracle. The
cleanup-borrow probe explicitly copies its ref parameter to a value before I/O,
so a ref-to-value overload defect cannot prevent cleanup from being exercised.
The original direct ref-to-I/O behavior is retained as its own session probe.

Run the harness regressions with:

```powershell
& 'C:/Users/windows10/AppData/Local/Python/pythoncore-3.15-64/python.exe' -B tests/sh28_core_differential/test_diagnostic_evidence.py
```

The checks prevent missing spans, generated locations, wrong source identities,
changed acceptance reasons, and count-only failures from becoming parity passes.
They also check diagnostic stream separation and finite-loop budget policy.

The authorized diagnostic follow-up adds actual counter-site acceptance node
emits and a source-span serializer for cross-file duplicate declarations. Other
compiler defects are handed to their native/VM/Hosted owners. This work performs
no guard changes, commits, or pushes.
