# SH-39 native compiler/cache retained ports

## Scope and status

The first-party implementation is OpenC. Legacy Python files are retained as hash-bound assertion authorities, not executed or relabeled as independent oracles. The controller and worker implementations belong in the same compiler executable; generated applications, a SHA test DLL, and isolated fault-compiler generations are test artifacts, not extracted tool implementations.

The 16 existing `sh39_compiler_cache_gate*.p` units are supplemented by three source-ready units:

- `sh39_compiler_cache_gate_context.p`: `verify_sh27_hash_context` and the native SHA race worker.
- `sh39_compiler_cache_gate_edges.p`: `test_native_frontend_edges`, exact artifact/runtime observations and rejection comparison helpers.
- `sh39_compiler_cache_gate_publication.p`: `test_frontend_publication`, sharing the prepared selected-fixture validator.

All three have complete declarations and bodies. Registration, global gate availability and matrix routing remain parent-owned. The parent tool dispatcher needs `tool compiler-cache-context-worker DLL` to call `sh39_compiler_cache_context_worker(DLL)`. Existing writer and mapped-file-hash worker dispatches remain required. The maintained development driver is `tests/sh39/compiler-cache-main.p`; its no-argument mode runs the native parser/mutation tests, and its gate mode takes `GATE COMPILER ROOT FRESH-OUTPUT [EXACT-SOURCE-PROJECT]`. It prints a bounded summary; detailed observations go to the report file.

The final 19-unit source set passed native semantic CHECK in the 612-source development projection using ports4: exit 0, no diagnostics, 75,235 ms, private/job 162,811,904 bytes and working set 33,959,936 bytes under unchanged 256/64 MiB limits. Evidence: `%TEMP%/openc-sh39-cache-native/controller-final-check.measure.json`. No fourth new helper unit is required. This CHECK is not admission of a newly built controller or complete gate qualification.

No complete ten-gate/cohort result is claimed. Strict controller builds with pre-memory-fix producers failed at the original 256 MiB job boundary; the caps were not raised. An admitted native development controller subsequently passed its parser/mutation fixtures and four complete gates on the exact ports4 image. Historical failed controller builds and failed gate reports remain failures.

## Recorded execution checkpoint

The target image is `build-output/z28/sh39/initial/openc-ports4.exe`, SHA-256 `cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`, 15,371,776 bytes: 2,788,864 bytes above the 12 MiB goal, below the 20 MiB warning. Reports live under `%TEMP%/openc-sh39-cache-native/ports4-GATE/report.json`, with separate `GATE.supervision.json` files.

The frozen 19-source registration handoff, with every path, byte count and SHA-256 plus the successful guarded CHECK report binding, is `%TEMP%/openc-sh39-cache-native/registration-ready-19.json`. It is registration readiness data, not a qualification certificate. All 19 may be registered fail-closed; six complete gate entries still require successful runs.

| Complete gate | Assertions | Commands | Result |
| --- | ---: | ---: | --- |
| `test_module_coff_set` | 64 | 22 | PASS |
| `test_coff_relocation_targets` | 30 | 11 | PASS |
| `test_coff_bounded_reader` | 13 | 3 | PASS |
| `test_native_frontend_edges` | 65 | 26 | PASS |

Two subsequent isolated native plumbing checks also passed on ports4: the available-mapping file-hash worker completed all 269 success/failure/sentinel/Unicode/locked-writer queries with exact handle balance, and both actual concurrent shared-cache writer controllers were guarded before release and joined with zero exits. Their aggregate Job peak was 77,430,784 bytes under the existing 805,306,368-byte aggregate cap; each compiler retained its own 268,435,456-byte private/job and 67,108,864-byte working-set bounds. Evidence is under `ports4-hash-component` and `ports4-writers-component`. These small-fixture checks do not replace the complete file-hash fault-variant gate or full compiler-image native-cache/writer gate.

`test_coff_hash_fallback` remains FAIL: its first actual fault-compiler generation exceeded the unchanged 64 MiB sampled working-set bound (69,017,600 bytes); no rejected/unfinished compiler was executed. The remaining fault generations were not relabeled passing.

The first full `verify_sh27_hash_context` attempt remains FAIL because its combined fixture placed the private platform bridge outside `openc.selfhost.main`. The split fixture preserves the original `hash_context` module and uses the existing pointer-conversion intrinsic. The canonical split fixture subsequently produced admitted DLL SHA-256 `4f340b641a9affbe304275d49dadb642f65216ad4e2b8a599afd5f32267e836b`. All three fresh native worker processes completed 16 threads, 1,280 independently compared hashes and 33 successful owned-handle closes each (3,840 comparisons total), with zero exits, empty stderr and original guards. Their reports are `hash-context-canonical-race1.json` through `hash-context-canonical-race3.json`. These new observations are not substituted for a complete revised gate-entry run: its updated controller still needs an admitted build.

A controller build using ports5 (`755f88808c6652491d557813b652ed6ae4a4eb9fe1f6799c747a46273f003fc6`) failed with heap-corruption exit `0xC0000374` under the original limits. Root inspection found the new native merge destroys worker outputs and final state cleanup destroys them again: `d_buffer_destroy` resets length/capacity/ok but does not null `.data`. This parent-owned integration blocker was reported without editing those files. Its failure report is `ports5-controller.measure.json`; the failed controller is not admitted.

## Matched cohort13 gate attempts

Ports12 and ports13 reproduce the same immutable 646-source project. The cache run uses `openc-ports13.exe`, SHA-256 `32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2`, 17,288,704 bytes (4,705,792 above the 12 MiB goal, below the 20 MiB warning). Its project is `build-output/z28/sh39/initial/ports11-snapshot/openc.project.json`, SHA-256 `b662d515984aeae76713d78a7c187890cbf5733826a4dc86369e681ba438a99b`. This is not a claim of canonical-source equivalence or twenty-generation qualification.

All ten gates were freshly invoked through this image's embedded `tool qualify`. Five completed successfully; five failed closed before completing their retained obligations. No failed group is counted as a shorter passing subset. Native evidence and the non-certificate report index are under `%TEMP%/openc-sh39-cache13-e0dcdfc0` (`ten-gate-index.json`).

| Gate | Assertions | Commands | Result / blocker |
| --- | ---: | ---: | --- |
| `verify_sh27_hash_context` | 13 | 4 | PASS: all three native races, 3,840 comparisons. |
| `test_module_coff_set` | 64 | 22 | PASS in its supported source-independent mode. |
| `test_coff_relocation_targets` | 30 | 11 | PASS. |
| `test_coff_bounded_reader` | 13 | 3 | PASS. |
| `test_native_frontend_edges` | 65 | 26 | PASS, including all cached/fresh rejection pairs. |
| `test_frontend_publication` | 12 | 2 | FAIL: port invoked the accepted app in the wrong working directory; exit2 rather than original exit0. |
| `test_native_object_cache` | 13 | 3 | FAIL: warm build WS 70,041,600 exceeds the unchanged 67,108,864-byte cap. |
| `test_native_object_cache_retry` | 13 | 2 | FAIL: second fault generation WS 67,272,704. |
| `test_coff_hash_fallback` | 12 | 2 | FAIL: second fault generation WS 69,435,392. |
| `test_cache_file_hash` | 25 | 9 | FAIL: retained full frontend/object hit assertions are not met; no count weakened. |

The initial module-COFF attempt unnecessarily supplied an optional producer project. Its extra, pre-gate reproduction failed WS at 67,153,920 bytes; that original failure remains under `test_module_coff_set/producer-input-proof/report.json`. The subsequent source-independent invocation omits that optional argument, as permitted by `sh39_qualification_requires_project`; it changes no module-COFF fixture, assertion or guard. All five source-dependent cache gates retain the explicit immutable project and native producer proof.

The file-hash attempt actually completed its first three-generation missing-`CreateFileMappingW` compiler closure, unavailable-API probe and two same-hash builds. Its final timing has neither frontend nor object-cache hit fields. A definite parent-owned applicability blocker is `native_frontend_open` in `backend_native_frontend_cache.p`: it returns disabled for more than 512 sources, while the candidate has 646. The object-cache fallback also needs to be resolved; its cause is not inferred solely from that frontend guard. The original expectations of every frontend source hit and exactly 32 object hits remain unchanged. Other mapping variants remain incomplete, not passed.

### Publication working-directory correction

The legacy publication verifier runs the accepted app with `cwd=project.parent`; its relative `sample.log` is staged there. The native port instead inherited `gate.output`, explaining the observed exit2 without any compiler diagnostic. Canonical correction is restricted to `sh39_compiler_cache_gate_common.p`, `sh39_compiler_cache_gate_edges.p` and `sh39_compiler_cache_gate_publication.p`: explicit-working-directory helpers preserve the existing default wrappers, and all publication app invocations use `fixture.directory`. Reports now record the chosen directory. There is no new source unit, public API, raw external, changed golden or increased budget. Frozen cohort13 inputs and its failed publication report are untouched.

The maintained `--publication-cwd-component` regression in `tests/sh39/compiler-cache.p` uses the real staged OpenC app. The accepted executable must return2 with empty streams in the deliberately wrong directory, then return0 with its unchanged stdout golden in the correct directory. It passed all 8 assertions/3 commands under exact 128 MiB application private/job and 64 MiB WS limits; the compiler retains 256/64 MiB. The native development controller itself built under original guards, and its parser/mutation tests passed. Evidence is `publication-cwd-regression/report.json`, with controller build/supervision under `build-output/z28/sh39/initial/cache-cwd-dev13`. This development projection is not a replacement product image or qualification result.

A separate full development publication rerun with the correction passed the app, locked-publication, recovery and authenticated source-order phases, then failed the first owned fault-compiler generation at WS 69,595,136 (46 assertions, 15 commands, overall FAIL). This is preserved under `publication-fixed-development/report.json`, not substituted for the frozen image's result. The canonical correction and native regression are ready for a future cohort; `cwd-fix-ready.json` records its three source hashes and evidence. Complete publication qualification still requires every later fault/nonpublication/recovery assertion on the next matched image.

## Memory triage and cleanup review

The recorded failures are distinct:

| Attempt | Private peak | Job peak | WS peak | Observed result |
| --- | ---: | ---: | ---: | --- |
| ports4, coherent controller | 172,273,664 | 172,273,664 | 68,296,704 | WS guard failure; no diagnostics |
| ports4, first hash-fallback fault generation | 165,380,096 | 165,695,488 | 69,017,600 | WS guard failure; generation not executed |
| ports5, coherent controller | 171,954,176 | 175,013,888 | 59,650,048 | `0xC0000374`, no guard exceeded |
| ports4, final source-only CHECK | 162,811,904 | 162,811,904 | 33,959,936 | Exit 0, no diagnostics |

All limits remain 268,435,456 bytes private/job and 67,108,864 bytes sampled WS. The table does not infer a complete-build peak from the crashed ports5 attempt.

The native merge's old simultaneous ownership is avoidable: it retains all completed serialized chunk outputs while copying their full contents into the exact combined output, then destroys the originals only after the whole merge. The parent ports5 build timing records 17,069,535 serialized output bytes and two actual chunk workers. Reclaiming each original immediately after its copy bounds this overlap to the combined output plus the largest current chunk, rather than combined output plus all original chunks. This identifies a concrete memory-lifetime improvement consistent with the observed WS difference; phase-local peak attribution and complete-build success still require the corrected image. No cap increase, process trimming, allocator flag change or source-validation bypass is proposed.

`native_emission_capacity.constant_reserved_bytes` must not be interpreted as one live allocation: `backend_native_scalar_part3.p` adds each function's reservation to a cumulative total and destroys that function's constants at the end of emission. The observed 100,157,137-byte cumulative value alone is not evidence of a 100 MB simultaneously live constant arena.

The parent's subsequent central fix sets `buffer.data = null` immediately after freeing it. Static review confirms that `native_heap_free_r8` skips null before reading allocation headers, changing the live counter or calling `HeapFree`; the second cleanup of the same buffer owner is therefore a no-op. Merge copies complete before early destruction, and native workers/cold-cache preparation have joined before the merge. Metadata remains available until the existing final state cleanup. This does not make two independent shallow copies into separately safe owners.

The mandatory `sh39_memory_buffer_release_contract` regression checks cleared metadata and restored allocation count after retirement, allocates a replacement, actually destroys the retired owner again, verifies the replacement's exact contents and unchanged live-byte count, then restores baseline after destroying the replacement. `tool live-check` calls it through `sh39_memory_contract`; the full runtime gate requires exact `native-live-validation-12-memory-5-ok` output and reports five memory cases. Static review does not substitute for running this regression and the previously failing builds on a corrected image. No further long gate attempts run until that image is supplied; ports5 is not used as its bootstrap producer.

## Complete retained groups

| Gate | Native retained obligations |
| --- | --- |
| `test_module_coff_set` | Complete module-COFF generation/link inventory, original positive outputs, bounded defensive rejections and the independently named LLVM link comparison. |
| `test_coff_relocation_targets` | All original safe relocation-target validation assertions; rejected inputs do not produce or execute a binary. |
| `test_coff_bounded_reader` | Exact file-size/bounded-reader boundaries and safe reader rejection, with no malformed binary execution. |
| `test_native_object_cache_retry` | Owned late-read fault compiler, three generations with stage2/stage3 equality, one complete validating retry, unchanged cache and exact direct/cached images. |
| `test_coff_hash_fallback` | Owned missing-hash-API compiler variant and the original fallback/link assertions. |
| `test_cache_file_hash` | Full native file-hash success/failure/sentinel, Unicode, size, mapping-unavailable and handle-count observations. |
| `test_native_object_cache` | Actual exact compiler source snapshot; all cold/warm counts, original manifest/source/front-end changes and benign rejection diagnostics, both real concurrent writers and final all-32-hit reread. No reduced compiler fixture substitutes for this full gate. |
| `verify_sh27_hash_context` | One accepted native DLL, source-chunks=1; three fresh processes, each releasing sixteen threads at one ready barrier and checking all 1,280 hashes. Total 3,840 verified hashes, with no pre-barrier call into the DLL SHA resolver. |
| `test_native_frontend_edges` | Five accepted scenarios (cold, warm, body, shifted named span, field layout), exact cached/fresh image equality and both program exits; all three retained benign provider/type/import rejection pairs, identical normalized diagnostics/exit and unchanged entire cache inventory. |
| `test_frontend_publication` | The complete selected `medium_audit` suite/schema/input/edit/output/comparator/limit validation, exact outputs, locked frontend publication failure, recovery/warm counters, authenticated wrong-source-order rejection, three owned fault-compiler generations, failed-PE cleanup/nonpublication and final recovery. |

The three new functions are `sh39_cc_hash_context(gate)`, `sh39_cc_frontend_edges(gate)` and `sh39_cc_frontend_publication(gate, source_project)`. No individual-case selection or shorter successful subset exists. Any early failure remains failure rather than a partial PASS.

## SHA resolver concurrency

`tests/sh39/compiler-cache/hash-context.p` is byte-equal to the embedded native fixture producer and preserves the original `hash_context` module and `hash_bytes` probe. The separate byte-equal `hash-context-thread.p` fixture places only the native thread callback and compiler-private platform bridge in `openc.selfhost.main`, the bridge's required module. The callback receives only owned-test buffers and resolved event/wait addresses. Win32 entry points use the existing dynamic platform bridge; no new raw import catalog entry is needed. The earlier combined fixture's bridge stub was not an intrinsic outside that module and its readiness timeout remains a retained failed report, not a passing race.

For ordinal 0 through 15, bytes follow `(index * 29 + ordinal) & 255`. Each thread checks lengths 0, 1, 55, 56, 63, 64, 65, 4095, 4096 and 65536, repeated eight times. A separate existing OpenC SHA-256 compression implementation supplies all expected digest bytes; the DLL probes the native cached Windows SHA resolver. Readiness events and a manual-reset start event synchronize the real sixteen threads. Every thread must finish with zero exit and exactly eighty checked hashes. All sixteen thread handles, sixteen readiness-event handles and the start-event handle must close successfully. A fresh worker process repeats the whole first-use race three times.

## Rejection and transaction safety

Rejected sources are checked/build-observed but never executed. Their output executable must remain absent. Cached and fresh failures must have equal actual exit and equal normalized stdout/stderr; only the original artifact-header and line-ending normalization is applied. The complete cache filename/SHA mapping must remain unchanged after each rejected frontend change.

The publication test only changes a freshly copied, explicitly owned compiler source tree. Exact single-occurrence anchors force the PE publication result to fail and add the original frontend-prepared marker. The original source project remains unchanged. Three actual compiler generations must close stage2 and stage3 SHA-256 before the fault compiler is used. Its failed application link must return 1, show the prepared marker and original parallel-preparation counter, leave no executable, preserve the old frontend file and remove every owned transaction temporary. The unrelated `objects.frontend.tmp.foreign` file and its exact bytes must survive each phase.

The wrong-source-order cache check swaps two existing bounded records, authenticates the changed data as in the retained test, and asks the compiler to reject/rebuild it. Only a successfully emitted executable already proven byte-identical to the independently compiled reference is run. No malformed or rejected executable is run. Existing other defensive cache-input checks remain unchanged; this port does not add exploit payloads.

## Guards and dependencies

Compiler and SHA-worker children retain 256 MiB private/job and 64 MiB sampled working-set bounds. The two frontend ports' accepted application runs retain the original 128 MiB private/job and 64 MiB working-set bounds through `sh39_process_capture_budget`; requested and actual limits are recorded. Child capture remains 1 MiB combined. Original 60/120-second compiler deadlines and 10/30-second application deadlines are preserved.

Two simultaneous compiler writers retain 256 MiB per process, while their containing job is limited to 768 MiB before either controller resumes. Each compiler also has its own native capture/job and 64 MiB sampled working-set assertion. The report records real aggregate job peak, process count, elapsed time, guard-before-execution and observed zero exits. An enclosing CI orchestration job must accommodate that reviewed aggregate scope rather than incorrectly imposing a competing 256 MiB descendant-total cap. This does not raise an individual compiler budget.

Operating-system dependencies are the existing Windows file, process/job, DLL, event and thread APIs, plus the compiler's native SHA provider. The module-COFF comparison separately names `lld-link.exe` and a kernel32 import library as genuine independent comparison tools where required by the retained assertions. None of the three newly ported controllers invokes Python, PowerShell, batch, Git or a C/D toolchain.

## Remaining validation

1. Admit the updated controller under the original guards; rerun parser/mutation fixtures.
2. Complete `verify_sh27_hash_context` and `test_frontend_publication`, including all three races and fault generations.
3. Complete `test_coff_hash_fallback`, `test_cache_file_hash` and `test_native_object_cache_retry` after the parent-owned engine blocker is fixed.
4. Run `test_native_object_cache` against a source snapshot proven to reproduce its exact supplied image, including both guarded concurrent writers and final all-32-hit reread. Live canonical sources that changed after the target build cannot substitute for that snapshot.
5. Bind all ten complete results to one supplied exact image and source snapshot; rerun the four passed gates if the cohort changes, preserving historical failures and original certificate limits.

These are component gates. They do not establish full-matrix qualification, a twenty-generation bootstrap, or satisfaction of the 12 MiB executable goal. Actual cohort size and deviation must be reported separately; the 20 MiB architecture warning is not a replacement goal.

## Bounded frontend source admission

The old `source_count > 512` rejection in `backend_native_frontend_cache.p` was not a format or fixed-array requirement. Version 1 already uses dynamically allocated 232-byte contribution rows and an `usize` source-order index; its counts and section offsets are unsigned 32-bit fields. No version or record-layout change is needed.

Admission now derives from the existing 8,388,608-byte snapshot budget:

```
fixed = 112-byte header + 64-byte digest + 19 * 40-byte initial types
source limit = (8,388,608 - fixed) / (232 + sizeof(usize))
             = 34,948 on windows-x86_64
```

For 655 sources, rows occupy 151,960 bytes and the order index occupies 5,240 bytes. This is a byte-derived maximum, not a new preferred project size. Zero/one-source projects remain outside this cache path. Aggregate source input remains at most 8 MiB, individual contributions at most 131,072 bytes, semantic types at most 16,384, and symbols at most 65,536. Ordinary compiler guards remain 256 MiB private/job and 64 MiB sampled working set.

`native_frontend_encoded_size` separately checks the complete serialized header/rows/types/symbols/details/projections/digest against the same 8 MiB limit, using remaining-budget division before multiplication. Projection size remains bounded by source bytes plus its existing one-byte reserve. Offsets therefore fit the unchanged 32-bit format. Invalid sizes return `limit + 1`, not zero: the existing cold-worker early-publication test must not mistake rejection for a snapshot under its 1.5 MiB threshold. Publication rejects invalid metadata and table capacities before identity work, offset arithmetic, allocation or transaction claiming. Reader validation checks the same aggregate layout before checksum/table traversal. Unsupported inventories do not enable the frontend cache.

Only the existing frontend unit changes; no new compiler source registration, raw Win32 external, global cache, or `backend_emit.p` edit is required. The three reviewed publication-CWD controller units remain byte-identical to their prior handoff.

### Native component evidence

The development controller is `build-output/z28/sh39/initial/frontend-capacity-dev13/controller.exe`, SHA-256 `9d28645ae5ef99747fabd2029fd5668ac93b919d111cddfcfe92cddcee17ce39`, 7,048,704 bytes. This is a test/controller projection, not the complete OpenC product. Its producer is the previously admitted ports13 image, SHA-256 `32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2`. The projection references the frozen 646-source input, the unchanged three CWD units, the updated frontend unit, and the two maintained native test units; no frozen snapshot source was edited.

- Native CHECK passes without diagnostics. Guarded controller build passes in 25,656 ms, sampled private 187,719,680 bytes and peak WS 64,380,928 bytes.
- `capacity/report.json`: all 18 assertions pass, including the derived boundary/next-source rejection, machine/format overflow, exact 8 MiB serialization boundary, actual 655-row allocation/order, unchanged-file nonpublication, and authenticated source-654 contribution rejection/restoration. Cache data is validated, never executed.
- `cache655/report.json`: all 15 assertions and six commands pass. The native fixture generator authors 655 actual `.p` files, calls every provider, and uses a named type declared at source 654. Direct/cold/warm outputs have identical SHA-256 `d5ac40e91d6458c4e8e2a9a1f7cb111ce40921b538ba153eef9217b9ff0eff9a`; only those accepted outputs execute, with exact exit zero and empty streams. Cold has 32 misses, warm has all 32 hits, both frontend passes have 655 warm hits, and flow/acceptance each skip 655 proven contributions. All compiler/application commands retain their original 256/64 and 128/64 MiB guards respectively.
- `edges/report.json`: the complete retained frontend-edge group passes all 65 assertions and 26 commands, including cached-vs-fresh diagnostics and unchanged cache inventories for the three benign rejection pairs.
- `unit.measure.json`: maintained parser/mutation tests pass with their exact success output.

These reports and the exact source/controller hashes are indexed by `frontend-capacity-dev13/ready.json`. The native test entry supports `--frontend-capacity-component PRODUCER ROOT FRESH_OUTPUT` and `--frontend-cache-655-component PRODUCER ROOT FRESH_OUTPUT`. The maintained implementations are in `tests/sh39/compiler-cache.p`; no foreign verifier is invoked.

The real 655-source fixture pass is not the full first-party compiler self-cache gate. All ten retained cache groups must still be rerun against the next matched full-product image/source snapshot containing this frontend change. The historical five failed ports13 groups remain failed; these component results do not replace them.

The new development tree occupies about 9.4 MB. `cache13-evidence/payload-retirement.json` records paths, sizes and SHA-256 for 24 redundant large payloads (563,365,882 bytes) from completed old owned runs. The attempted removal was tool-blocked, so no retirement is claimed. Reports, authored fixtures, frozen inputs and pinned compiler images remain untouched.
