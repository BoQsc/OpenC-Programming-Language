# SH-38 — friendly scripting and automation qualification

Status: **integrated-pending-qualification; not qualified**. The language,
library and verifier integrations are authored, with component evidence recorded
separately. This document and the
[proposal packet](../proposals/0002-friendly-scripting/README.md) define the
remaining exact-build evidence obligations. Neither component passes nor the
presence of an implementation qualifies the milestone.

## Scope and fixed constraints

- One language/frontend/type/ownership model across Core, eval, script, REPL and
  explicit `build --script FILE.p --output=PROGRAM.exe`.
- Canonical `text(...)`; ordered primitive/text parts for print/println/write,
  no automatic separators, no implicit ordinary coercion and no new text `+`.
  The closed family accepts 0–256 parts and constructs at most 1 MiB. Arguments
  evaluate left-to-right once before output; floating parts use the existing
  display contract, while round-trip numeric APIs remain a separate deliverable.
- Script-only automatic `system.script` prelude; ordinary Core can import the
  facade explicitly. Existing shadowing/ambiguity/private access rules remain.
  Explicit six-empty-module legacy builtin-provider profiles retain qualified
  Core-style scripts without implicitly loading incompatible typed facade
  bodies. Friendly names require a typed SDK or a real selected replacement;
  unavailability is explained before user effects.
- Friendly input/open/read/write/append/download, checked equivalents and a
  defined checked-failure/cleanup boundary, not hidden exceptions.
- Pure data/JSON/builders, headless text/JSON documents, safe PE/COFF inspection,
  supervised processes, verified HTTPS and bounded asynchronous HTTP/1.1.
- No GUI polish, general async syntax/callback/closure extension, rich Office
  engines, arbitrary machine-code execution or new target.
- Complete single executable at most **12 MiB**. Current-source compiler builds
  retain **256 MiB private / 64 MiB working set**. No new bootstrap exception.

## Required matrix

`verify_sh38_final.py` extends the entire 62-group SH-37 non-GUI matrix, including
native throughput retention and generated-resource freshness. It adds ten
SH-38 executable report groups and qualification contract unit tests: **73 groups**
with the current retained inventory. Native throughput runs alone after other
groups. There is no selected-subset completion switch or prior-report reuse.

An explicit allowlist of independent fast checks uses at most two lanes. All
conformance/differential checks, resource/performance checks, utilities and
network load remain serial; native throughput retention runs last, alone.
Compiler/source identity, resolved network-profile identity and all frozen
runtime-project/source bindings are checked before and after every gate. Each
observation is recorded once in canonical matrix order regardless of completion
order. Parallel scheduling does not waive, combine or reuse any gate.

| Group | Required evidence |
| --- | --- |
| sh38-scripting | Authored positive/negative fixtures in eval/script/native-script and Core; persistent sessions, trusted SDK versus ordinary module overrides, exact output, no replay/effects on compile failure, file facades, failures/cleanup/EOF/limits; 35 raw IEEE vectors in standalone PE and module-COFF without any mapped SDK |
| sh38-data | Text/builders/splitting/collections and JSON policies, ownership/limits, native allocator boundaries and six bound function-cache ownership/invalidation checks |
| sh38-utilities | Decimal f64 parsing/round-trip formatting; hex/Base64/SHA-256; clocks/deadlines/sleep/random and failure/limit behavior |
| sh38-filesystem | Bounded checked file copy and temporary-file creation, collision/error/limit behavior, cleanup and native/script parity |
| sh38-tasks | `system.task` live process stdin/stdout/stderr, pipelines, deadlines/cancellation, child exit, descendant and handle/buffer cleanup |
| sh38-network | HTTPS validation/redirect/deadline/cancel/publication; HTTP/1.1 operation lifecycle/backpressure/shutdown; independent 2,000-connection active load |
| sh38-documents | Text/JSON revisions, Unicode edits, transactions, undo, notifications, stale conflicts and watch cancellation |
| sh38-binary | Bounded endian/PE/COFF/import/export parsing, malformed data, inert inspection and supervised launch |
| sh38-programs-native | All seven maintained programs compiled through native script entry; paths/files and success/failure cases |
| sh38-programs-script | All seven maintained programs through CLI script entry; paths/files and same public behavior or a documented/tested capability boundary |
| sh38-contract-tests | Fail-closed harness/manifest/identity/schema tests; these alone do not qualify implementation |

Integrated verifier entry points are `verify_sh38_data.py`, `verify_sh38_utilities.py`, `verify_sh38_tasks.py`,
`verify_sh38_files.py`, `verify_sh38_network.py`, `verify_sh38_documents.py`, `verify_sh38_binary.py` and
`verify_sh38_programs.py`. Missing scripts, reports, programs or load evidence are
**FAIL**, not SKIP. Authored entry points are not substitute evidence, and no
stub passing verifiers are installed.

Coverage ownership does not reduce milestone scope. The data group is not
required to claim numeric/time/encoding, process-stream or file-facade tests it
does not execute. Utilities owns numeric round-trip, time/deadline and
encoding/checksum obligations; tasks owns live streams/pipelines; scripting
owns file convenience forms and the seven programs retain path/file scenarios.
Filesystem independently owns checked copy and temporary-file qualification;
its required coverage tags are `filesystem-copy`, `temporary-files` and
`limits-cleanup`. Data retains the required `text-splitting` obligation.
Contract tests protect the union of the former data obligations during this
reassignment. Existing SH-37 process/path/file qualification remains required.

## Integration report protocol

Each new executable group accepts `--executable EXE --output FRESH_DIRECTORY` and
writes `report.json`, returning nonzero on any failure. Program mode additionally
accepts `--script`. Reports identify `sha256` (or `compiler_sha256`), `status`,
`partial: false`, nonempty `cases` with unique `id` (or `name` plus `mode`) and `status: PASS`, and
`coverage`: the fulfilled obligations from the proposal's `qualification.json`.
Missing coverage, failed/empty rows or a different compiler hash fail even if
the child exits zero. Cases must represent actual independently checked
observations; a list of claims is not a substitute for tests.

Program reports additionally contain `programs` with each of the seven names,
`status: PASS`, and `execution: native-script` or `script` as appropriate. Each
program must have `main.p`, `openc.project.json` and `README.md` in its maintained
program directory. It must not depend on private `runtime_*` aliases or FFI.

Filesystem reports must contain the complete `verify_sh38_files.CASES` inventory
in both native and script modes with embedded libraries. Rows are named
`<case>-<mode>` and record `mode` and `status`. Omissions, duplicates, partial
runs and disk-library diagnostics cannot qualify the group.

Network, document, binary and filesystem compiler operations additionally
require guarded per-command evidence. The exact native-build inventory is
checked against fresh group project/output paths; networking requires all
eight check/build operations. Every `compiler_measurement` (or network
`compiler_resource_observations` entry) binds the executable SHA-256 and exact
argv SHA-256, preserves 256 MiB private / 64 MiB working-set limits, and records
successful pre-execution Job assignment with no timeout, truncation or memory
failure. The argv hash is SHA-256 of compact UTF-8 JSON with `ensure_ascii=False`
and separators `(',', ':')`. Older hash-less reports are not reusable evidence.

The networking report's `load` object binds an independently implemented driver
and a frozen profile by absolute path and SHA-256. It records status, actual
hardware, simultaneous connections, completed requests, active duration, p99
latency, peak server private bytes and passing required scenarios. A committed
base profile fixes the driver and all budgets. Its reference desktop hardware
is not a claim about a CI runner. Resolve a fresh machine-specific profile
before evaluating the candidate; do not change targets after measuring them.
At least 2,000 simultaneous connections must carry sustained active requests;
idle sockets are insufficient.

The fixed base requirements are loopback HTTP/1.1, at least 20,000 completed
requests over 30 seconds, p99 at most 1,000 ms and at most 256 MiB server private
bytes, including all required failure/backpressure/shutdown scenarios.

`verify_sh38_final.py --freeze-network-profile --output FRESH_DIRECTORY` creates
`network-load-profile.json` with schema `openc.sh38.network_load_resolved.v1`.
It copies every base budget/scenario/driver field unchanged, records actual
hardware through the independent network verifier's observer, and binds
`base_profile.path` (checkout-relative), `base_profile.sha256`,
`source_fingerprint`, `source_revision` and `frozen_at_utc`. Only hardware and
provenance metadata differ from the committed base. A machine mismatch, changed
driver, changed budget or different frozen source is a failure.

The full matrix requires `--network-profile PATH_TO_RESOLVED_JSON` and forwards
that exact path as `--load-profile` to `verify_sh38_network.py`. It checks the
resolved profile hash before and after every gate. The network verifier must
validate the base binding and compare actual load hardware to the resolved
hardware, not to the reference desktop. This works unchanged on push/manual CI
while retaining identical budgets and honest machine observations.

## Mandatory allocator boundary probe

The `sh38-data` gate receives `--runtime-project` from the exact authored project
in the validated candidate bootstrap snapshot. It must not discover the mutable
canonical compiler project. The complete data verifier always attempts the
native allocator probe, including when another data/program case fails, and
preserves every failure.

Qualification requires exactly one passing `allocator-live-boundaries` /
`internal-native` observation, `allocator_probe_required: true`, and matching
compiler, frozen project and complete module-source SHA-256 bindings. Missing
probe evidence is a failure, even under a passing report header. The qualifier
rechecks the frozen project and source bindings around every gate and at
completion. This probe does not establish utilities, time or
encoding coverage; those remain the utilities gate's obligations.

## Mandatory VM-cache ownership probe

The same data gate must also report `cache_probe_required: true`, a complete
`cache_probe` report and all six ordered `internal-native` cache observations.
They cover producer-map reuse, the unchanged **16 MiB** cap without eviction,
failed-cell rollback, generation invalidation with retained state, recursive
fresh frames and cache release. These are additional mandatory data evidence,
not an extra top-level gate or a replacement for retained worker qualification.

The final qualifier validates the exact authored inventory from
`verify_sh38_vm_cache.EXPECTED_CASES`, compiler identity, frozen project and all
runtime-source hashes, probe-source hash, hard cap and unchanged build/run
memory/time guards. Missing, partial, duplicated, stale, differently bound or
unguarded cache evidence fails even when the data report claims success.

## Seven acceptance programs

`SH38_INPUT_FILE`, `SH38_DATA_REPORT`, `SH38_DOWNLOADER`,
`SH38_TASK_PIPELINE`, `SH38_LIVE_DOCUMENT`, `SH38_HTTP_SERVICE`, and
`SH38_BINARY_TOOL` must be maintained public-API examples, not verifier-only
synthetic probes. Cover Unicode, malformed data, EOF, denied/missing paths,
partial effects, cancellation, process exit, slow clients and cleanup. Load
traffic comes from an independent non-OpenC driver with committed source/config.

## Exact source and executable

First regenerate reference/resources/examples and integrate all source/version
registrations. Freeze the entire checkout, then build through the pinned seed
and existing bridge to twenty current-source generations. Generations 2–20
must be byte-identical. Bind the complete authored project/snapshot, bridge,
resource guards and final EXE hash; a compiler-only bridge is never the product.

```text
python tests/test_sh38_contract.py
python compiler/selfhost/verify_sh38_final.py --freeze-network-profile --output build-output/z28/sh38/network-freeze
python compiler/selfhost/verify_sh38_final.py --freeze-source --output build-output/z28/sh38/freeze
python compiler/selfhost/sh28_sh27_baseline.py --method download --output build-output/z28/sh38/baseline
python compiler/selfhost/bootstrap_sh28.py --generations 20 --output build-output/z28/sh38/bootstrap
python compiler/selfhost/verify_sh38_final.py --compiler build-output/z28/sh38/bootstrap/candidate/stage20/openc.exe --bootstrap-report build-output/z28/sh38/bootstrap/bootstrap-result.json --source-freeze build-output/z28/sh38/freeze/source-freeze.json --network-profile build-output/z28/sh38/network-freeze/network-load-profile.json --baseline build-output/z28/sh38/baseline/openc.exe --output build-output/z28/sh38/matrix
```

Use fresh ignored evidence directories. Every gate validates source and EXE
identity before and after execution. Reports/logs are hashed and retained.
Qualified status requires every retained and new group, all seven programs,
the frozen independent load profile and unchanged final identity. A failure
requires correction and a new full run, not omitting a gate or raising limits.

This matrix does not certify GUI polish, privileged network-denial isolation,
stable release publication or arbitrary code sandboxing. Those remain separate
claims. This qualification integration track neither commits nor pushes source changes.
