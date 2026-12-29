# Native paired-revision benchmark

## Scope and interfaces

This track owns only new `sh39_benchmark_revision*.p`,
`tests/sh39/benchmark-revision`, and this document. The frozen nine portfolio
units are read-only dependencies. Shared dispatch and project registration are
integrated. The paired workflow now invokes the embedded controller through a
strict JSON request; remote GitHub dispatch, push and publication are untouched.

- `unsafe i32 sh39_benchmark_revision_command()` implements
  `tool benchmark-revision --root=REPOSITORY --seed=EXE --baseline-ref=REF
  --output=FRESH-REPORT.json [--pairs=3..31] [--workload=large_functions|control_flow]
  [--allow-binary-difference] [--require-gain]`.
- `unsafe i32 sh39_benchmark_revision_contract_command()` is a compiler-free
  input/statistics contract command. The separate standalone component fixture
  generates and functionally exercises both valid workload forms.
- `tool benchmark-revision-ci REQUEST.json` is the maintained CI transport.
  The nine required fields are `schema`, `root`, `seed`, `baseline_ref`, `pairs`,
  `workload`, `output`, `allow_binary_difference` and `require_gain`.
  Its schema is `openc.sh39.paired_revision_request.v1`. `pairs` is a string in
  the original 3–31 range; both booleans must be JSON `true`. Unknown/duplicate
  fields, wrong types, NUL paths, disabled gain checks and unsupported workloads
  fail before benchmark execution. One positive and twelve negative request
  contracts are included in `benchmark-revision-contract`.

The workflow retains its inputs, exact checkout/upload actions, local seed,
20-minute deadline and 90-day evidence retention. The native workflow byte pin
is deliberately updated with this reviewed caller migration; retained Python
controller/corpus authority pins are unchanged. The registered SH39 controller
checkout still needs real qualified-input admission. The YAML migration and
parser contracts do not constitute a hosted paired-performance pass or retire
the other production/comparator callsites.

The paired workflow supplies `--allow-binary-difference --require-gain`, default
baseline `ab7dde464e43b4749beafa5e3cc40603dbea6f81`, 11 pairs, and
`large_functions`. Native CLI environment fallbacks retain `SH27_BASELINE_REF`,
`SH27_PAIRS`, `SH27_WORKLOAD`. Missing baseline without its environment fallback
is rejected, as in the original CLI.

## Actual dependencies

Git provides local commit resolution and clean baseline source materialization.
It is a genuine external revision/filesystem tool, **not an independent
performance oracle**. Windows native file, process/job, clock, disk-space,
environment and host-information APIs are OS dependencies. The retained OpenC
seed is a benchmark bootstrap input. This workflow invokes **only OpenC** as a
compiler: MSVC, Clang, DMD and LDC branches in the imported production controller
are outside this workflow and must not be claimed as migrated comparator lanes.
No first-party Python/PowerShell/batch controller is invoked.

There is no original outer controller RAM profile to invent here. Invoke the
native controller directly with its 20-minute deadline and explicit child
profiles. An enclosing hard-inherited 256/64 job cannot be described as a
512/512 benchmark run; do not silently substitute one for the other. The
standalone component tests deliberately use ordinary 256/64 limits and make no
claim to have exercised the historical 512/512 revision workflow.

The native implementation may reuse portfolio JSON-number formatting, median,
capture-validation, native source inventory and owned-tree cleanup helpers.
It must **not** reuse that bootstrap's frozen baseline hash, cache flags or
256/64 compiler profile: those contracts differ here.

## Coverage checkpoint

| Original | Required native contract |
| --- | --- |
| Maintained workflow | `.github/workflows/openc-performance-paired.yml`, exact byte pin |
| Controller | `benchmark_sh27_paired_revision.py`, exact byte pin |
| Imported controllers | `benchmark_sh27_production.py`, `windows_process_measure.py`, exact byte pins; no independent-oracle relabeling |
| Corpus | `benchmarks/sh27/CORPUS.json`, schema/limits/runtime fixture validation and exact SHA-256 |
| Resolution | `git rev-parse --verify --end-of-options REF^{commit}`; distinct baseline and HEAD commits |
| Candidate | Actual current checkout, not silently equated with pristine HEAD; record source hashes and dirty state |
| Baseline | Clean resolved commit source, materialized only inside a fresh owned directory; never change HEAD/index |
| Bootstrap | Same seed starts each revision; three stages each, byte-exact stage2/stage3; no added `--no-cache` |
| Bootstrap profile | Explicit original **512 MiB private / 512 MiB WS**, 180 seconds, 10 ms, 2 MiB per stream |
| Measured compilation profile | Explicit original **512/512 MiB**, 10 ms, 2 MiB per stream; no original per-compiler timeout |
| Workflow deadline | Original 20 minutes bounds compiler/Git waits; do not pretend an invented 180-second sample timeout was original |
| Program profile | Explicit original **512/512 MiB**, 10 ms, 2 MiB per stream, 30 seconds; original generated valid programs only |
| Ordinary compiler policy | **256 MiB private / 64 MiB WS remains unchanged**; the named legacy benchmark profiles are not ordinary compiler defaults |
| Disk | At least 268,435,456 bytes free before bootstrap stages and every sample |
| Corpus generation | Exact arithmetic/control-flow source, file/function numbering, expected-value calculation and source-tree hash recipe |
| Workloads | large_functions = 8 x 256 x 12; control_flow = 4 x 64 x 9; only the first file's functions execute, as originally |
| Pair order | baseline/candidate on even zero-based pairs; candidate/baseline on odd pairs |
| Counts | 3..31, default 11; no reduced count labeled full acceptance |
| Samples | Compile then execute exact output, guard/truncation/exit checks, image SHA before/after execution, timings, disk and raw measurements |
| Identity policy | All generated image hashes identical unless explicit allow-binary-difference; semantic execution is still required |
| Statistics | Each paired candidate-minus-baseline delta rounded to six decimals; median (including even counts), strict majority negative wins; min/median/nearest-rank p95/max and raw times |
| Output | `openc.sh27.paired_revision.v1`; all original checks, seed/corpus/source identities, bootstrap records and raw paired evidence |
| Misnamed legacy check | Preserve `all_program_outputs_byte_exact` as the original image-hash alias, with explicit clarification; not a new stdout-equivalence claim |
| Transport | Parent retains pinned checkout/upload actions, read-only contents, 20-minute job, 90-day evidence upload; no remote dispatch authorized |

Baseline materialization uses Git's `--work-tree=FRESH-DIRECTORY restore
--source=COMMIT --worktree -- OpenC-1.0`, not a registered worktree and not an
index/HEAD-changing checkout. Cleanup refuses reparse points and operates only
within the fresh owned tree. Hash inventories survive cleanup; unnecessary
baseline copies and superseded bootstrap executables do not.

## Registration handoff

Six new units belong in the parent's main module; only two dispatch bindings
are needed:

| Unit | Responsibility |
| --- | --- |
| `sh39_benchmark_revision.p` | CLI, local revision orchestration, alternating pairs, final policy/report and internal deadline |
| `sh39_benchmark_revision_policy.p` | Five exact authority pins, environment/CLI validation, corpus validation and source inventories |
| `sh39_benchmark_revision_process.p` | Read-only commit resolution, owned baseline materialization, host/UTC facts, explicit profiles, three-stage bootstraps and actual byte comparison |
| `sh39_benchmark_revision_fixture.p` | Exact corpus text/project/tree generation; compile then execute only its valid generated programs; identity and raw evidence retention |
| `sh39_benchmark_revision_report.p` | Original flat sample checks plus native raw guards, summaries, nearest-rank p95, paired delta reduction |
| `sh39_benchmark_revision_model.p` | Pure arithmetic/control-flow source model, fixed ordinal ordering, decision logic and exact binary64-to-six-decimal rounding |

Frozen portfolio helper dependencies are
`sh39_benchmark_portfolio_number`, `sh39_benchmark_portfolio_median`,
`sh39_benchmark_portfolio_capture_valid`, `sh39_benchmark_portfolio_walk`,
`sh39_benchmark_portfolio_catalog`, and
`sh39_benchmark_portfolio_remove_tree`. Ordinary shared SH39 file/JSON/host/hash
helpers and `sh39_retention_headroom` supply the existing native OS primitives.
No frozen portfolio unit is changed or duplicated by this implementation.

The paired controller's bootstrap is deliberately new: all six stages retain
the original 512/512 profile and normal cache policy, both chains begin at the
same retained seed, stage2/stage3 compare actual bytes as well as hashes, and
every compiler is identified and size-reported. Candidate HEAD identity is
distinct from the separately recorded dirty current-source inventory. Source,
seed, generated fixture, compiler images and authority pins are checked again
after sampling. Binary-difference permission never exempts execution, guards,
sample counts, source stability or the requested gain check.

`round(delta, 6)` is not replaced by a lossy `delta * 1e6` approximation:
the native model splits the IEEE binary64 mantissa product into two integer
words, compares the exact remainder and implements nearest/ties-even decimal
rounding. The displayed median is rounded separately, while gain uses the
unrounded median of the already rounded deltas, matching the original order of
operations.

## Validation boundary

The full paired workflow is not run while the parent fixes the newer cohort's
64 MiB working-set failure. Ports9 may support bounded standalone component
tests only; no mutable source projection is a qualification certificate. No
CI-migration closure, release, remote publication or current SH39 commit is
claimed. The 12 MiB executable goal and 20 MiB architecture-review warning
remain distinct; actual generated compiler sizes must be reported honestly.
The admitted ports9 producer is 15,988,736 bytes (15.25 MiB), 3,405,824 bytes
above the 12 MiB goal, below the 20 MiB warning. This track has not produced or
size-qualified an integrated compiler containing the new units.

Observed bounded component checks (all windows hidden, ordinary 256/64 guards):

- Production model compiles and prints `benchmark-revision-model-contract-ok`.
  Count/order/gain policy, decimal-rounding boundaries and buffer bounds pass.
- Both first-file workload outputs compile and execute correctly: arithmetic
  expected value 75,133; control-flow expected value 12,694. These are valid
  source-generation functional tests, not reduced-count performance evidence.
- Per-build and per-execution `*-measurement.json` records retain the actual
  guards and observed exits. No Python controller or foreign-language verifier
  is invoked to obtain these passes.
- `project-projection.p` is native test preparation only. It references the
  current canonical sources, the read-only nine portfolio units if missing,
  and these six units without modifying shared registration or copying source
  trees. Its native semantic check is component-only and is not a matched
  snapshot, full bootstrap, historical-limit benchmark, or qualification gate.
- Native semantic acceptance passes for all six new units in the observed
  661-source mutable projection, using ports9 under 256/64 component guards.

The complete revision performance workflow and integrated contract dispatch
remain unrun pending parent registration/testing and a suitable cohort. The
other production-controller comparator branches and the wider legacy-workflow
migration remain active work, not historical waivers.
