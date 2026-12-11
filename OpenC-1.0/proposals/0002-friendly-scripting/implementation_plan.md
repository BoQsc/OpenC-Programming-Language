# Parallel implementation and convergence plan

Status: implementation-in-progress; no complete qualification evidence yet.

## Freeze contracts first

1. Record public facade signatures, checked equivalents, owned result movement,
   convenience failure lowering, limit and float/JSON policies.
2. Freeze diagnostic identities/content, native-script entry and session failure
   behavior. Keep the existing Core shadowing and status/out obligations.
3. Freeze HTTP/JSON/document/binary ownership and operation completion records.
4. Record network load hardware, concurrency, active traffic, duration, latency,
   resource budgets and an independently implemented driver/config. Commit that
   profile before treating measurements as qualification evidence.

These interfaces are shared dependencies, not permission for each parallel
track to invent different names, failure paths or result layouts.

## Disjoint tracks

| Track | Work and exit evidence |
| --- | --- |
| Parent/compiler | Declaration-based calls, typed text parts, console/file prelude facade, capability checks, checked boundary/cleanup, native script lowering, version/source registration |
| Library/data | Pure concrete builders/collections and JSON contracts; `verify_sh38_data.py` |
| Utilities | `system.numeric` decimal f64 parse/round-trip formatting and `system.utility` hex/Base64/SHA-256, clocks/sleep/random; `verify_sh38_utilities.py` |
| Tasks | `system.task` live process streams, pipelines, cancellation/deadlines and deterministic descendant/handle/buffer cleanup; `verify_sh38_tasks.py` |
| Network | Verified HTTPS, typed completion I/O, HTTP/1.1, bounds/cancel/backpressure; independent load driver/profile; `verify_sh38_network.py` |
| Documents | Headless revisions/edits/transactions/undo/watch/conflicts; `verify_sh38_documents.py` |
| Binary | Bounded PE/COFF inspection and supervised execution; `verify_sh38_binary.py` |
| Qualification | This packet, scripting fixtures, `verify_sh38_scripting.py`, exact-binary full qualifier and scaffold unit tests |
| Integration | Seven maintained acceptance programs and `verify_sh38_programs.py`, generated API/reference/example resources, source packaging |

## Early architectural proofs

- Measure representative new text/data/network/runtime code in the complete
  single executable against 12 MiB, before committing to a large architecture.
- Prove owned file failure cleanup and persistent session lifetime once, then
  reuse the mechanism across every convenience facade.
- Verify the same script native/eval/script/REPL semantics, including no replay
  and compile-failure/no-effects. Avoid a special bridge for each spelling.
- Demonstrate a bounded completion lifecycle and cancellation race before
  building server features over it. Do not substitute blocking per-client threads.

## Seven maintained public-API programs

1. `SH38_INPUT_FILE`: prompted input, UTF-8 file output, EOF/error behavior.
2. `SH38_DATA_REPORT`: traversal/metadata to bounded structured JSON.
3. `SH38_DOWNLOADER`: HTTPS to file, cancellation, certificate/size/time limits.
4. `SH38_TASK_PIPELINE`: structured process pipeline, streams, child exit/timeout.
5. `SH38_LIVE_DOCUMENT`: transactional text/JSON edits, revisions, undo/conflicts.
6. `SH38_HTTP_SERVICE`: bounded HTTP/1.1 under 2,000 active connections, slow
   clients, cancellation and shutdown.
7. `SH38_BINARY_TOOL`: inert PE/COFF report and explicit supervised launch.

Each lives under `programs/`, with source, project and README, uses public APIs,
and has independent expected success/failure observations. Applicable script,
interactive and native-script execution must agree; unavailable contexts need
an explicit capability boundary and negative test, not a silently omitted case.

## Convergence and completion

Run focused fixtures while developing, without calling component passes final.
Integrate signatures and source registration, regenerate resources, then freeze
the whole checkout. Build through pinned provenance and twenty current-source
generations; require generations 2–20 byte-identical. Run all retained SH-37 and
SH-38 gates on that exact executable under the existing limits. Retain every
failed attempt accurately. Any source/binary substitution invalidates the run;
fix the cause and create fresh complete evidence.

Only a full `verify_sh38_final.py` PASS qualifies SH-38. Publication and source
commit/push require the parent's explicit workflow; this scaffolding track
performs neither. Missing verifiers, load evidence, programs or contracts remain
failures, not deferred work hidden behind a completion label.
