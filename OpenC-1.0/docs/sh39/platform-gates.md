# SH-39 native Windows/platform gates

## Registration handoff

Register these seven coherent units together in the private compiler module:

- `compiler/selfhost/source/sh39_platform_gates.p`
- `compiler/selfhost/source/sh39_platform_gates_pe.p`
- `compiler/selfhost/source/sh39_platform_gates_abi.p`
- `compiler/selfhost/source/sh39_platform_gates_runtime.p`
- `compiler/selfhost/source/sh39_platform_gates_winmd.p`
- `compiler/selfhost/source/sh39_platform_gates_modules.p`
- `compiler/selfhost/source/sh39_platform_gates_scalars.p`

Entry point:

```openc
unsafe bool sh39_platform_gate(text compiler, text root, text output,
    text gate_name, ref DBuffer report)
```

Gate names are `abi-x64`, `pe-runtime`, `winmd`, `windows-modules`, and
`native-scalars`. `compiler`, `root`, and `output` must be absolute paths.
The output parent must exist; the gate output directory must **not** exist.
The report buffer must be initially empty and have at least 20 MiB capacity.
The gate appends a complete JSON document and writes `output/report.json`.
Any failed assertion, missing input, changed input, failed capture, reused
directory, or failed report write makes the return value false. Unknown names
return false without claiming a report. No global registration, dispatch,
qualification-core, project, or historical certificate file is changed here.

Dependencies are the existing `DBuffer`/`JsonState` primitives, JSON scanner,
SHA-256 implementation, `sh39_process_capture`, `sh39_host_*`,
`sh39_library_*`, `sh39_audit_name`/`sh39_audit_close`,
`sh39_semantic_name`, and `sh39_write_new`/status helpers. Production units
use only builtin operations from the six empty provider modules; they use no
public SDK collection, filesystem, process, or byte-container types.

The parent should route the five gate names through this entry point in its
guarded qualification worker. These are concrete retained component gates,
not closure of the complete SH-39 qualification matrix.

## Retained coverage

The original first-party Python files are hash-frozen *inventory authorities*,
read as data and never launched. They are not independent comparison tools.

| Gate | Authority and retained mode | Full observed assertions |
| --- | --- | ---: |
| `abi-x64` | `scripts/verify_sh15_windows_x64.py --enforce` | 28/28 |
| `pe-runtime` | `scripts/verify_sh16_pe_runtime.py --current-runtime` | 37/37 |
| `winmd` | `scripts/verify_sh17_winmd_projection.py --compiler=...` | 29/29 |
| `windows-modules` | `scripts/verify_sh18_windows_modules.py --native-only` | 32/32 |
| `native-scalars` | `scripts/verify_sh19_native_scalars.py --current-runtime` | 68/68 |

Counts include extra admission, binding, inventory, and environment assertions.
All original assertions in these modes are retained; there is no selection
option or passing unsupported placeholder.

### ABI

Two fresh supplied-compiler `--windows-x64-substrate` observations must be
byte-equal. Assertions preserve the complete LLP64 model, five positional
mixed arguments, hidden-return argument shift, twelve exact instruction
sequences, forward/backward REL32 and ABS64 records, four unwind encodings,
runtime-function record, layouts, dependency declarations, and target ABI.
Only exact, recognized benign instruction sequences are made executable.
Execution preserves the original integer-six, floating-four (11.5), direct
and indirect aggregate, hidden return, callback, stack alignment, RBX, XMM6,
variadic float duplication, and function-table registration/lookup/deletion
expectations. Memory transitions from writable to executable/read-only;
instruction caches are flushed using the existing native helper.

**TinyCC**, at `third_party/tinycc-win64/tcc.exe`, is the genuine independent
C layout/bitfield/variadic ABI comparison compiler, verification-only. It
compiles the retained declarations in `tests/sh39/platform-gates/abi-comparison.c`
into a fresh comparison DLL. This DLL also supplies a typed floating-call
adapter. Windows `kernel32.dll` and `ntdll.dll` supply the OS observations.
Historical assertion labels containing `oracle` remain unchanged; they refer
to the TinyCC comparison, never to the old first-party driver.

### PE runtime

Two console emissions and one Windows-subsystem emission preserve byte
determinism, source-profile records, rejected non-profile source and unwritable
output, AMD64 PE32+ headers, seven exact sections, all alignment/overlap and
permission assertions, entry point, zero timestamp/checksum, ASLR/NX/high
entropy, subsystem-only byte difference, the exact 30-symbol current-runtime
KERNEL32 import list and IAT, four location-relative DIR64 relocations,
complete TLS directory, two sorted runtime functions and both exact unwind
records. The original Unicode argument, stdout, native heap-backed file read,
exact proof-file write, panic text, and no-assembler/linker records are checked.

### WinMD

Preserves pin/contract/manifest schemas and identities, all thirteen table-row
counts and sixteen attribute counts, the five PE/CLI stream dimensions,
dependency declarations, all seven ordered modules and complete file hashes,
every marker in the eleven preservation families, and five authored reader
units. Actual declarations from every generated source are freshly checked by
the supplied compiler; only blank and `//` lines are removed, as in the retained
driver. This is the retained non-`--regenerate` mode; it does not claim optional
WinMD regeneration, repeated projection, or the optional 240-second generation
budget. No WinMD download, Python metadata parser, or legacy driver is used.

### Friendly Windows modules

All twelve modules, seven raw imports, ten resource families, ten exact cleanup
operations, UTF boundaries, unsafe owned-text view, statuses/options, core-language
separation, provider contract and secure Unicode/system-DLL loading assertions
are checked. The original entire project is checked and natively built with
`--no-cache`, including exact timings schema, source count, zero TinyCC phase,
silent stdout and no generated C. Its unchanged full behavior program runs in
a fresh working directory with its own `build-output` directory; exact Unicode
stdout, file removal and complete import restrictions are checked. The benign
`cmd.exe /d /c exit 7` child is the original OS process-lifecycle dependency,
not a batch implementation of this gate. No window is created or polished;
the original desktop/empty-rectangle graphics checks are retained.

### Native scalars

The complete 52-case inventory is in `native-scalars.json`, hash-frozen by the
native implementation. It includes the original 600-local stack source,
aggregate/reference/status/text/array/slice/optional/enum/float/scalar cases,
all checked-failure and rejection cases, exact four console/cleanup outputs,
and the allocation-budget diagnostic. The original general-project recursion,
loops and six-argument ABI program is built twice and run; exact KERNEL32-only
imports, nine current-runtime unwind entries, ordered disjoint code ranges,
complete version-one unwind records and deterministic PE bytes are required.
The complete fresh tree is checked for `.c`, `.obj`, `.o`, and `.rsp` files,
without following reparse points. Scalar success is explicitly **not** full
SH-19 milestone closure.

## Guards, binding, and safety

Every child is launched hidden, suspended, and assigned to the existing native
job guard before execution. Capture defaults remain 268,435,456 bytes private
and 67,108,864 bytes working set, with bounded output. Exact commands, guard
state, exits, stdout/stderr bytes, timings, private/job-private peaks and working
set peaks are retained. The module gate keeps the original 120-second compile
and 30-second execution limits; scalar commands retain 30 seconds. PATH is
temporarily System32-only for module/scalar runs and explicitly restored.

The scalar corpus's **native runtime** budgets are distinct from the process
capture defaults: a 268,435,457-byte allocation must fail with the original
256 MiB diagnostic; ten scoped 67,108,864-byte allocations must be reclaimed.
These specific corpus cases have not been replaced by the capture guard.

Reports bind the supplied compiler, seven port units, frozen authority,
all consumed fixture/project/source/target/metadata inputs, and produced proof
artifacts to SHA-256, with a final unchanged-input check. The supplied compiler
is used for every first-party observation/build/check. No old certificate or
old verifier output is reused. TinyCC is required only for its explicit SH-15
independent comparison, never for producing the OpenC proof images.

`pe-rejection-fixtures.p` contains only in-memory inert defensive format data:
empty/bad signatures, truncated section data, out-of-range header offsets,
excessive section count, and rejection of virtual-only/unmapped RVA reads.
These bytes are never loaded or executed. Positive runtime and scalar programs
are unchanged benign programs; no exploit payload or safeguard bypass is used.

## Observed exact-image result

All five full gates passed against:

- Compiler: `build-output/z28/sh39/initial/metadata-isolation/live-relative.exe`
- SHA-256: `1d6ee1776c058dbb29773a37d8c1f797dd04b3b861224af81b8ac4d463324adf`
- Size: **14,252,544 bytes**, **1,669,632 bytes above** the 12 MiB goal;
  below the 20 MiB architecture-warning threshold, not below the goal.
- Runner: a private-module test build using the six explicitly empty builtin
  provider modules; native guarded build succeeded (36,016 ms).
- Evidence: `tests/sh39/platform-gates/observed-01-*/report.json`, adjacent
  generated fixtures/artifacts, and the five `*-measurement.json` outer guard
  reports. Outer job-private peaks ranged from 58,593,280 to 149,577,728 bytes;
  outer working-set peaks remained below 21 MiB. No guard was widened.

These observations bind one supplied image, not a future integrated image.
Parent registration and a new same-binary full-matrix qualification remain
separate work. No commit, push, release, or certificate-limit change is made.

Additional native tests pass in `parser-selftest-measurement.json`,
`reused-directory-measurement.json`, and `missing-compiler-measurement.json`.
The parser tests execute only valid test code over inert byte arrays. Reusing
an already successful gate directory returns failure without modifying its
report. Supplying a nonexistent compiler returns failure without creating a
gate directory. The private test driver takes
`GATE ABSOLUTE_COMPILER ABSOLUTE_ROOT ABSOLUTE_FRESH_OUTPUT`, or
`parser-selftest`; its project includes `driver.p` and
`pe-rejection-fixtures.p` instead of the compiler's main entry. Local `.local-*`
files are development harness artifacts, not product executables or a gate
implementation dependency. The parent embeds the seven production units.

The defensive-test driver rebuild also succeeds under unchanged guards
(22,782 ms; peak job-private 267,862,016 bytes, peak working set 62,197,760
bytes). Two earlier full-CLI test-harness rebuild attempts hit the compiler's
checked allocation failure. Removing the test harness's unused CLI entry and
unused CLI-only declarations resolved that test scaffolding issue; no
production source or compiler budget was changed. The 194/194 full-gate
observations precede only test/documentation edits; all seven production
units remain byte-identical to their passing run inputs.

## Fresh ports4 replay

All five full platform gates also pass in fresh `tests/sh39/platform-gates/ports4-*`
directories against `build-output/z28/sh39/initial/openc-ports4.exe`, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`:
ABI 28/28, PE runtime 37/37, WinMD 29/29, Windows modules 32/32, scalars 68/68.
Adjacent `ports4-*-measurement.json` files retain the outer guards. These are
new observations, not an assembly of older reports. Size is 15,371,776 bytes,
2,788,864 above the 12 MiB goal and below the 20 MiB warning threshold.
No complete SH-39 matrix claim follows from these five retained component gates.

The same five complete gates were freshly rerun on `openc-ports5.exe`, SHA-256
`755f88808c6652491d557813b652ed6ae4a4eb9fe1f6799c747a46273f003fc6`,
with unchanged counts 28/28, 37/37, 29/29, 32/32 and 68/68. Evidence is in
`tests/sh39/platform-gates/ports5-*` and adjacent outer measurement files.
This image is 15,458,816 bytes, 2,875,904 above the 12 MiB goal and below the
20 MiB architecture-warning threshold. Earlier-image reports are not substituted.
