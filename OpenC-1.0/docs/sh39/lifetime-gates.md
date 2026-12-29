# Retained cleanup and resource gates

## Integration boundary

Entry: `unsafe bool sh39_lifetime_gate(text compiler, text root, text output, text gate_name, ref DBuffer report)`.
It appends one complete JSON object, writes a fresh `output/report.json`, and
returns true only for the complete admitted, executed, passing inventory.
Register these six sources in the existing compiler module:

- `source/sh39_lifetime_gates.p`
- `source/sh39_lifetime_gates_run.p`
- `source/sh39_lifetime_gates_inventory.p`
- `source/sh39_lifetime_gates_worker.p`
- `source/sh39_lifetime_gates_relay.p`
- `source/sh39_lifetime_gates_worker_run.p`

The two final units are additions to the previously handed-off four. Parent
tool routing must map `worker-resource-relay` to
`sh39_lifetime_worker_relay_command()`. Its five arguments are
`tool worker-resource-relay COMPILER REQUESTS.bin DIRECTORY`. This is a private
same-EXE transport entry, not a separately shipped/extracted helper executable.

This separate family reuses Hume's existing `sh39_library_*` helpers, the
parent's actual `sh39_process_capture`, and the existing four semantic sources'
hashing/rendering/assertion helpers. None of Hume's seven files, the semantic
family, global projects, matrix dispatch, compiler backend, or generated
outputs is edited. No new scalar OS import or foreign runtime is introduced.

All four retained runners are implemented. Exact candidate availability still
requires the two additional source registrations and tool route above; a
private native controller counter-run is not final same-binary qualification.

| Name | Logical cases | Required observations |
| --- | ---: | ---: |
| `native-cleanup` | 63 | 126 native/VM |
| `native-cleanup-coff` | 63 | 126 linked module-COFF/VM |
| `resource-fields` | 41 authored + actual memory module | 42 native checks |
| `worker-resources` | 9 sessions | 9 fully verified sessions, including 1,422 completed cells |

The three executable gates make 420 guarded child invocations, including all
126 required builds. They do not offer selection or reuse historical reports.
Goldens are under `tests/sh39/lifetime-gates/<name>/author.golden.json`.
The COFF golden explicitly reuses the same 63 canonical source pairs as direct
cleanup; no case is replaced by a single smoke fixture. Resource-field checks
have one canonical source each and do not invent VM coverage.

## Retained assertions

Cleanup retains all eight checked compound fixtures and their ordinary-form
controls, the 19 authored unwind/return cases, the 20 argument-capture cases,
two small borrowed-aggregate cases, and six borrowed-value snapshot cases.
Exact stdout is required in both native and VM execution. Faults require
native exit 70 and `OpenC checked failure`, VM exit 1 and `SH28-RUNTIME`.
Normal cases require both exits 0 and empty stderr. Build acceptance and the
real linked executable are required. Direct builds preserve `--no-cache`;
COFF uses actual `artifact --kind=module-coff-set --linked-exe=...` with the
retained project shape. The 30-second build and 10-second run/VM limits remain.

Resource fields retain all 15 positive and 26 negative authored bodies plus
the real disk `system.memory` check. Negative checks require nonzero status
and a genuine diagnostic from the original four-token inventory; unrelated
launch/timeout failures never pass. All checks retain their 20-second limit.
The actual memory source is included in before/after digest bindings.

Every child uses the existing pre-resume 256 MiB private/job and 64 MiB
working-set compiler guard, separate stdout/stderr, and bounded output capture.
Native/VM outputs, expected policies, command hashes, canonical/rendered-source
hashes, authority hashes, and compiler identity are reported. Checkpoints retain
all completed prefixes, and missing observations explicitly set `partial=true`.
The compiler input-read cap is 32 MiB, independent of the 12 MiB product goal
and 20 MiB redesign warning. `within_target`, `revision_required`, and
`overall_sh39_qualified=false` remain explicit.

The Python authorities were read as literal migration data, not executed.
All 168 canonical source files were byte-compared against their migration
inputs before hashing. The cleanup generator depends on the separately pinned
`test_sh28_eval.py`; its eight compound/ordinary transformations are preserved.

## Worker relay

The complete authored worker table contains nine scenarios, 1,425 request cells,
and 1,422 required completions: the 1,100-update long session, 128 failed-cell
rollbacks, eight 24 MiB allocation/reset pairs, exact 128 KiB retained-source
boundary/rollback and exports, stdout/stderr 1 MiB boundaries and overflows,
and runtime-fault termination. Expected output repeats are declarative bounded
byte/count pairs, not observed output used as an oracle.

The legacy guard covers the combined relay and inherited worker inside a
pre-resume 128 MiB Job. It permits at most 4 MiB combined raw transport output
per case and a 120-second deadline for the entire suite as well as each case.
It sends one request, parses frames through its completion, samples that live
worker's private/current/high-water memory, flushes a checkpoint, and only then
submits the next cell. Each reset must release at least 12 MiB of its preceding
24 MiB allocation. Both exported files must equal the exact retained source.

The implemented relay reuses the parent's `sh39_process_capture_budget` for
the outer pre-resume 128 MiB process/job, with the original 10 ms sampling
interval. It adds only the sequential inherited-job child/pipe protocol and
completion barrier, using the existing capture Win32, pipe, write and drain
helpers. It checks `IsProcessInJob` before launching the worker and again on
the child; no breakaway is requested. The worker inherits the already guarded
job, so relay overhead is included. Only `CREATE_NO_WINDOW` is added to the
legacy relay's ordinary child creation mode. Separate raw stdout/stderr are
streamed to files and mirrored to the outer bounded capture. Each completion
is sampled through `K32GetProcessMemoryInfo` and synchronously journaled before
the next request is written. Requests, responses, journal, final relay state,
memory samples, exit status, and exports are independently compared.

The shared capture API also enforces an explicitly reported additional
512 MiB relay working-set bound. This is not a replacement for, subtraction
from, or increase to the historical combined 128 MiB private/job limit.
No compiler limit is changed. No new scalar external/catalog entry is needed;
`IsProcessInJob` is dynamically resolved through the existing platform bridge.
No production Python relay, shell, companion executable, or flat-input
substitution is invoked.

Partial failures retain the complete nine-scenario inventory, raw files and
the last complete JSONL checkpoint prefix; unavailable observations never
pass. The old deliberately blocked worker probe remains historical negative
evidence, not current port availability.

The pure binary-frame verifier is implemented separately from that unavailable
transport. It checks header magic/version/kinds, bounded lengths and truncation,
completion status, exact split-frame stdout/stderr, result-frame cardinality,
required/absent diagnostics, bounded byte-repeat expectations, request framing,
and checkpoint/reset-release invariants. Twenty-three positive/adversarial
native contracts and all nine authored request-vector serializations pass.
Those parser contracts are not
worker execution or reset-memory evidence.

## Private proof artifacts

Artifacts: `%TEMP%/openc-sh39-lifetime-gates-80c4fdf6ec044e88a2c2efa3c625be03/`.
`driver.json` compiles the actual production family and capture implementation
with the existing test-only compiler provider adapters. Native controller build,
inventory, and all four golden/authority/source binding checks pass. The native
resource-field counter-run passes all 42 checks on the originally verified
SH-38 stage-20 compiler, SHA-256
`96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7`.
All three complete counter-runs pass:

| Fresh report directory | Cases passed | Observations complete | Status/partial |
| --- | ---: | ---: | --- |
| `baseline-native-cleanup` | 63/63 | 126/126 | PASS / false |
| `baseline-native-cleanup-coff` | 63/63 | 126/126 | PASS / false |
| `baseline-resource-fields` | 42/42 | 42/42 | PASS / false |

Compiler/source bindings remain unchanged, and there are no timeouts. These
are current executions of the new OpenC ports, not reused historical reports.
No compact3/current-candidate or full-matrix qualification is inferred from
these baseline passes. `evidence.json` binds all three reports by SHA-256.

A separate immutable copy of `build-output/z28/sh39/initial/openc-ports2.exe`
was exercised without changing the original image. Its SHA-256 is
`0d88403e05c5a81dd7ceb8d8be3d2f0e5d7b1d4de7ac9ecacfb5326e7eff2cfb`,
14,055,936 bytes: above the 12 MiB goal, below the 20 MiB warning, and admitted
under the separate 32 MiB read cap. This image is identified by its digest,
not assumed to be the parent's final compact3/resource-closure image.

| Fresh report directory | Cases passed | Observations complete | Status/partial |
| --- | ---: | ---: | --- |
| `ports2-native-cleanup` | 49/63 | 126/126 | FAIL / false |
| `ports2-native-cleanup-coff` | 49/63 | 126/126 | FAIL / false |
| `ports2-resource-fields` | 41/42 | 42/42 | FAIL / false |

All 126 native cleanup observations pass, including the actual COFF-linked
executables. Fourteen VM rows in each cleanup gate stop in embedded
`system.http/source/server.p:114` with `OPENC-OWN-EXIT-001`, before fixture
execution. These are completed failures, not timeouts or skipped rows.
`ordinary-struct-field-stays-checked` is the resource-field failure: the image
incorrectly accepts `release(v.data)` from a borrowed ordinary `struct View`
whose `data` is a plain pointer, returning exit 0 with empty diagnostics.
The verified SH-38 counter-run rejects the same unchanged source as required.
All compiler/source bindings remain unchanged; there are no timeouts.
The six fresh reports are separately digest-bound in `evidence.json`.

Later root-cause coordination with Singer identifies those HTTP blocks as an
SDK owner-transfer bug: the event copied `bytes.data` without consuming the
local `Bytes`. The focused private consuming-helper fix is integrated into
canonical HTTP source, SHA-256
`5352cf0cd74d389af38941f46be140990a95842e2d8d139ec00d31e32c369367`.
The plain-pointer false acceptance has a separate canonical root-flow fix in
`flow_ownership_status.p`: field-transfer authority must be checked before the
plain-struct-root early return, and only for actual member-path AST nodes.
No authored source or expected result changes. The failing ports2 reports
remain valid observations of that exact older image; neither issue is hidden
by relabeling it an out-parameter bug or waiving source freshness.

The first full native worker counter-run against verified SH-38 passes all
nine scenarios and 1,422 required completions, from 1,425 serialized requests.
Every frame/output/result/diagnostic/exit assertion passes, all eight reset
pairs release at least 12 MiB, and both exports match the exact 131,072 bytes.
`relay-baseline-worker-resources/report.json` retains the raw-file hashes,
per-completion journals, combined-job peaks, and unchanged compiler/relay/source
bindings, with `partial=false`. The long session takes 64,078 ms and the entire
suite stays within its unchanged 120-second deadline. This is an actual OpenC
relay/worker run, not the synthetic parser contracts or a foreign relay.

The final six-unit source rerun also passes all nine scenarios and 1,422
completions in 87,047 ms, with `partial=false` and unchanged bindings.
Report: `relay-final-baseline-worker-resources/report.json`, SHA-256
`dae375ab2f831d54fa26da800db2cca05fd1b63f19ed50908473f381044f53b4`.
The tested compiler remains verified SH-38 `96f9983e...`; the actual native
relay controller SHA-256 is
`4e39f663b278c9229a2f7b4f57a148f1bd35bd8c508d201ec187d4be939f49dc`.
The maximum combined job peak is 74,428,416 bytes and the smallest of the eight
observed reset releases is 25,624,576 bytes. Every outer measurement records
the 128 MiB process/job, 512 MiB additional relay WS bound, and 10 ms sample
interval. `worker-native-evidence.json` binds all six production source units,
the final report, and the per-scenario measurements/raw-stream digests.

This private controller/SH-38 counter-run deliberately has different relay and
compiler image hashes. Final same-binary qualification must use the newly
registered cohort with its private tool route and require
`relay_image_sha256 == compiler_sha256`; no such equality is claimed here.
The invalid-native-image negative invokes the real relay for all nine
scenarios and retains nine valid failure-state objects, zero completions,
`status=FAIL`, and `partial=true`; the gate exits 1. Startup failure is not
filled with a pass or malformed checkpoint JSON.

The missing-compiler negative retains all 42 resource-field rows, executes
none, passes none, and returns failure. The worker blocker probe retains all
nine scenarios and returns failure. Reproduce all implemented gates with:

`lifetime-driver.exe COMPILER ROOT FRESH-OUTPUT GATE-NAME`

No arguments checks inventory totals; `--goldens ROOT` validates authored data
and all source/authority bindings. These component results are not completion
of the 87-group matrix or overall SH-39 qualification.

## Fresh ports4 cohort and strict timing

Fresh embedded component runs use the same immutable copied image, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes. Native-cleanup passes 63/63 cases and 126/126 native/VM
observations; native-cleanup-coff passes 63/63 and 126/126; resource-fields
passes all 42/42, including the formerly accepted plain-pointer field-transfer
case. Every complete report has `partial=false` and unchanged bindings.

The integrated worker run completes all 1,422 cells across nine scenarios with
matching relay/compiler image hashes and unchanged inputs. Its report records
121,313 ms including final audits. Although its old producer writes PASS for
functional assertions, that is not a strict 120-second pass and must not qualify.
Artifacts for these complete fresh runs are under
`%TEMP%/openc-sh39-owned-ports4-0e682ac4ce8b44689420e6f2a7594e0e/`;
`owned-evidence.json` explicitly retains the timing blocker. The 557 frozen
fixture files have unchanged aggregate SHA-256
`215123feeea9d6510a5f2e91b94017096111afbbf5f121d3d43d330e4dd9cab8`.

The two existing producer units now refresh each remaining budget immediately
before capture, record suite launch/capture-completion offsets, and separately
report `execution_elapsed_ms`, `final_audit_elapsed_ms`, and `suite_elapsed_ms`.
Success additionally requires total time, including audits, at most 120,000 ms
and `suite_deadline_met=true`. No fixture, frame, assertion, or resource/time
limit changes. All seven boundary contracts in
`tests/sh39/migration/worker_timing_contracts.p` pass.

The strengthened producer's actual full private-relay rerun against ports4
correctly fails: all nine rows are retained, zero case passes, 955 completions
before exhaustion, `partial=true`, execution 120,500 ms, final audit 6,515 ms,
total 127,015 ms, deadline false, unchanged bindings. The report is
`ports4-worker-timing-1/report.json` in the lifetime artifact root above.
This separate private relay is not the ports4 same-image relay, and neither
report is substituted for a required fresh strict same-image cohort pass.
