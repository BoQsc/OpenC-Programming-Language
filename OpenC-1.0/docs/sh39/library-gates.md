# Retained SH38 library gates

## Native interface

`unsafe bool sh39_library_gate(text compiler, text root, text output, text gate_name, ref DBuffer report)`

Accepted names are `sh38-data`, `sh38-utilities`, `sh38-documents`, and
`sh38-binary`. The caller supplies an empty report buffer (16 MiB recommended)
and a fresh output directory. Reports are newly produced from actual compiler
builds, native executables and OpenC `script` invocations; no Python executable
or legacy report is launched/read. The parent registers these compiler sources:

- `sh39_library_gates.p`
- `sh39_library_gates_run.p`
- `sh39_library_gates_external.p`
- `sh39_library_gates_internal.p`
- `sh39_library_gates_abi.p`
- `sh39_library_gates_inventory.p`
- `sh39_library_gates_utilities.p`

All compiler-side state is JsonState, DBuffer, plain private structs and raw
Win32/private platform calls; public SDK resource types are confined to generated
test programs, never imported into the compiler's six-builtin module universe.
The existing parent `Sh39Capture` provides cwd/stdin, separate streams, suspended
creation and Job assignment before resume, completion/exit/timeout/resource flags.
Commands quote argv, bind compiler and source hashes, enforce 256 MiB compiler
private / 64 MiB working-set and original per-case runtime bounds, and reject
incomplete observations. Source/project hashes are checked again after the gate.
Complete failure reports are written too; missing cases can never grant PASS.

## Authorities and retained inventory

Authorities are the actual files selected by `verify_sh38_final.py` and its
proposal matrix, not a substituted smaller test set:

| Gate | Authority | Observations |
| --- | --- | ---: |
| data | `compiler/selfhost/verify_sh38_data.py`, including mandatory allocator/cache/persistent probes | 62 |
| utilities | `compiler/selfhost/verify_sh38_utilities.py` and `verify_sh38_wide_copies.py` | 376 |
| documents | `compiler/selfhost/verify_sh38_documents.py` | 50 |
| binary | `compiler/selfhost/verify_sh38_binary.py` | 27 |

`tests/sh39/library-gates/*/inventory.json` contains complete case identities,
modes, argv, goldens, source digests and authority digests. The compiled registry
pins each inventory. Fixture `.p` files retain the original in-program assertions;
goldens are separately hashed exact UTF-8 bytes. Native and script modes execute
the same assertions. Authored maintained samples retain their safety checks,
exit codes, stderr and independent on-disk postconditions.

Data retains all 23 API/scope cases in both modes, reserved-owner negatives,
three maintained-report cases in both modes, the exact five-cell persistent
protocol/events check, the 12,000-release/alignment/16 MiB/32 MiB/8192 allocator
probe, and all six named cache ownership/invalidation checks. Internal probes
rebuild the frozen selfhost project with exactly one renamed compiler entry;
they do not call a substitute implementation.

Utilities retains 326 parse vectors, 231 format vectors and 20 byte vectors,
all malformed hex/base64 cases, clock bounds, random length/difference/byte
diversity, cleanup/limits/reference/array/status checks, and all wide-copy
operations in native, module-COFF and script modes. Numeric goldens are derived
from an independent binary64/BigInt decimal and Python-compatible MT19937 model
at authoring time; production qualification uses only the frozen inputs/goldens.
No target formatter is used as its own oracle.

To avoid repeating a costly cold script frontend for every four-number batch,
only script parse/format/vector invocations are combined by operation. Every
original batch ID and golden is still compared, and the complete concatenated
output must match before any member passes. The dispatcher substitutes a bounded
TextList argument lookup for process argv; the retained assertion body is not
relaxed. Shared invocations retain 64 MiB peak bounds and a 180-second total
bound, stricter than separate 180-second batches. Native observations remain
separate. No observation from a prior gate/report is reused.

Wide-copy probes recognize exact emitted legacy word/byte and new volatile-XMM5
SIMD encodings. Each native and COFF image is independently inspected, then its
actual copy bytes execute in a separately guarded native probe. All eight sizes
and eight overlap/alignment displacements are checked: complete canary/payload
buffers, flags, RCX/RSI/RDI/R10/R11/RAX/RDX/XMM0/R9. The independent forward-copy
model uses the recognized instruction width (8-byte words or atomic 16-byte
loads/stores); SIMD paths that do not write RAX must preserve its entry sentinel.
This explicitly models the new encoding rather than dropping the old ABI checks.

Documents retains 14 API cases, six independent external-actor cases and five
maintained sample/error cases in both modes. The OpenC actor waits for exact
`READY\n` before modifying/creating/deleting/locking the file, then sends `go\n`.
Its target is Job-supervised through system.task; the actor itself is guarded by
the parent capture. Final file bytes/existence and temporary-save cleanup are
checked independently of target stdout.

Binary retains all six API cases in both modes, all 30 malformed/oversized
fixtures, child exit/streams, maintained inspect/error/supervised-launch cases,
actual compiler section count and the maximum 16 MiB input. The deterministic
PE/COFF assets and mutations are generated by native byte operations from the
frozen inventory, not copied from an old result.

## Executed component evidence

Fixture migrations retain all original assertions and goldens. Stronger
ownership checking exposed negative-constructor tests which returned their
original failure code on unexpected success without destroying the newly owned
result. Those failure paths now consume that result first, and still fail with
the same code. A combined out-status guard is also split before reading its out
values. Explicit `compatibility_adjustments` and newly pinned fixture/inventory
hashes document the changes; no expected output/error code is relaxed.

Latest fresh-producer diagnostics use `openc-automation.exe` (14,235,648 bytes,
above the size goal). After those repairs:

- `binary-6/report.json`: **PASS 27/27**, unchanged compiler/source.
- `documents-6/report.json`: **PASS 50/50**, unchanged compiler/source.
- `data-5/report.json`: **62/62 assertions pass**, but whole-runtime source
  bindings changed during parallel edits, so the gate correctly remains FAIL.
- Utilities' complete 376-observation rerun is in progress; the older failed
  diagnostics below are not replaced by a claimed pass.

Both native image reads (admission and real-compiler section inspection) permit
above-goal images strictly below the redesign warning; goal status stays false.

Artifacts are in `build-output/sh39-library-gates/`. The isolated component
links the actual seven owned gate sources, the actual parent capture source,
and snapshots of required existing compiler helpers. It is not a replacement
compiler or a claim that the finished integrated executable is qualified.

Target compiler for initial runs: `build-output/z28/sh39/initial/openc-runtime2.exe`
(12,539,392 bytes, below 12 MiB). Each native build and run is freshly observed.

- `binary-1/report.json`: **PASS, 27/27**, compiler/source unchanged. Slowest
  runtime 38,203 ms; maximum-input script used 42,004,480 private/Job-private
  bytes and 43,122,688 working-set bytes, below original bounds.
- `documents-1/report.json`: 38/50 pass. All 12 actor cases were blocked by an
  actor-helper shadowed variable, corrected in the owned source. A fresh complete
  run is required; these observations are not relabelled PASS.
- `data-1/report.json`: all 55 public/worker observations pass. The allocator/cache
  rebuilds encountered another track's `flow_ownership_status.p:115` shadowing
  error. Inventory was edited during this diagnostic, so its immutable-input
  flag correctly fails. A fresh 62-observation run is required.
- The first unbatched utility diagnostic was stopped and replaced by the native
  batched implementation; no partial result is accepted or imported.

## Task snapshot stability

`system.task` now exports `ResourceSnapshot` and safe
`resource_snapshot(ref const Task, out ResourceSnapshot)`. The host measurement
adapter calls it instead of reading Task.state. The module owns all layout
knowledge and reuses admitted K32GetProcessMemoryInfo (no new slot).

`library-gates-task-snapshot.p` builds/runs on runtime2 and prints
`task-resource-snapshot-ok`: live counters, a deliberately closed native handle
(status 3), and a zero-handle slot (status 2). The disk-host accessor test also
prints `host-public-ok`. The ownership-negative
`library-gates-task-snapshot-closed-negative.p` is retained separately: runtime2
and pool2 currently accept it unexpectedly, which is an exposed Core ownership
checker regression, not a passed safety test. Closing consumes the task by
contract; no supported client may snapshot a consumed value.

Latest checkpoint: `openc-all-tracks.exe` rejects that negative with
`OPENC-OWN-USE-AFTER-MOVE-001` (and SAFE-INIT), exit 1. This supersedes the older
runtime2/pool2 negative result, without changing those historical observations.
The canonical aggregate project also checks successfully using pool2 after the
audit-refresh status-guard correction (`build-output/sh39-host/check-checkpoint.out`).

The utilities-2 complete diagnostic records 214/376, not PASS: 160 script numeric
observations exceed the VM instruction budget when combined into whole-operation
batches; both emitted-copy ABI probes exit 70. Batches are now bounded to eight
numeric inputs, retaining every original row and golden. Fresh diagnostics are
running; no failed observation is promoted without execution.

Native image admission now reads up to 20 MiB and permits component execution
above the 12 MiB goal, strictly below the redesign warning. Reports separately
record actual bytes, goal status and warning status. `documents-3/report.json`
correctly records 13,980,160 bytes and `compiler_size_goal_met: false`. Its 0/50
result is blocked by embedded system.data ownership diagnostics at lines 96,
122 and 517; this is not a harness pass or a size-goal pass.

Parent owns final source registration, entry dispatch, full selfhost/embedded
rebuild, the Core checker fix and complete-matrix qualification. No unported
obligation is treated as an oracle, waived or claimed complete here.

## Latest retained-library checkpoint

On the exact `openc-automation.exe`, 14,235,648 bytes,
SHA-256 `e106fe4444751c081fbb70b60c281a5b4a58823f12f6d423ed33afdf487661c7`,
fresh binary-6 is PASS 27/27, documents-6 PASS 50/50 and utilities-7
PASS 376/376, each with unchanged bindings. The unsigned ABI sentinels are
constructed from their exact 32-bit halves, preserving every register/canary
assertion without a checked signed-literal conversion trap. The image is above
the 12 MiB goal; the verifier's less-than-20 MiB admission is not a goal pass.

Data-7 remains **FAIL**, despite 62/62 semantic observations: concurrent
canonical compiler source changes invalidate its immutable-input check.
All six allocator/cache observations execute freshly; they are not merged
with an older report to manufacture a gate pass. A stable-source complete run
on the new cohort remains required. Task-4 is separately PASS 38/38 on the
same automation image; network's complete new-cohort 73-row run remains
unqualified until its SDK and internal actor dispatch are integrated.

## Fresh ports4 cohort

All four complete gates now PASS on one exact supplied image:
`openc-ports4.exe`, 15,371,776 bytes, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`.
Fresh reports under `build-output/sh39-library-gates/ports4-{data,utilities,documents,binary}-1/`
record data **62/62**, utilities **376/376**, documents **50/50** and binary
**27/27**, each with `source_and_compiler_unchanged: true`. Data includes the
fresh allocator/cache probes, not observations assembled from earlier runs.
The final executable hash is unchanged. The image remains above the 12 MiB goal.
These are complete retained component-gate results, not full SH39 qualification.
