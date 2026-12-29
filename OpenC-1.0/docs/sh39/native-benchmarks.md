# Embedded source-worker benchmark tools

These are native OpenC implementations, not wrappers around retained Python
authorities. Historical source files and corpus hashes are verification inputs.
Windows process supervision is a platform dependency. None of these component
commands claims twenty-generation or full-matrix qualification.

## Order-alternated pairs

`openc tool benchmark-parallel REQUEST.json` accepts exactly:

```json
{
  "schema": "openc.sh39.native_parallel_request.v1",
  "root": "PATH_TO_PRODUCT_ROOT",
  "compiler": "PATH_TO_COMPILER",
  "output": "FRESH_REPORT.json",
  "workload": "control_flow",
  "pairs": 11,
  "source_chunks": 2,
  "require_gain": true
}
```

Workloads are `selfhost`, `many_files`, `large_functions` and `control_flow`.
Worker selections are integer `2`, integer `4` or string `"auto"`; pair counts
are 3 through 31. Serial and parallel order alternates. Original whole-Job
512 MiB private/working-set guards, 180-second child deadlines, 10 ms sampling
and two-MiB capture limits remain. Generated inputs match pinned corpus goldens.
Every output hash must agree. Raw samples, checkpoints, median/majority gain
rules and first-pair binaries are retained; later binaries are hashed before
owned-run pruning. A functional run with `require_gain: false` is not a speed
gain proof. `benchmark-parallel-check ROOT FRESH_OUTPUT` includes actual paired
compiles and twenty-one request, reducer, identity and retention cases.

## Worker memory tradeoff

`openc tool worker-tradeoff REQUEST.json` accepts exactly:

```json
{
  "schema": "openc.sh39.worker_tradeoff_request.v1",
  "two_proof": "ACTUAL_TWO_WORKER_PROOF.json",
  "four_proof": "ACTUAL_FOUR_WORKER_PROOF.json",
  "output": "FRESH_REPORT.json",
  "minimum_savings_mib": 32,
  "low_memory_ceiling_mib": 128
}
```

Both proofs must pass, identify one exact compiler, and contain the required
control-flow, large-function and self-host results with exact serial outputs.
Two workers must not regress Job memory. A 32 MiB saving is required unless
the four-worker peak is already at most 128 MiB. This reduction never replaces
the original actual RAM guards. Malformed peaks, strings masquerading as
booleans, missing identities and threshold overflow fail.
`worker-tradeoff-check` tests twenty-one boundaries and malformed case records.

## Source scheduling and diagnostics

`openc tool native-chunks REQUEST.json` takes exactly `schema`
(`openc.sh39.native_chunks_request.v1`), `root`, `compiler`, `output`,
`source_chunks` (integer 2/4 or string `"auto"`) and Boolean
`profile_type_queries`. It actually builds self-host, small-file, many-file,
large-function and control-flow inputs in serial, explicit-worker and public
default modes. It checks full output bytes, actual timing accounting, source
goldens and every guard. Artifact commands preserve the project's subsystem and
manifest so deployment differences cannot disguise a scheduling comparison.

One- and two-error control-flow fixtures must reject without publishing an
image, including five repeated worker runs for simultaneous errors. The current
public `build`/`run` contract intentionally leaves stdout empty and emits
source-oriented errors on stderr. `artifact` additionally retains private
acceptance records on stdout. The native proof requires identical stderr and
exit codes in every mode, byte-identical private stdout in artifact modes, and
empty public-build stdout. Only the single exact artifact result footer is
removed for that comparison; missing or duplicate footers fail. No diagnostic
line or user-facing error is silently ignored. The retained Python driver
predates that public diagnostic contract.

The timing checker retains the current documented 256-source concurrency cap:
adaptive source scheduling chooses at most two workers above that count, and
explicit four-source emission uses at most two flow workers above that count.
The original byte/time/RAM assertions remain. These decisions are separately
tested at 256/257 sources; they are not arbitrary acceptance of either count.

The first actual v202 two/four runs are retained failures, not milestone closure.
They expose module-table versus global-source emission ordering in self-host,
the stale timing-policy expectation and a negative-test guard that incorrectly
required compiler exit zero. The guard correction admits expected nonzero
outcomes only after all unchanged supervision, Job, private, working-set,
sampling and capture checks pass. Positive benchmark samples still require zero.
Canonical native link ordering passes the complete v204 two/four/adaptive
proofs, all 75 guarded commands, and its permutation/malformed-input regressions.

## Advisory assessments and current flow tools

The user-authorized [assessment policy v2](assessment-policy.md) makes relative
RAM savings and timing gains advisory, not correctness waivers. Request schemas
`worker_tradeoff_request.v2`, `native_parallel_request.v2` and
`flow_parallel_request.v2` select the new policy. Their reports keep the actual
measurements, original threshold outcomes and explicit warning counts. The v1
requests remain strict. Missing data, wrong output, changed identities and
absolute guard failures still fail in both modes.

The actual v204 worker proofs, reduced by v211, retain `FAIL` under the v1
32-MiB savings rule. The v2 assessment succeeds with one advisory warning;
its `historical_threshold_met` remains false. v213 passes 128 policy decisions,
six complete/invalid proof scenarios and fifteen request-shape checks.

The registered `benchmark-flow` tool passes all twenty component cases on
v206 and v208, including six alternating real builds, both target executions,
fresh-output refusal and unchanged image/input checks. It is not a full matrix
or throughput qualification certificate.

`tool flow-baseline REQUEST.json` takes the strict six-field schema
`openc.sh39.flow_baseline_request.v1`: `root` (repository), `baseline_ref`,
`seed`, `seed_sha256`, `output`, plus `schema`. It resolves a local Git commit,
restores an owned source checkout, builds three generations under the original
512/512-MiB inner guards, requires stage 2/3 byte identity, retains every raw
measurement and removes only its owned checkout. Git is an explicit local
source-comparison dependency, not an OpenC runtime requirement.

The actual v211 run rebuilds `fd4f6304a79182e6db979aa1ee8eb7e7cc7d311b`
in 34,000 ms. Stages 2/3 are 7,376,896 bytes with SHA-256
`a89ea92ea3ba342aec66cfa592bd3935bde3380aee57a57184ee488dc1937d64`.
Its source/seed identities and owned-checkout cleanup pass. The outer measurement
uses the explicitly named historical controller profile; this does not relax
ordinary compiler/qualification guards.

`tool flow-fallback` retains the historical v1 transition recipe. Its actual
v213 run fails when that old compiler exits 70 rebuilding today's source;
this failed record is preserved. The new v2 request has exactly `schema`,
`root`, `compiler`, `output`. It tests today's actual fallback path using the
same compiler with explicit `OPENC_FLOW_THREADS=off` and normal threaded launch,
requires identical images and both execution results, and restores the tool
process's prior environment. It does not claim to reproduce the old bootstrap.
The v2 implementation still requires actual end-to-end verification.

`tool request REQUEST.json` dispatches only these known native request families
and reuses each operation's strict validator. It is a JSON custom-shell entry
for CI, not an interpreter or extracted tool payload.

Caller migration, other benchmark/release ports and final all-gate qualification
remain open. Component results are not milestone closure.
