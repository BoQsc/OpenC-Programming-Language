# Native cold-cache benchmark portfolio

## Native CI request transport

`openc tool benchmark-portfolio-ci REQUEST.json` accepts exactly `schema`,
`root` and `output`. The schema is `openc.sh39.cache_portfolio_request.v1`;
the two paths must be nonempty, NUL-free and distinct. Duplicate/unknown fields,
wrong types and oversized requests fail before launching a benchmark worker.
The request cannot override budgets, pair counts or gain requirements.

The GitHub workflow uses this embedded entry directly as its JSON custom shell.
It shares the ordinary CLI execution path, including the owned native outer
guard retained as `outer-guard.json`. No foreign first-party controller runs.
The original source-cut, baseline identity, inner/outer budgets, 25-minute
timeout and 90-day evidence retention remain. Hosted controller admission and
a successful eligible-tree experiment are still required; source wiring alone
is not an observed CI pass.

## Integration checkpoint

Ownership is limited to new `sh39_benchmark_portfolio*.p` units, this document,
and `tests/sh39/benchmark-portfolio`. The parent owns dispatch/project/workflow
integration and the separate source-partition benchmark. No executable mutation,
malformed executable execution, fault injection, or qualification waiver belongs
to this workflow.

Concrete integration interfaces:

- `unsafe i32 sh39_benchmark_portfolio_command()` implements
  `tool benchmark-portfolio --root=REPOSITORY --output=FRESH-DIRECTORY`.
- `unsafe i32 sh39_benchmark_portfolio_contract_command()` implements
  `tool benchmark-portfolio-contract` without starting compiler processes.
- `unsafe i32 sh39_benchmark_portfolio_worker_command()` is the internal
  `tool benchmark-portfolio-worker` self-launch entry. It requires the fresh
  invocation record and exact runner identity written by the public entry.
- `sh39_benchmark_portfolio_pin_policy(root, evidence)` validates the maintained
  workflow and script byte hashes and emits their identities.
- `sh39_benchmark_portfolio_reduce(results, qualified)` requires all four retained
  results, qualifies each design only on two PASS observations, and never
  authorizes production promotion.

## Exact original coverage

Authority: `.github/workflows/openc-cache-portfolio.yml` and
`.github/scripts/sh27_cache_portfolio.py`, plus the invoked
`benchmark_native_object_cache.py` cold-comparison path. These are maintained
first-party inputs being ported, **not independent oracles**.

| Original contract | Native implementation contract |
| --- | --- |
| Frozen source commit | `bf6c9114fef0c2396125ea76ec789f2e9bda7d43` |
| Baseline c3 SHA-256 | `f97d4610573391cb4d8f5d4acd71b38a5a2337462e5992c2568413cb8a06a44d` |
| Isolation cut | Exact seven original source paths; any other tracked diff fails |
| Designs | baseline, async-identity, serial-control |
| Serial scheduling control | Exactly one `native_frontend_begin_identity(frontend);` source marker; replace with original serial comment; LF text |
| Bootstrap | Three generations per design; c2 == c3; baseline c3 equals frozen hash |
| Generation controls | Only baseline c1 permits cache; all other generations use `--no-cache` |
| Baseline seed | `.github/bootstrap/openc-stage0.exe`; variants start from baseline c3 |
| Transition profile | 512 MiB private / 256 MiB working set, 180 s, 10 ms sampling, 2 MiB per stream |
| Ordinary compiler profile | 256 MiB private / 64 MiB working set, never relaxed |
| Ordinary generation profile | 180 s, 10 ms, 2 MiB per stream |
| Measured fixture profile | 120 s, 10 ms, 1 MiB per stream |
| Outer workflow profile | 512 MiB private / 256 MiB working set; 25-minute job deadline |
| Fixture | medium, four modules x six files x 128 functions, ordinary cached builds |
| Comparison | Cold publication between exact baseline and candidate compilers |
| Counts | 31 pairs, five interleaved observations per side, two repeats per design |
| Repeat order | async then serial; serial then async |
| Lane order | cold/null alternates by pair; comparison parity uses original lane ordinal cold=0, null=3 |
| Null | Same baseline compiler and same cold operation on both sides |
| Per-sample checks | Successful observed exit, guards, no timeout/truncation, zero hits, expected misses, zero publish failures, byte-identical image hash |
| Prime | At least two groups, zero hits/failures, same image as uncached preheat |
| Aggregation | Arithmetic mean elapsed time, maxima for memory, every raw observation retained |
| Decision | Median paired cold delta strictly below negative median absolute null delta; strict majority wins |
| Retention | All four results, including rejected designs and partial failure evidence |
| Summary | `openc.sh27.cold_cache_portfolio.v1`, EVIDENCE_COMPLETE only after four complete reports; promotion false |
| CI transport | Parent retains checkout/upload commit pins, read-only permissions, no credential persistence, serialized non-cancelling concurrency and 90-day JSON artifact retention |

The original outer guard samples at 100 ms and captures at most 8 MiB per
stream. The native public entry supervises a hidden **same-executable** worker
under that distinct profile and writes `outer-guard.json`. It does not impose
the outer profile on ordinary compiler children in place of their 256/64 MiB
limits. The 25-minute job ceiling becomes a bounded native worker deadline.

All six byte-exact authority pins are in
`sh39_benchmark_portfolio_authority_hash`. A changed authority fails preflight;
it is not silently treated as historical. Review an intentional authority
update against this table before changing a pin.

## Units and integration

Add these nine units to the existing main module (parent-owned operation):

1. `sh39_benchmark_portfolio.p`: strict CLI, outer guard, source preflight,
   design/repeat sequencing, portfolio retention.
2. `sh39_benchmark_portfolio_policy.p`: six authority hashes, seven-path cut,
   original revision/image pins, marker normalization, guard validation,
   reparse-refusing owned-workspace cleanup.
3. `sh39_benchmark_portfolio_prepare.p`: explicit Git revision reads, native
   source snapshots, per-file SHA-256 catalogs and project rewrite.
4. `sh39_benchmark_portfolio_bootstrap.p`: nine guarded generations,
   source/project/seed stability, fixed points and honest image sizes.
5. `sh39_benchmark_portfolio_fixture.p`: exact medium source generator and
   measured ordinary build checks. Generated fixture images are hashed,
   **never executed**, and removed with their owned cache trees.
6. `sh39_benchmark_portfolio_pairs.p`: 622 builds per complete comparison
   (preheat + prime + 31 x 2 lanes x 5 observations x 2 sides), raw observations,
   memory maxima, arithmetic means, rolling failure evidence and summaries.
7. `sh39_benchmark_portfolio_report.p`: bounded JSON numbers, strict four-row
   portfolio reducer and median summary serialization.
8. `sh39_benchmark_portfolio_statistics.p`: independent fixed-ordinal scheduling,
   medians, strict null-floor/majority predicate and executable component tests.
9. `sh39_benchmark_portfolio_contract.p`: source-cut, marker, pin-shape,
   report-reducer and statistics contract command.

Bind the three commands above in shared dispatch. No project, dispatch or YAML
is changed by this patch. The maintained legacy workflow is **not migrated in
CI merely by these files existing**. The wider CONVERT272 / 19 legacy-workflow
remainder stays open.

`inputs.json`, per-design `source-hashes.json`, all `cN.json` observations,
`compilers.json`, all four paired JSON files and `portfolio.json` retain input
and binary identities. Only redundant c1/c2 images are removed after the exact
fixed point is established. Benchmark sample cache/image payloads are removed
immediately, not retained as redundant build trees. Rejected performance
designs still produce complete reports, and failed observations remain marked
incomplete; partial means cannot become decision input. The public command
succeeds on complete evidence even when no design qualifies, as in the
original portfolio. It never authorizes promotion.

Generated baseline/candidate compiler executables are benchmark subjects, not
shipped helpers or extracted first-party tool implementations. Production
automation remains in the single running OpenC executable.

Git is an explicit operating-system/tool dependency for source revision reads and
diffs, not an independent benchmark oracle. Windows process/job/clock/file APIs
provide the hidden native measurement implementation. No Python, PowerShell,
batch, extracted tool, or helper interpreter is invoked by the implementation.

## Validation boundary

Contract tests are safe report/input/statistics checks; they do not claim a
release certificate. The earlier 633-source build exceeded its original 64 MiB
working-set guard; that failure is not waived. The parent subsequently admitted
the full 636-source `build-output/z28/sh39/initial/openc-ports9.exe` producer at
the unchanged 256/64 MiB limits. Its SHA-256 is
`38d9524542581a6e058fcdb35ccf5b3f58ddf925c29d266e1809a25cf49bc499`.
It is a mutable canonical-source development build, **not a frozen new
full-matrix qualification certificate**. The older 581-source
`openc-merge-fixed.exe` projection and ports4 do not become full qualification
evidence either.

Observed component validation with ports9:

- `openc.project.json` in the test directory compiles the production statistics
  unit directly, not a foreign-language implementation or a duplicate algorithm.
- Hidden guarded build and execution pass; the executable prints
  `benchmark-portfolio-statistics-contract-ok`. It checks all 310 cold/null
  scheduling combinations, signed odd/even medians and strict decision edges.
- `project-projection.p` is native test preparation, not a production wrapper.
  It prepares a project referencing canonical sources plus the nine new units
  without editing the shared manifest or duplicating a build tree. Its output
  is for `check`, **not** a source-matched compiler gate or release qualification.
- The nine units pass native semantic acceptance in that projection. The
  integrated contract command and the expensive 2,488-build complete portfolio
  remain unexecuted pending parent integration and suitable isolated inputs.

Keep the small `*-measurement.json` records as component evidence. Do not call
their success CI closure or claim the legacy workflow stopped using Python.

The executable goal is 12,582,912 bytes; 20,971,520 bytes triggers architecture
review, not a replacement goal or hard size pass threshold. Actual image size and
positive goal deviation are recorded for every generated compiler.
The admitted ports9 producer is 15,988,736 bytes (15.25 MiB): **3,405,824 bytes
above the 12 MiB goal**, below the 20 MiB review warning. No integrated image
containing this new portfolio implementation has been size-qualified here.
