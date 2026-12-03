# SH-28 final qualification

Status: candidate qualification is tracked per revision by the
`OpenC SH-28 complete final-source matrix` workflow
(`.github/workflows/openc-sh28.yml`) and its independent-pair artifact. This
document does not assert that a particular revision passed. Release publication
is a separate owner-authorized action.
The candidate product version is `1.1.0`; OpenC Core remains at its existing 1.0
authority. Historical SH-27 release evidence does not qualify SH-28.

The final runner is `compiler/selfhost/verify_sh28_final.py`. It accepts exactly
one compiler, its SHA-256, a frozen source inventory and fingerprint, and the
strict twenty-generation report for that same binary. It does not choose an
earlier executable, rebuild a different evaluator, or fall back from file builds
to project builds. Generated test harnesses are supplementary; actual eval,
script, worker, copied-alone GUI/TUI/plain REPL gates use the shipping executable.

Before freeze, finish canonical module registration in `openc.project.json` and
refresh structural source records:

```powershell
python compiler/selfhost/register_sh28_sources.py
python compiler/selfhost/verify_sh28_source_inventory.py --require-plan
python compiler/selfhost/sh28_generate_content.py --check
```

The registration command preserves existing contract and native source-release
plan members, adds SH-28 compiler, verifier, fixture and documentation inputs,
explicitly includes the historical filenames `test_frontend_publication.py`
and `test_coff_hash_fallback.py`, and refreshes inventory hashes. It deliberately
does not edit the compiler project. Run it after all source edits, before the
freeze; do not regenerate
authored inputs midway through qualification.
It does not normalize line endings. Normalize intended authored text to its
Git attribute form before regenerating content, registering inventories and
freezing raw input bytes.

Use the real Python installation if the Windows Store alias is broken. Local
evidence belongs below ignored `OpenC-1.0/build-output/z28/`, with a new directory
for each attempt. From the repository root:

```powershell
python OpenC-1.0/compiler/selfhost/verify_sh28_final.py --freeze-source --output OpenC-1.0/build-output/z28/final-freeze-01
# Freeze source now; then perform the single authorized final shipping build.
python OpenC-1.0/compiler/selfhost/bootstrap_sh28.py --generations 20 --output OpenC-1.0/build-output/z28/final-build-01
$freeze = Get-Content OpenC-1.0/build-output/z28/final-freeze-01/source-freeze.json -Raw | ConvertFrom-Json
$compiler = (Resolve-Path OpenC-1.0/build-output/z28/final-build-01/candidate/stage20/openc.exe).Path
$digest = (Get-FileHash -LiteralPath $compiler -Algorithm SHA256).Hash.ToLowerInvariant()
python OpenC-1.0/compiler/selfhost/verify_sh28_final.py --compiler $compiler --sha256 $digest --source-freeze OpenC-1.0/build-output/z28/final-freeze-01/source-freeze.json --source-fingerprint $freeze.fingerprint --bootstrap-report OpenC-1.0/build-output/z28/final-build-01/bootstrap-result.json --output OpenC-1.0/build-output/z28/final-matrix-01
```

On this shared Windows checkout the actual interpreter is
`C:/Users/windows10/AppData/Local/Python/pythoncore-3.15-64/python.exe`.
Use it explicitly (`& '.../python.exe' ...` in PowerShell). The external harness
requires `jsonschema==4.23.0` for semantic LSP and `Pillow` for screenshot checks.
Missing modules are runner prerequisites, not compiler failures; keep those
gates failed until installed and rerun. CI uses Python 3.13.5 for the external
harness, installs its pinned dependencies and
the exact Clang 20.1.8 installer (SHA-256
`3197846a2b19063687dd56e93e34cd941e3548d907f23a6131571321bdf9fe7b`)
from the [official LLVM release assets](https://github.com/llvm/llvm-project/releases/expanded_assets/llvmorg-20.1.8).
It verifies all four comparator versions before the source freeze. An absent
comparator never qualifies as a skipped performance gate.

For local checks, keep dependencies in the ignored workspace venv. From
`OpenC-1.0`, create it with the actual base interpreter:

```powershell
& 'C:/Users/windows10/AppData/Local/Python/pythoncore-3.15-64/python.exe' -m venv build-output/z28/harness-venv
& 'build-output/z28/harness-venv/Scripts/python.exe' -m pip install jsonschema==4.23.0 Pillow
& 'build-output/z28/harness-venv/Scripts/python.exe' compiler/selfhost/verify_sh28_final.py --list-gates --output build-output/z28/list-only
```

Run the final verifier with that venv interpreter so every Python child uses the
same local dependencies. Global and user Python installations remain untouched.

This checkout also has `jsonschema==4.23.0` and its dependencies installed in
the ignored workspace target `OpenC-1.0/build-output/z28/harness-python-deps`.
When using the base interpreter, set this before launching the final verifier
so all verifier children inherit the same target:

```powershell
$env:PYTHONPATH=(Resolve-Path OpenC-1.0/build-output/z28/harness-python-deps).Path
```

An integration owner may instead supply a completed `build_sh28.py` twenty-stage
report with its canonical source snapshot. The final runner checks snapshot
membership and bytes against the frozen checkout. Merely supplying a fingerprint
or a three-stage fixed point cannot satisfy the twenty-generation gate.

`--list-gates` lists all checks without executing. `--only NAME` is for diagnosis;
even a passing subset returns a non-success result and cannot qualify a release.
All commands, timings, hard guard observations, raw streams and report hashes
are retained. Failures do not silently skip independent later gates. Source or
compiler mutation aborts the run and invalidates the source freeze.

Before final freeze, `--diagnostic-current --compiler C --sha256 HASH
--bootstrap-report THREE_STAGE_REPORT --output FRESH_DIR` can run the entire
current matrix on a supplied passing candidate. It records that candidate's
actual frozen build snapshot and the verifier checkout separately. Source edits
during this diagnostic run are recorded; compiler mutation still fails. Its
report is never eligible for final qualification, even if every gate passes.
It does not replace the required twenty-generation frozen-source run.
Every diagnostic-current report has `partial: true`, including an all-gates
diagnostic run. Historical binary/source-map probes can reject a candidate built
from an older snapshot while the authored checkout changes; retain the mismatch
as diagnostic evidence and rerun on the final matching source/binary pair.

The SH9 CLI, SH10 project, SH11 LSP and SH12 semantic-LSP verifiers take evidence
directories as `--output`; their reports are respectively
`sh9-cli-verification.json`, `sh10-project-workflow-verification.json`,
`sh11-lsp-verification.json` and `sh12-semantic-lsp-verification.json` inside those
directories. SH15 through SH19 take report file paths. The matrix preserves
these distinct contracts, rejects preexisting reports before executing a gate,
and rejects directories or non-object JSON where a report is expected.

SH16 uses `--current-runtime` to require the exact thirty runtime imports,
including `CreateDirectoryW` and `SetFilePointerEx`. Its four DIR64 relocations
must target all three absolute TLS fields and the expected data pointer; moving
the TLS directory cannot invalidate those semantic checks. SH19 also uses
`--current-runtime`: the scalar fixture positively executes all five authored
functions, and every one of its nine unwind entries (four runtime, five authored)
must have ordered, nonoverlapping code ranges and valid bounded unwind metadata.
SH18 uses `--native-only`, retaining the complete twelve-module behavioral probe,
UTF-8/file/cleanup assertions and authored API/provider checks, while demanding a
native timing record and a CRT-free image instead of generated C/TinyCC.

The worker fault-injection gate takes `--source-project` from the exact bootstrap
snapshot, never an unrelated changing checkout. It distinguishes the three-entry
historical runtime from SH28's fourth shared-console entry at the offset declared
by that immutable snapshot (`.text+256` or the later `.text+512` layout), then
requires the exact work-creation site counts before patching owned binary copies.
All twenty-eight fault cases and their valid/invalid control comparisons remain
mandatory. Access violations and publication timeouts after valid patch-site
joins are product failures, not permission to skip fault injection.

The integer-boundaries oracle and statement-handoff probe also receive the
exact candidate snapshot through `--source-project`. SH28 uses the explicit
`--current-cleanup` integer mode: native scope cleanup must execute successfully,
while the remaining noncompact fallback controls still require byte equality.
The SH27 default retains its historical target-fault expectation. The handoff
`--current-contract` mode records its bounded cleanup-owner transformations and
replaces the retired `ir_function_has_single_byte_allocation` fact probe with
independent one/two-byte allocations across functions and content checks. All
live adjacency, parent-selection, COFF ownership, identity and bounded-reader
oracles remain mandatory. The authored historical probe stays unchanged.

The full-compiler object-cache, late-read retry, mapped-file and optional hash
fault probes, frontend publication gate and compiler cache-performance fixture
also accept `--source-project`. The matrix propagates the same candidate
snapshot to each. Their copied compiler
projects contain only declared snapshot inputs, with per-file hashes and source
project identity retained in `source_project` provenance. Fault-injection edits
affect only those owned copies. Reading current canonical compiler sources
while testing an older candidate cannot qualify these snapshot-scoped gates.

The frontend publication gate validates the selected `medium_audit` fixture's
schema, inputs, edit markers and output contract independently of unrelated
compiler-version edits in the representative suite. It checks publication under
a locked frontend cache, recovery after unlocking, reordered source ownership,
and a failed PE link with prepared frontend state. Failed publication must
preserve the existing cache and unrelated temporary files; subsequent builds
must recover the expected output and cache behavior. These are required
qualification checks, not a claim that the current candidate has passed them.

Separate `switch` and `initialization` gates require all Native/VM control-flow
and structured-initialization fixtures to pass. `native-cleanup` and
`native-cleanup-coff` independently require all cleanup cases through direct
native emission and module-COFF linking. Passing either mode cannot substitute
for the other.

The matrix covers 278 native fixtures; worker framing/lifetimes/resources;
the complete 144-case same-binary evaluator/session suite;
complete Core differential fixtures and meaningful full-program supplements;
six-module Hosted public API parity; native out forwarding, payload/slice
semantics, public output ABI and resource field rules; embedded bundle decoding,
content cache concurrency, PE/COFF data relocations and shared console helpers;
copied-alone content/templates and generated programs; editor/VT model, owned
host processes, both integrated interfaces and plain REPL/codepage handling;
direct script/CLI/session/export scenarios; x64 ABI, PE runtime, WinMD/friendly
Windows/native scalar regressions; CLI/project/LSP regressions; SH-27 argument,
array, integer, indexed-binding, handoff, worker, object-cache, file-hash and
COFF-corruption gates; protected native performance; deterministic packages.

Bootstrap native builds keep the 256 MiB private and 64 MiB working-set ceilings.
The complete EXE is limited to 12,582,912 bytes; 10,485,760 bytes remains the target.
Worker resource checks use a 128 MiB pre-resume Job. Process-tree/UI checks use
the separately stated 512 MiB tree limit. Harness Job measurements include test
machinery and do not subtract overhead. UI latency, cancellation, idle memory,
long-run stability and all promised interaction coverage must have positive
evidence; running a subset of UI features is not their qualification.
The concurrent cache-writer verifier has a separate bounded aggregate allowance:
256 MiB for verifier machinery plus two independently guarded 256 MiB compiler
Jobs (768 MiB total). Its own working-set ceiling remains 64 MiB, and every
compiler child retains the original 256/64 MiB guard. The fan-out is shared
between the test and outer budget; an aggregate 256 MiB limit cannot represent
two simultaneously valid compiler Jobs.

The full UI gate invokes `verify_sh28_workbench_ci.py --gui`; the independent
headless lane omits `--gui` and cannot stand in for the native window tests.
The full wrapper must retain all four suites: shared model, owned hosts,
diagnostics and copied-alone GUI/TUI/plain REPL integration.
The `ui-ci.json` full result also needs a `product_qualification` object with
`frozen_budgets: true`, measured `observations` for `idle_parent_private_bytes`,
`process_tree_peak_private_bytes`, `input_response_p95_ms` and
`cancellation_ack_p95_ms`; `generated_program_bytes` and
`generated_program_limits` for `console`, `script_export` and `graphical`;
and positive `vt_declared_features_covered` and
`long_session_stability_verified` evidence. Missing measurements fail explicitly.
These fields must summarize actual retained observations and budgets frozen
before the final build; they must never be filled with assumed values.
`verify_sh28_workbench_qualification.py` owns the explicit numerical contract.
The generated console, native-wrapped session-export and graphical PE limits
are 262,144 bytes each. These limits were established before final source freeze
and measurement; the historical prototype numeric budgets had not been recorded,
so this is an explicit contract correction rather than a claim of an earlier
freeze. The final consumer verifies the exact contract/hash and fixed limits;
report-provided larger bounds cannot grant a pass. Worker memory and maximum
warm-evaluation latency remain 128 MiB and 100 ms respectively.

`verify_sh28_native_performance.py --compiler C --output FRESH_DIR` runs 31
alternating pairs against the exact qualified SH-27 v1.0.1 compiler (an explicit
`--baseline` must match the same pin),
executes all generated programs, preserves the frozen production corpus memory limits and
requires compile medians within 1.05x baseline without a noise-floor waiver.
It also runs the complete twenty-sample pinned C/D comparison, the five-sample
function/file scaling comparisons, an eleven-pair compiler cache gate and a
31-pair medium cache gate. Missing comparison tools fail. The larger protected
and medium sample counts are fixed before the final source freeze to improve
precision for short builds; every observation is retained, and the five-percent
bounds remain unchanged. Earlier failed eleven-pair diagnostics remain failures
and cannot be substituted for either final clean matrix.
Within each protected pair, both compilers finish in the recorded alternating
order before either generated program executes. The correctness runs then
execute in that same order, with the original environment, working directory,
memory/output limits, timeouts and payload/output checks. Executable SHA256 is
checked before and after each run. Deferred observations remain
`passed=false, execution_pending=true` until completed and cannot qualify or
produce a valid ratio. This separates generated-program disk/allocation work
from the other compiler within the pair; it does not skip execution or claim
that interleaving explains every earlier failure. Historical observations stay
unchanged. Production/comparator callers retain immediate execution by default.
The frozen production corpus declares 512 MiB private/working-set ceilings for
both OpenC and comparator processes. These production limits are distinct from
256/64 MiB bootstrap and native workflow/cache limits; those guards are unchanged.
Earlier diagnostics incorrectly applied the self-bootstrap working-set ceiling
to production workloads, killing even the immutable SH27 baseline. Retain those
raw observations as invalid harness diagnostics, not SH27 regression evidence.
The corrected verifier records both contracts explicitly and uses the original
production/scaling corpus measurements without rewriting limits, inputs, ratios
or pair counts. Each genuine guard failure records compiler identity, command,
limit and byte overage; invalid samples still cannot produce passing ratios.
The corpus snapshots preserve the original bytes and hashes. Parallel comparator
lanes retain per-compiler limits; the outer Python process tree has no aggregate
memory cap that would combine independent 512 MiB allowances. Native workflow
and cache samples continue to enforce their own 256/64 MiB guards.
Each required cold-cache fixture must also pass SH28's strict median
candidate/direct ratio and paired median delta bounds within five percent,
using the complete required observations. The older benchmark's null-floor
allowance cannot qualify these cold-cache results. Missing, nonfinite or invalid
observations cannot establish passing performance evidence.
`--diagnostic-no-comparators` or fewer than 31 protected pairs is diagnostic only and
cannot pass qualification.
Ratios whose samples were killed by a resource guard are invalid throughput
evidence even if the numeric ratio is below 1.05. In particular, a baseline
working-set failure under the declared production contract remains a failed
gate; it does not justify altering that contract or substituting a baseline.

The qualified SH-27 baseline is 8,189,952 bytes, SHA-256
`7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5`.
`sh28_sh27_baseline.py` verifies the known local artifact, obtains only the
exact-size EXE member from the official v1.0.1 release ZIP, or builds untouched
230-unit source at `f8959e84728d1cd74576e98efaccdc1483ef4d8d` through three
guarded generations and demands that exact final hash. CI uses the verified
untouched-source rebuild method; the exact-hash download is an alternative.
The `.github/bootstrap/openc-stage0.exe` seed with SHA-256
`eadbef1f...191087` is SH-25, not this performance baseline. Earlier diagnostic
ratios against that seed are not SH-27 regression evidence.

The SH-28 bootstrap bridge independently starts from all 230 original pinned
SH-27 source units and applies five explicit, count-asserted transforms in two
files for stable owner arenas, immutable resolution compaction and the automatic
two-worker policy above 256 units. Its transform manifest records before/after
hashes. It reads no current backend override, new `IrContext` field or SH-28
runtime hook. `bootstrap_sh28.py` defaults to the full twenty-generation chain;
`--transition-only` runs only the three bridge stages and reports
`TRANSITION_PASS`, never final qualification. Only transition generation one
using the exact original legacy seed may use the 512/256 MiB exception; every
later native build keeps 256/64 MiB limits.

Offline copy-only content, script/CLI and UI gates are mandatory in the full
matrix. Their `--offline` mode creates an exact-program outbound block using
`sh28_offline.py` and the existing owned-rule helper. Evidence sits outside the
copy-only directory. The final verifier requires candidate hash equality,
asserted isolation, passing create/active-verify/remove observations and verified
cleanup after context exit. Diagnostic runs without `--offline` can exercise
behavior without administrator access, but cannot satisfy these matrix gates.
An AccessDenied result stays failed until an administrator runs the concrete
integration; profile or adapter settings are never changed by this machinery.

Core unknowns and API/diagnostic/fixture gaps remain explicit failures. A
`frontend-pass` observation on an uncalled declaration is insufficient without
its required full-program supplement. Publication,
two independent clean final-source jobs and owner sign-off are external release
conditions; the local runner never marks the milestone complete. CI runs the
same consolidated matrix in two clean Windows jobs on push or manual dispatch.
A third job runs `verify_sh28_final_pair.py` to reject a partial matrix, missing
gate, different compiler, different bundle or different frozen source identity.
Only a passing comparison of both complete jobs marks `milestone_complete` and
`code_qualification_complete` true. A single matrix reports its own outcome as
`matrix_qualification_passed` and cannot complete the independent-run requirement.
Code qualification does not require publishing a release. The paired result
keeps `publication_verified: false` until separately authorized publication and
download-back verification occur. An authorized candidate commit/push is the
necessary input to those clean CI jobs, not evidence that they already passed.

Package outputs are qualification candidates only. `verify_sh28_packages.py`
creates two source ZIPs and two ZIPs containing only `openc.exe`, reads every
member back, verifies canonical source-plan inclusion and authored hashes,
requires deterministic bytes, and records the complete EXE identity. It does
not publish or replace older release assets.
