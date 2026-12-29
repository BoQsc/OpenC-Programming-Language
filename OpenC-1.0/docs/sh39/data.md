# SH-39 collections and streaming data

## Scope and integration

Implemented in OpenC, with no Core generics prerequisite:

- `system.data`: bounded growable `I64List`, `I64Map`, `I64Set`, in-place sorting, incremental JSON events and bounded JSON output.
- `system.utility`: public incremental `Sha256`, sharing the existing SHA-256 compression algorithm with the existing one-shot function.

The data module needs all three source files in its disk/embedded source list:

1. `standard_library/system.data/source/data.p` (unchanged legacy APIs).
2. `standard_library/system.data/source/collections.p`.
3. `standard_library/system.data/source/stream_json.p`.

Utility remains in `standard_library/system.utility/source/utility.p`. Parent owns the SDK project, embedded source generation, external catalog and global contracts; this track changes none of them. No new Win32 externals are required. Collections use existing `oc_memory_allocate`, `oc_memory_release`, `oc_memory_copy`, and `oc_memory_clear` runtime operations. JSON and SHA-256 add no host dependencies.

No exported function returns a raw allocation pointer, reference, or slice into a collection. List and map reads return copied integers; JSON events and drained text are independent immutable text snapshots; byte drains and digests return owned `memory.Bytes`. Allocation pointer access is private to the collection module. Resource representations and their fields are implementation details, not caller mutation APIs. Every successful resource constructor requires its matching consuming destroy operation, normally registered with `scope` immediately after checking `.ok`.

New resource construction uses explicit `own` clauses for ownership-bearing fields. Grow operations replace a private allocation record inside a fixed owned handle, not an ownership-bearing resource field through a `ref` parameter. Thus growth does not require illegal resource field reassignment. Capacities and runtime memory caps are not increased.

## Concrete collections

All three collections have a caller-selected immutable maximum item count. Empty construction allocates only an eight-byte private handle. `I64Set` wraps `I64Map`. There is no implicit text/numeric conversion and no generic type machinery.

### I64List

| API | Contract |
| --- | --- |
| `i64_list(limit, out I64List)` | Limit from zero through 1,048,576 items; initially zero element capacity. |
| `i64_list_destroy(own I64List)` | Releases the backing allocation and private handle. |
| `i64_list_count(ref const I64List)` | Current item count. |
| `i64_list_capacity(ref const I64List)` | Allocated element capacity. |
| `i64_list_reserve(ref I64List, capacity)` | Grows exactly to the requested capacity, never above the item limit; does not shrink. |
| `i64_list_append(ref I64List, i64)` | Amortized O(1), geometrically growing capacity, capped at the selected limit. |
| `i64_list_at(ref const I64List, index, out i64)` | O(1) checked copied read. |
| `i64_list_set(ref I64List, index, i64)` | O(1) checked replacement. |
| `i64_list_pop(ref I64List, out i64)` | O(1), removes the last item. |
| `i64_list_clear(ref I64List)` | Resets count and retains capacity. |
| `i64_list_sort(ref I64List)` | Ascending signed i64 heapsort; O(n log n) worst-case time, O(1) extra space, not stable. |

Both signed extrema are valid values. Failed bounds/limit operations leave the list unchanged. At maximum capacity, backing storage is 8 MiB; geometric growth can temporarily retain the previous allocation as well (up to 12 MiB combined).

### I64Map and I64Set

| API | Contract |
| --- | --- |
| `i64_map(limit, out I64Map)` | Limit from zero through 131,072 distinct keys. |
| `i64_map_destroy(own I64Map)` | Releases table and private handle. |
| `i64_map_count(ref const I64Map)` | Distinct key count. |
| `i64_map_put(ref I64Map, i64 key, i64 value)` | Insert or replace; replacement remains permitted at the item limit. |
| `i64_map_get(ref const I64Map, i64 key, out i64)` | Copied value or missing status. |
| `i64_map_remove(ref I64Map, i64 key)` | Checked removal with backward-shift cluster repair. |
| `i64_map_clear(ref I64Map)` | Clears occupancy and retains capacity. |
| `i64_set(limit, out I64Set)` / `i64_set_destroy(own I64Set)` | Same distinct-item bound and lifetime. |
| `i64_set_add(ref I64Set, i64)` | Idempotent insertion, including duplicates at the limit. |
| `i64_set_contains(ref const I64Set, i64)` | Boolean membership. |
| `i64_set_remove(ref I64Set, i64)` | Checked removal. |
| `i64_set_count(ref const I64Set)` / `i64_set_clear(ref I64Set)` | Count/reset. |

Open addressing uses a power-of-two table with at most 50% occupancy, expected O(1) lookups/updates and bounded probing. Adversarial collisions can still cause linear work. Deletion leaves no accumulating tombstones. Zero, negative values, and both signed extrema are ordinary keys; no key value is reserved as a sentinel. Iteration order is not exposed or promised. The largest table is 262,144 slots of 24 bytes (6 MiB); the largest growth transition temporarily uses 9 MiB for old and new tables.

Collection statuses: `0` success, `1` absent key/empty pop, `2` item/capacity/allocation limit, `6` invalid list index. Constructors publish their output only on success. Underlying fatal allocation behavior remains the runtime's existing contract.

## Streaming JSON

The transport-neutral APIs operate on caller-provided chunks. They neither read a whole file into memory nor build a whole-input DOM. Use existing file/IO chunk transports to deliver/drain bytes. The entire report may exceed the legacy 1 MiB JSON/TextBuilder limit; each stream is bounded at construction by at most 1 GiB of total input/output.

`JsonEvent` has `usize kind`, `text value`, and `bool boolean`:

| kind | Event | Payload |
| --- | --- | --- |
| 0 | Need another input chunk | Reader only; not a JSON event. |
| 1 | Null | Empty text, false boolean. |
| 2 | Boolean | `boolean`; empty text. |
| 3 | Number | Original strict JSON number lexeme, without numeric conversion. |
| 4 | String | Decoded UTF-8 text. |
| 5 / 6 | Begin array / object | Empty text, false boolean. |
| 7 / 8 | End array / object | Empty text, false boolean. |
| 9 | Object key | Decoded UTF-8 text. |
| 10 | Validated end of input | Reader only; not a JSON event. |

### Reader

`json_stream_reader(byte_limit, token_limit, depth_limit, out JsonStreamReader)` accepts `byte_limit <= 1,073,741,824`, decoded token limit `<= 1,048,576`, and depth from 1 through 128. Token limit zero supports empty strings/containers but no nonempty scalar token. Storage is `token_limit + 8 * depth_limit`, plus each returned independent token snapshot. No input pointer is retained after a call.

`json_stream_next(ref reader, ref const memory.Bytes chunk, start, final, out consumed, out JsonEvent event)` consumes from `start` and returns one event. Both outputs are used only when status is successful. Add `consumed` to your chunk cursor. Continue calling with the same chunk until kind 0, or kind 10 for the final chunk. A call may consume zero bytes while completing a number/literal pending from the preceding chunk; this is not EOF. Empty non-final chunks are permitted. Passing `final = true` means there will be no subsequent input, not that only one event remains.

Input can split anywhere: inside raw multi-byte UTF-8, escapes, Unicode hex units, surrogate pairs, keywords, or number exponents. The reader validates strict UTF-8, escaped Unicode scalar values, JSON number syntax, container matching, separators, object key/colon placement and a single root. It rejects trailing commas, trailing data and truncated final input. Depth counts open containers; scalar roots consume no container depth.

Byte-limit preflight checks the entire remaining chunk against the remaining stream budget before consuming from it. Lexical/grammar/limit errors poison the reader; later calls return status 5. Invalid `start` returns 6 without poisoning. A completed reader permits repeated empty end reads (kind 10); additional nonempty input returns 5.

`json_stream_consumed(ref const reader)` reports total consumed bytes; `json_stream_ended(ref const reader)` reports validated end. `json_stream_reader_destroy(own reader)` releases scratch storage. **Events are provisional until kind 10**: do not publish application results from a subsequently rejected report without your own transaction boundary.

Duplicate object keys are intentionally delivered in source order without a document-wide key index. This is a separate streaming contract; existing `JsonDocument` duplicate-key rejection remains unchanged.

### Writer

`json_stream_writer(byte_limit, buffer_bytes, depth_limit, out JsonStreamWriter)` accepts the same stream/depth maximums and an output buffer from 2 through 1,048,576 bytes. Storage is `buffer_bytes + 8 * depth_limit`. `json_stream_write(ref writer, JsonEvent)` accepts kinds 1 through 9 and enforces a single well-formed JSON root. Object keys must precede values. The writer emits separators, quotes and colons automatically, preserves number lexemes and encodes control characters as lowercase `\u00xx` escapes. Quote and backslash are escaped; other UTF-8 is preserved.

Each event is atomic. If it fits the configured buffer but not its current free space, status 4 means drain and retry the **same event**. Syntax, depth, event size and total-output-limit failures do not mutate buffered output or grammar state. An event larger than the entire buffer, or exceeding the remaining total budget, returns 2 rather than an unproductive drain request. A single escaped string/key must fit one buffer; the API does not claim unbounded individual strings.

- `json_stream_drain(ref writer, out text)` returns an independent snapshot and clears only buffered bytes.
- `json_stream_drain_bytes(ref writer, out memory.Bytes)` returns an owned byte chunk, avoiding a text decode/re-encode in a transport/hash pipeline.
- `json_stream_buffered(ref const writer)` reports current buffered bytes.
- `json_stream_written(ref const writer)` reports total emitted bytes, including already drained bytes.
- `json_stream_finish(ref writer)` validates a completed root and seals the writer. It does not drain. Incomplete output returns 3 without sealing, so writing may continue.
- `json_stream_writer_destroy(own writer)` releases storage; it does not finish or flush.

Both drains work before/after finish and may return an empty chunk. Writes or a second finish after sealing return 5. Draining an open document does not promise that later operations will successfully finish it; use a temporary destination or other application commit policy where atomic publication matters.

Stream statuses: `0` success (including event 0/10), `2` configured bound, `3` malformed JSON/event sequence, `4` writer needs drain, `5` poisoned/sealed state, `6` invalid chunk start. Existing allocation/encoding failures propagate where applicable. These are new functions; legacy `TextList`, `JsonDocument`, limits, snapshots, duplicate keys and stale-node behavior are not changed.

## Incremental SHA-256

| API | Contract |
| --- | --- |
| `sha256_begin(u64 byte_limit, out Sha256)` | Initializes a bounded stream; limit at most 2^61 - 1 bytes, so the bit-length trailer cannot overflow. |
| `sha256_update(ref Sha256, ref const memory.Bytes chunk, usize start, usize count)` | Accepts a checked byte range, including empty ranges; no chunk ownership is retained. |
| `sha256_finish(ref Sha256, out memory.Bytes)` | Pads once and returns the owned 32-byte digest. |
| `sha256_destroy(own Sha256)` | Releases state without producing a digest. |

The state uses 96 heap bytes and a fixed 64-word stack schedule, independent of total input size. Update validates range and remaining budget before mutation: status 6 for a bad range, 2 for budget/length overflow. Update or finish after successful finish returns 5. A rejected update can be retried correctly. Both SHA-256 block padding paths and arbitrary chunk boundaries are supported. Existing `sha256(ref const memory.Bytes, out memory.Bytes)` still rejects inputs above 1 MiB and now invokes this same incremental implementation; `byte_limit()` remains unchanged. This is a digest API, not an authentication/HMAC API.

## Native fixtures and results

The maintained verifier is `tests/sh39/data/native_verifier/main.p`, implemented in OpenC. Its application manifest needs that file and the disk modules `system.data` (all three sources), `system.utility`, `system.memory`, `system.text`, `system.io`, `system.file`, `system.process`, and `system.path`. Run its compiled executable with `ROOT COMPILER FRESH-OUTPUT-DIRECTORY` for all 55 cases, or append exactly `ownership` (45 cases) or `sdk` (10 cases). Unknown groups, extra arguments and existing output directories fail closed. There is no individual-case selection. Both development `verify.ps1` files have been removed.

The verifier writes fresh disk-module manifests, check/build/run logs, native executables and `observations.json`. It compiles actual `.p` programs, compares UTF-8 stdout with checked-in `.golden` files (only CRLF normalization), and requires native check and validating build to reject negative programs with their unchanged diagnostics. Rejected programs must not publish an executable and are never run. Accepted ownership programs also execute. It does not use embedded older SDK sources or invoke a foreign runtime. The two large SHA-256 goldens were independently cross-checked with .NET during development; the maintained verifier compares the frozen goldens without invoking .NET.

After token-buffer reuse, `build-output/z28/sh39/initial/openc-ports.exe` and `openc-ports2.exe` each compile the maintained verifier and pass **55/55**: all 45 ownership layouts and all 10 SDK fixtures. The latter run's evidence is `%TEMP%/openc-sh39-data-ports2/all/observations.json`. This is a development component observation, not source-frozen qualification, a 20-generation bootstrap claim, or evidence that the final embedded executable meets the 12 MiB size goal.

### Qualification groups 76 and 77

`compiler/selfhost/source/sh39_data_gate.p` exposes:

```openc
unsafe bool sh39_data_gate(text compiler, text root, text output, text gate, ref DBuffer report);
```

The only gate names are `sh39-ownership-regressions` (45 cases) and `sh39-sdk-collections-json-hash` (10 cases). The parent owns registration and qualification-controller routing; this unit does not alter qualification core or shared flow rules.

The wrapper requires a fresh directory, validates the selected compiler's PE x64 identity, hashes the executable, checks its guarded native `version` identity against that hash, and builds the maintained verifier with that exact compiler. It runs the complete selected group under `sh39_process_capture`, requires the exact ordered case inventory and count, embeds the fresh observations in `report.json`, and binds compiler, verifier executable, source and report hashes. Fixture sources, negative goldens and verifier implementation are pinned by an aggregate inventory digest; SDK/provider inputs are recorded and rehashed after execution. No historical report substitution is accepted.

Reports use `openc.sh39.data_gate.v1` and include actual identity/build/run measurements. Existing caps remain 256 MiB private/job and 64 MiB sampled working set for the supervised process, with a 300,000 ms group timeout and 262,144-byte capture. The verifier's nested compiler/program launches use `system.process.execute` suspended assignment and 256 MiB jobs with bounded time/capture; the outer job also contains those descendants. Reports distinguish the sampled verifier working set from nested-child measurements rather than claiming per-child working-set telemetry that this API does not expose. No new Win32 externals or foreign-runtime dependency is introduced.

Both wrapper groups passed on `openc-ports2.exe`, SHA-256 `0d88403e05c5a81dd7ceb8d8be3d2f0e5d7b1d4de7ac9ecacfb5326e7eff2cfb`, using a development controller projection with only a temporary command-dispatch hook. Reports are `%TEMP%/openc-sh39-data-gate-build/ownership-gate/report.json` (45/45) and `sdk-gate/report.json` (10/10). Identity, verifier build and selected-group execution all report guarded-before-execution; all source/compiler/verifier hashes remain unchanged. Selected-group peak job private bytes were 27,279,360 and 42,229,760 respectively, with sampled verifier working sets 6,848,512 and 6,688,768. Unknown group and reused-output wrapper probes return 1 without overwriting the existing report; unknown/partial-case verifier selections return 64 without creating an output directory. Canonical qualification routing remains a parent integration step, not an outcome claimed by these component reports.

Passing execution fixtures:

- `collections.p`: 10,000 sorted integers, signed extrema, 8,192 distinct map entries, replacement at full capacity, deletion/cluster integrity, 20,000 insert/delete churn operations, set idempotence and bounds.
- `sha256.p`: empty/abc/56-byte standard vectors, 55/63/64/65-byte padding boundaries with one-byte updates, one-shot compatibility, rejected updates and post-finish calls, plus a 2,000,000-byte stream fed in 1,000-byte chunks.
- `streaming.p`: every two-chunk split and byte-at-a-time parsing of escaped/raw Unicode, nested containers, booleans/null and an exact exponent lexeme; reader-to-writer golden replay; a 1,340,001-byte report with 20,002 events using a 257-byte output buffer and 64-byte reader token limit.
- `stream_limits.p`: 26 malformed reports at every two-chunk boundary, invalid raw UTF-8, invalid surrogates, byte/token/depth caps, sticky reader rejection, invalid writer sequences, atomic drain/retry, snapshots and total-output caps.
- `stream_scalars.p`: scalar roots, escape forms, Unicode scalar encoding boundaries through U+10FFFF, exact output budgets, constructor bounds and terminal states.
- `legacy.p`: unchanged TextList snapshots/item limits, strict DOM duplicate-key rejection, stale-node rejection and exact number serialization.
- `negative_private_buffer.p`: private allocation-pointer helper cannot be called from a consumer module.

Independent large-stream goldens:

| Input | SHA-256 |
| --- | --- |
| 2,000,000 ASCII `a` bytes | `bcf7f9d1b4311c3352e60502255ce09a6744df84e8f2c89f79c4b5d74933a95a` |
| Array of 20,000 64-character ASCII `a` strings, compact JSON | `0b87003f1f16a6e159950ebb4f1e674882fd9779ff31a1c0c05dc1fbae67e0cf` |

### Original ownership blocker (fixed; regressions retained)

Three original failing negative fixtures remain mandatory regressions, with their expected diagnostics unchanged:

- `negative_after_destroy.p`: use a status/out-created list after its consuming destroy.
- `negative_double_destroy.p`: consume a status/out-created map twice.
- `negative_reserved_destroy.p`: explicitly consume a set already reserved by `scope` cleanup.

Both stage20 and `build-output/z28/sh39/initial/openc-admission.exe` incorrectly reported `OpenC check: PASS` for these callers. Stage20 also built the first misuse in a scratch experiment. The reassigned native Core ownership/status-output flow fix now rejects them in both check and validating build. No resource was changed into a struct, diagnostic expectation weakened, memory cap increased, or unsafe pointer escape exported to work around the defect.

Current SDK result: **10/10 passing fixtures**, including all three original ownership negatives. The two independent large SHA-256 goldens agree. Native retained SH-38 data/utility ports are separate from these new groups; these 55 observations do not substitute for their full retained inventories.

### Ownership root-cause isolation

`tests/sh39/data/ownership/` contains actual `.p` definitions and good/bad callers. Select `ownership` in the maintained native verifier. It constructs standalone, same-module/two-source, and imported-module disk projects, preserving resource types and explicit `own` parameters. It requires `--native-check` and validating `build --no-cache` to agree with the unchanged diagnostic expectations, and runs accepted binaries. The removed development probe additionally captured semantic-flow/declaration observations during root-cause isolation. Bad binaries, if incorrectly emitted, are never executed.

The initial 30-case matrix gives identical results in all three source layouts:

| Lifetime source / operation | Expected | Observed in all layouts |
| --- | --- | --- |
| Direct initializer, one scope cleanup | Accept | Accept |
| Resource-returning call, one scope cleanup | Accept | Accept |
| Proven status/out, one scope cleanup | Accept | Accept |
| Direct initializer, double consume | Reject | Reject with use-after-move diagnostic |
| Resource-returning call, double consume | Reject | Reject with use-after-move diagnostic |
| Direct initializer, consume cleanup-reserved owner | Reject | Reject with cleanup-reserved diagnostic |
| Direct initializer, borrow after consume | Reject | Incorrectly accepts |
| Proven status/out, double consume | Reject | Incorrectly accepts |
| Proven status/out, consume cleanup-reserved owner | Reject | Incorrectly accepts |
| Proven status/out, borrow after consume | Reject | Incorrectly accepts |

This is 18/30 expectation matches, with 12 incorrectly accepted bad programs. The resource has a plain identifier field, but still carries Core's exactly-once outer resource obligation; it is not a struct workaround. The SDK additionally retains its real nested `memory.Bytes` ownership slot.

Declaration identity was checked using `openc-admission.exe --semantic-decl` against the generated SDK disk manifest, which contains `data.p`, `collections.p`, and `stream_json.p`. Native frontend records mark `I64List`, `I64Map`, and `I64Set` as exported **resource**, and all three destructor parameters as **own**, with fully qualified types `system.data.I64List`, `system.data.I64Map`, and `system.data.I64Set`. In that observation their declaration/parameter owner IDs are 14, 30 and 39; all resolve to module 1/source 0 (`collections.p`). The list destructor call observation resolves specifically to `system.data.i64_list_destroy`, at the matching declaration span. The source mismatch/missing-own hypotheses do not explain the failures.

Original compiler root findings (line numbers refer to the pre-fix implementation):

1. `compiler/selfhost/source/flow_ownership_analyze.p:648` initializes every local owner state to 0. Line 751 makes an ordinary resource declaration live only when its declaration contains `=`. The proven status/out path has no corresponding transition to live ownership. Initialization/status-output analysis runs separately, but its success proof is not imported into this ownership state table.
2. `flow_field_call_selection` at line 141 treats an unqualified stable argument as relevant only when its existing owner state is nonzero. The consuming-call path at line 723 also ignores state 0, and scope registration at line 799 only reserves state 1. Thus the missing output-commit transition bypasses both consuming calls and cleanup reservation. Removing only the relevance prefilter is insufficient; the state-0 guard still suppresses the move.
3. There is a second, independent use-after-move gap: even a directly initialized owner is accepted when borrowed after a recognized consuming call. The event loop handles consuming calls and ownership-producing assignments, but does not validate ordinary/ref argument uses against moved owner state. The same direct owner does reject a second consuming call, proving its move was recognized.

The implemented fix propagates successful output ownership on the proven success edge (not unconditionally at the call), preserves failure/merge states, and validates subsequent reads/borrows as well as consuming calls. The three registered `flow_ownership_status*.p` helpers carry exact declaration/output/status lineage. Copied status values retain lineage; copied booleans are not proofs. Scope cleanup, aliases, branch joins and loop fixed points retain moved/unpublished states. The original 45-case matrix and three SDK negatives now pass without changed expectations.

Further success-edge controls expand the matrix to **45 cases: 30 expectation matches and 15 incorrectly accepted bad programs**, again identical across all three layouts and consistent between native check and validating build. These use `acquire_if(bool, out Token)`, which really can fail without publishing a resource:

- `out_unproven_bad.p` correctly rejects consumption without testing the returned status (`OPENC-SAFE-INIT-001`).
- `out_failure_edge_bad.p` correctly rejects consumption inside the actual failure branch (`OPENC-SAFE-INIT-001`).
- `out_failure_good.p` correctly accepts returning on failure without cleanup of an unpublished output.
- `out_branch_good.p` correctly accepts scope cleanup restricted to the actual success branch.
- `out_wrong_guard_bad.p` incorrectly accepts consuming the unpublished resource after checking an unrelated status variable. This is three additional failing regressions, not changed expectations.

The pre-fix wrong-carrier defect was in `flow_precheck_part2.p`: `flow_out_proof_initializes` accepted any prior out argument and a condition containing `.ok`, without binding the status carrier, selected output parameter and resource owner. That spelling-based helper is removed. Initialization lazily obtains the same exact lineage proof used by ownership analysis. All original three SDK negative files and diagnostic goldens remain unchanged. The external-span compiler fix remains parent-owned and was not duplicated here.

The first structured pass scanned whole-source state for every function and caused a 102,313 ms profile regression. State is now compact to actual current-function locals/parameters, with per-function syntax adjacency and lazy initialization proof. Parent measured the restored `profile-eval 1+2` compile at 2,172 ms. `FlowFieldContext` still retains full source/callee resolution ranges. Initialization proof now reuses the already validated token buffer supplied by `flow_validation.p`/`flow_observation.p`, removing duplicate full-source token and diagnostic arenas rather than weakening capacity limits or adding a global cache.

The selfhost SAFE-INIT triage separately fixed intrinsic output binding for virtual builtins, success/failure refinement of already-merged short-circuit states, and source-order array-child traversal. Three remaining copied-bool proof violations in qualification code required the parent to add an explicit `loaded.ok` guard, as required by Core. No `.ok` spelling heuristic or blanket zero-initialization was restored.

### Copy-alone starter ownership triage

The compact3 embedded SDK starter reported five `OPENC-OWN-EXIT-001` errors: module 3/source 0 at bytes 2565, 3530 and 22451 (twice), and module 7/source 1 at byte 8085. These identify local declarations, not output parameters. Module ordering places `system.data` at 3 and `system.http` at 7.

Using `openc-ports2.exe`, the original generated starter reproduces all five errors. Replacing only its `system.data` source list with the current three disk sources removes exactly four: the embedded `data.p` predates the explicit `own buffer = buffer` constructor fixes. A complete current disk-module project, including all four filesystem sources, leaves only the HTTP error. The older monolithic embedded `file.p` is stale but is not the cause of these five diagnostics.

The surviving error is `system.http/source/server.p`'s `poll`: after `net.read` publishes local `memory.Bytes bytes`, the success branch copies `bytes.data` into a plain pointer and stores that pointer in `Event.backing`. This does not consume the local `Bytes` owner. The out `Event` parameter is correctly excluded from local exit-owner accounting. Normal local resources do not grant field-disassembly authority; an explicit consuming resource parameter does.

The tested root fix is now integrated in canonical `standard_library/system.http/source/server.p`: private helper `own ptr byte event_take_backing(own memory.Bytes bytes) { return bytes.data; }`, followed by `ptr byte owned_data = event_take_backing(bytes);` in the successful parse branch. It preserves the Event resource representation, allocation, public contract and matching event destructor. It adds no exported pointer API, allocation, host external or compiler waiver. The file library remains untouched. Reviewed contract/source freshness must be refreshed against HTTP source SHA-256 `5352cf0cd74d389af38941f46be140990a95842e2d8d139ec00d31e32c369367`; stale source bindings must not be bypassed.

Focused maintained fixtures under `tests/sh39/data/ownership/edges/` prove the distinction:

- `out_resource_parameter_good.p`: constructs and publishes a resource containing an owned `memory.Bytes`; native check, build and execution pass with empty stdout/stderr goldens.
- `local_pointer_handoff_bad.p`: mirrors the HTTP raw-pointer copy; native check and validating build both reject with the unchanged `OPENC-OWN-EXIT-001` golden, without publishing an executable.
- `owned_pointer_handoff_good.p`: consumes `Bytes` through an own-parameter helper and transfers its owned allocation; native check, build, execution and empty goldens pass.

With that scratch HTTP fix and fresh disk SDK sources, the complete generated console starter passes CHECK, a guarded native build, and exact `Hello from OpenC!\n` execution. Build measurements were 40,054,784 sampled private bytes, 45,035,520 peak job private bytes and 29,061,120 working-set bytes, with guarded-before-execution true and no memory-limit failure. Evidence is `%TEMP%/openc-sh39-copy-ownership/`: `embedded.out`, `data-only.out`, `disk.out`, `fixed.out`, `fixed-build.measure.json`, and targeted fixture check/build/run logs. These three focused regressions supplement, but do not alter or get substituted into, the frozen 45/10 qualification group inventories. The independent missing offline-provider copy-alone failure is not waived.

### Plain-struct pointer field regression

The retained `resource-fields` fixture `ordinary-struct-field-stays-checked.p` was incorrectly accepted by `openc-automation.exe`, producing 41/42 expectation matches. Its `bad(own Bytes b, ref View v)` legally discharges `b.data` but then passes the plain, non-owning `v.data` to an `own ptr` parameter. Core does not grant field-transfer authority to a plain struct/reference root. The fixture and its authored golden remain unchanged.

The root defect was the ordering in `flow_status_consume`: non-resource roots returned before the field-transfer authority check. The check now runs first for actual named member paths, using the AST name node and dot token rather than searching arbitrary expression spans. This preserves opaque/private pointer-producing call handling and does not misclassify nested calls such as the network server's allocation-address recovery as direct field transfers. Whole-owner movement, lineage, cleanup and out-parameter handling are unchanged; no new state arena, helper unit, global cache or cap increase is introduced.

The focused development image `%TEMP%/openc-sh39-pointer-view/openc-field-guard2.exe`, SHA-256 `588f98c2bcad064c6ecbca72e9bdef6e83240aa97c009240ec1e1eb9939f4581`, matches all 42 retained resource-field expectations. The formerly accepted case rejects with `OPENC-OWN-USE-AFTER-MOVE-001` at byte 563, length 6. The complete fresh disk-SDK console starter, using the canonical HTTP fix, also passes CHECK. Evidence is `matrix-fixed2.json`, `ordinary-struct-field-stays-checked.fixed2.out` and `canonical-http2.out` in that directory. The image was built under unchanged fixed guards: sampled private 265,101,312 bytes, job private 265,146,368 bytes and working set 59,805,696 bytes. This is a development compiler observation, not a size-goal or source-frozen bootstrap claim.

That same final image passes the canonical routed ownership group 45/45 and SDK group 10/10, with unchanged source/compiler/verifier bindings and guarded build/execution reports under `sh39-ownership-regressions-final/` and `sh39-sdk-collections-json-hash-final/`. All 42 retained fixture source hashes match their authored inventory. Guarded component self-CHECK also exits zero with no diagnostics (`self-check2.measure.json`), sampled private 200,331,264 bytes, peak job private 200,343,552 bytes and working set 28,921,856 bytes. No new compiler source unit needs registration for this fix. The final development image is 14,260,736 bytes, above the 12 MiB goal; these results do not waive reviewed-source freshness or replace the parent's source-frozen qualification/bootstrap work.

The verified stage20 compiler is 11,504,128 bytes, SHA-256 `96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7`. The integration EXE's final embedded size is parent-owned and has not been measured by this track. Keep the 12 MiB target and flag a redesign warning at 20 MiB; small fixture executables are not evidence of final embedded SDK size.
