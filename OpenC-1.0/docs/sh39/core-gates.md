# SH-39 retained core gate ports

## Frozen registration handoff

Eight new production units are coherent for component-only registration:

- `compiler/selfhost/source/sh39_core_gates.p`
- `compiler/selfhost/source/sh39_core_gates_diagnostics.p`
- `compiler/selfhost/source/sh39_core_gates_snapshot.p`
- `compiler/selfhost/source/sh39_core_gates_handoff.p`
- `compiler/selfhost/source/sh39_core_gates_integer.p`
- `compiler/selfhost/source/sh39_core_gates_arguments.p`
- `compiler/selfhost/source/sh39_core_gates_pool_inventory.p`
- `compiler/selfhost/source/sh39_core_gates_pool.p`

No shared matrix, project, dispatch, or registry file is changed by this track.
All eight pass a private-provider CHECK and native build with the supplied
ports4 image. The temporary test support must be split into bounded source
units: concatenating all 152 support declarations into one artificial source
caused a native producer crash; seven 24-declaration-or-smaller files build
successfully. Production units and assertion inventories were not changed to
achieve that result.

The common dependency is the existing guarded capture/DBuffer/JsonState/library
helper set and the registered platform gate helpers. No production unit uses
public SDK container/filesystem types. Maintained controllers and native test
actors are OpenC; legacy Python is read only as hash-frozen inventory data.

## Entry points

All paths must be absolute; the output parent must exist and the output
directory must not exist. Supply an initially empty report buffer with 20 MiB
capacity. Functions return false for failed assertions or report publication.

```openc
unsafe bool sh39_core_gate(text compiler, text root, text output,
    text gate_name, ref DBuffer report)
unsafe bool sh39_core_argument_gate(text compiler, text root, text output,
    ref DBuffer report)
unsafe bool sh39_core_statement_snapshot_gate(text compiler, text root,
    text output, text source_project, ref DBuffer report)
unsafe bool sh39_core_integer_snapshot_gate(text compiler, text root,
    text output, text source_project, ref DBuffer report)
unsafe bool sh39_core_pool_gate(text compiler, text root, text output,
    text source_project, ref DBuffer report)
```

`sh39_core_gate` accepts exactly `array-initializers` or `indexed-bindings`;
unsupported names do not return success. Other entry points correspond to
`argument-snapshot`, `statement-handoff`, `integer-boundaries`, and
`native-worker-pool`. The statement/integer convenience functions without
`_snapshot` default to `root/compiler/selfhost/openc.project.json`.
Qualification should instead provide the immutable producer project matching
the exact candidate. A changing shared checkout is not an immutable snapshot.

## Exact-image observations

Candidate: `build-output/z28/sh39/initial/openc-ports4.exe`.

- SHA-256: `cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`
- Size: 15,371,776 bytes, **2,788,864 bytes above the 12 MiB goal**, below the
  20 MiB architecture-warning threshold. This is not a below-goal image.

Fresh reports under `tests/sh39/core-gates/ports4-*` record:

| Gate | Exact-image result | Qualification availability |
| --- | --- | --- |
| array-initializers | PASS 15/15 | Complete retained candidate-only inventory |
| indexed-bindings | PASS 13/13 | Complete retained candidate-only inventory |
| argument-snapshot | PASS 13/13 | Complete four payloads, concurrency, CLI and loader controls |
| statement-handoff | Controller returned 1 without a report | Blocked; no ports4 pass |
| integer-boundaries | FAIL 21/23 with private providers | Noncompact control failed strict resource guard; 28 comparisons not executed |
| native-worker-pool | FAIL 5/9 | Original source/unwind map precondition rejected; no fault image executed |

Do not combine the older `90a9...` observations with these rows. Older
handoff 9/9 and other earlier component results are development evidence only.
The five platform gates were independently rerun, in full, against this same
ports4 image; their fresh reports are under `tests/sh39/platform-gates/ports4-*`.
Neither family constitutes the full SH-39 matrix.

## Coverage retained

### Arrays and indexed bindings

Preserve the complete original valid projects, both `1` and `auto` source-chunk
modes, all check/build/run guards, exact stdout and empty stderr, identical
binary bytes, all six array rejection programs, and all four indexed-binding
rejection programs. Every rejection requires nonzero check and build exits,
`SEMANTIC_ERROR`, no image, and byte-exact check/build diagnostics between
modes. Optional baseline-compiler comparison is not silently claimed when no
baseline was supplied. The retained 256 MiB disk-headroom admission is enforced.

### Argument snapshots

The original snapshot source is unchanged in `argument-snapshot.p`, including
the short source/constant-budget sensitivity. It receives no extra API support
source. Both EXE and DLL are produced by the supplied compiler. All original
payloads are retained: none; quoting/backslash arguments; empty/Unicode/emoji
arguments; and a 4096-byte argument. EXE output is compared exactly for all
three repetitions. Fresh native OpenC DLL hosts release 16 threads together,
alternate count-first/hash-first initialization, and validate every argument
fingerprint and count for 32 repetitions. The original three worker-prefix
arguments are carried as inert argument data, including the authority path;
no Python file is launched.

The Windows **CommandLineToArgvW** API is the genuine independent command-line
comparison. It is dynamically loaded, its allocation is freed, and its Shell32
reference is released before candidate calls. The new OpenC hosts are
first-party test implementations, not independent comparison compilers or
legacy-driver oracles. Their loader EXEs must be AMD64 PE32+, import only
Kernel32, and have no delay imports.

The unchanged short `D_HOSTED_CLI` fixture must pass. Loader balance retains
all 32 serial and eight concurrent cycles, every 16-thread/32-call join, borrowed
module-handle observations, before/after Shell32 and candidate-unload evidence,
and the full terminal summary. A fresh intentionally retaining benign DLL must
be detected at `after_unload_shell32_present`; a preloaded Shell32 baseline
never passes. Hosts allocate no visible windows. First-party API support uses
the existing private native bridge instead of unsupported arbitrary FFI aliases.

### Statement handoff

`statement-handoff-current.p` retains every live adjacency, parent construction,
input-order/tie/absence, reinitialization, bounded randomized comparison, body,
lowering and COFF assertion from the original probe. Only the exact retained
`--current-contract` migration is applied: retired one-byte allocation facts
become independent one/two-byte allocations across functions with checked
contents; all 14 raw cleanup registrations and all three stable buffer-owner
registrations are preserved. Original and migrated fixture hashes are pinned.

The full declared compiler source project is copied to fresh files and bound.
The unused CLI entry is renamed and its unused body is removed in the temporary
test harness, not in production. Both `1` and `auto` modes must build, run all
internal assertions, print exactly `statement-handoff-ok\n`, and produce equal
bytes. A missing report is a blocker, never a component pass. A diagnostic-only
variant explicitly declaring the six empty builtin providers passes CHECK;
this is not a full gate result or a production-source change.

### Integer boundaries

Retains all four original projects in serial/adaptive modes and their exact
zero/70 exits and stderr. The complete frozen 28-case current-cleanup inventory
is `integer-compact-current.json`: all ten integer widths, assignment-result
semantics, three noncompact byte-equality fallbacks, escaped-local and loop
updates, native scope cleanup, and twenty signed/unsigned overflow/underflow
cases. Every compact case has baseline/candidate and serial/adaptive builds,
exact runtime streams, within-side byte equality, fallback cross-side equality,
and the original instruction-count reduction assertion.

The noncompact control is a fresh first-party OpenC compiler built with exactly
one documented policy replacement in a copied source project. It is a
controlled comparison, not an independent oracle. The supplied candidate must
build it under the original strict 256/64 MiB limits. Ports4 sampled
70,176,768 bytes WS versus 67,108,864 allowed in the public-provider run; the
private-provider replay reaches 67,280,896 bytes, still 172,032 above the
unchanged limit. Both controls are rejected; the 28 differential cases are not
claimed executed. The shared input project changed during the initial run and
the final binding check correctly fails. Private replay input bindings remain
unchanged, but that does not turn its resource failure into a pass.

### Native worker pool

The complete implementation retains the two original 4-file/50,000-comment-byte
and 32-file/33,000-comment-byte corpora, valid/invalid programs, serial/four-chunk
controls, normal two/four-flow and native launch evidence, all four missing-API
variants and their cold-cache variants, and all twenty individual creation-site
variants (28 total). Every profile requires identical valid bytes, exact
normalized semantic diagnostics and non-publication on invalid source,
all original cache/frontend/native fallback flags, and exact `pool-ok\n` output.

The original 16 MiB image budget, authored-function/unwind accounting, first two
function names, three/four runtime entries, console entry anchor, ordered ranges,
and exact 3/4/10/2/1 creation-site counts are mandatory preconditions. On the
current shared 590-file source view, the retained name scan has 3,789 authored
functions versus 3,485 image unwind entries. The old ordinal-map condition
cannot pass. An immutable matching source project and an authoritative account
of live-function elimination are needed; offsets must not be guessed.

Fault recipes are restricted to recognized dynamic API strings or one exact
11-byte work-creation sequence in an explicitly owned copy. The latter is
replaced by the original defined zero-result/NOP sequence, preserving PE
headers, length, sections and unwind layout. These are bounded valid-PE
initialization-failure tests, not malformed-format execution, exploitation or
guard bypass. Unknown maps or sequences reject before any copy is run. Only one
owned compiler copy is retained at a time and it is retired after its profile
tests. In the ports4 run the map rejected first: **no fault image was executed**.

## Guard profiles and evidence

Capture defaults remain 256 MiB private / 64 MiB WS. Explicit retained corpus
profiles are separate, recorded on every observation:

- Array/indexed/argument samples: 256/128 MiB, 60 seconds, 2 MiB combined output.
- Handoff builds: 512/256 MiB, 180 seconds; probe execution: 64/32 MiB,
  10 seconds, 4096 bytes.
- Integer corpus builds: 512/512 MiB, 180 seconds; four top executions:
  512/512 MiB, 15 seconds; compact executions: 64/32 MiB, 10 seconds.
- Noncompact compiler build: unchanged 256/64 MiB, 180 seconds.
- Worker-pool samples: unchanged 256/64 MiB, 60 seconds, 2 MiB output.

The development supervisor uses the existing root-only 256 MiB / 64 MiB guard
with an explicit 512 MiB aggregate Job ceiling, allowing the retained child
profiles without relaxing defaults. Every child is assigned before resume and
launched hidden. Reports retain exact commands, exits, streams, limits, timings,
private/Job-private/WS peaks and compiler/source/fixture hashes, with a final
unchanged-input check. Guard files are adjacent `*.guard.json` observations.

No commit, push, release, shared-registry edit, historical-certificate rewrite,
subset pass, unsupported placeholder closure, or full-matrix claim is made.

## Replay and publication blockers

`ports4-private-producer.project.json` is a development replay descriptor with
six explicit empty providers and absolute references to current checkout
sources. Despite its filename, it is **not claimed to be an immutable original
ports4 producer snapshot**. Provide the actual matching immutable producer
project for attribution and worker-pool mapping.

The private-provider handoff diagnostic passes CHECK and its artifact command
exits 0 with `OpenC Windows artifact: PASS (exe)`, but the requested
`handoff-private-inspect.exe` is absent. Thus no successful native artifact or
runtime observation is claimed. Exact command shape:

```text
openc-ports4.exe artifact --kind=exe --source-chunks=1 --project=ABSOLUTE/tests/sh39/core-gates/ports4-statement-handoff/source-snapshot/private.project.json --output=ABSOLUTE/tests/sh39/core-gates/handoff-private-inspect.exe
```

Evidence is `handoff-private-inspect.exe.measurement.json`. Both complete
handoff attempts return failure without publishing a gate report. One failure
path attempts to bind the nonexistent artifact using the shared binding helper;
its incomplete digest record then prevents report publication. This is a
failure-reporting defect, not success. Production units stay frozen for the
parent's current cohort; missing-artifact/report guards must not be bypassed.

The optional `windows-backend`, `sh37-language`, and `sh37-console` extension
ports have not been started. The historical Windows-backend driver additionally
asserts a compiler image below 12 MiB; the supplied ports4 image cannot satisfy
that retained assertion. Its limit is not silently rewritten.

`observation-snapshot.json` records the exact candidate, all eight frozen unit
hashes, successful full-gate rows and explicit blocked/failed rows. Development
artifacts are ignored by the local `.gitignore`. Their total is bounded at
approximately 49 MB, including failed source snapshots. A cleanup attempt for
three redundant failed-source copies was rejected by the host deletion policy;
no alternate deletion mechanism was used and no reports were removed.

## Fresh ports5 replay

On `openc-ports5.exe`, SHA-256
`755f88808c6652491d557813b652ed6ae4a4eb9fe1f6799c747a46273f003fc6`,
the frozen eight-unit private harness passes CHECK and native build. Fresh
complete results are array-initializers 15/15, indexed-bindings 13/13, and
argument-snapshot 13/13. Evidence is under `tests/sh39/core-gates/ports5-*`.
The image is 15,458,816 bytes, 2,875,904 bytes above the 12 MiB goal, below the
20 MiB warning threshold.

The remaining three snapshot-dependent gates have **not** been represented as
ports5 passes or failures by reusing ports4 reports. Their replay requires the
matching immutable producer project with six empty private providers. Worker
pool additionally requires its original exact map preconditions; live-function
elimination must be accounted for authoritatively rather than guessed. All eight
production files and existing interfaces remain frozen. No matrix availability
or completion claim is enabled by registration alone.
