# SH-39 native workflow controller

## Scheduling and publication

The [CI lane contract](ci-lanes.md) defines when this full controller runs.
Ordinary pushes and pull requests run the fast build/freshness/smoke lane, not
twenty generations and the entire matrix. Release candidates and explicit
manual full runs retain all twenty generations, all 87 required gates and the
12 MiB image limit. Publication consumes that run's immutable artifact; it does
not compile, refresh generated resources or substitute a later executable.

## CI output paths

The maintained GitHub workflow writes fresh outputs below repository-root
`.oc/`: `f` for the source freeze, `c` for freshness checks, `g` for an explicitly
requested component and `w` for the complete workflow. These short paths keep
nested compiler fixtures below Windows process/report path limits. The directory
is outside the frozen project and `.github` inputs; no source exclusion or gate
is relaxed. Artifact upload retains the same final image and bounded evidence.

## Bounded gate lifetimes

The full controller launches each executable gate in a fresh owned process of
the exact same OpenC image. There is no companion executable or extracted tool
implementation. The parent still owns the complete 87-gate matrix and twenty-
generation bootstrap admission; the three controller proof gates run in the
parent. Individual children cannot claim full qualification.

Each child gets a newly absent output directory, the current frozen source,
bootstrap report, exact compiler and source project. Its complete family runner
and existing evidence consumer execute before its component receipt is written.
The parent requires successful supervision and exit, exact image/gate/report
bindings, fresh receipt and family-report digests, and unchanged source/image/
bootstrap/profile bindings before and after the gate. Existing output cannot
be imported as a pass. Raw child supervision is retained separately in each
`NAME.execution.json`; full qualification still requires every matrix entry.

This gives temporary strings, parsed descriptors and allocator caches a suite-
lifetime boundary instead of accumulating them for the whole matrix. Both the
outer controller and each owned gate retain the existing orchestration profile:
256 MiB root private, 768 MiB Job aggregate, 64 MiB root working set, 5 ms
sampling. Inner compiler/test processes retain their original strict profiles.
No controller-specific working-set trimming or guard override is introduced.
Large native compilations independently reclaim freed heap caches and select a
56 MiB Windows resident-set policy. This does not reduce their committed/private
memory or waive the observed 64 MiB working-set check. The cache's 16 MiB source
eligibility ceiling is separate from the unchanged 8 MiB frontend-snapshot and
16 MiB object-bundle serialization limits. Cached symbol counts use authenticated
syntax bounds; publication precedes linker scratch allocations and consuming
linking releases object storage. The full qualification still measures actual
private, aggregate Job-private and resident peaks.

GitHub job envelopes are 45 minutes for a component plus native preflight and
360 minutes for the complete bootstrap/matrix workflow. The full qualification
orchestrator has a separately declared and enforced 18,000,000 ms (five-hour)
envelope, leaving time for bootstrap, freshness checks and evidence upload in
the job. Its profile records the actual bound and rejects another bound,
over-budget elapsed time, timeout or incomplete supervision. Contract vectors
cover zero, the former three-hour value, an above-budget declaration, the exact
elapsed boundary and a one-millisecond overrun. Individual compiler, test and
product deadlines and all memory limits remain unchanged.

q45 demonstrated why the enclosing limit is separate: all twenty generations
passed, then the three-hour watchdog terminated the still-running matrix after
75 required component receipts passed without a reported product-gate failure.
Its terminal workflow report is FAIL, not qualification. Those rows are never
imported into a later complete run. Historical certificates retain their limits.

q46 then exposed a separate admission mismatch before any matrix process
launched: the low-level supervisor still rejected timeouts over three hours.
Only root-only orchestration now admits five hours; ordinary/scoped compiler
supervision retains its original three-hour admission ceiling and all callers'
shorter deadlines. Both production capture and an actual echo-actor preflight
use the same full-matrix launch helper. Before bootstrap, the controller records
`controller-prerequisite.json`, requiring a real supervised child at the actual
declared bound, an ordinary three-hour-boundary child, and pre-launch rejection
of zero, ordinary-over-three-hour and orchestration-over-five-hour requests.
The existing capture suite now retains all nineteen checks plus this twentieth
check; the host/archive gate requires all 38 observations, not the former 37.

### Qualification prerequisites

Before bootstrap, native workflow checks compare reviewed asset/codec fixture
bytes with the controller's exact SHA-256 pins and require unique active
publication-injector targets. Missing, duplicate or stale targets fail before
twenty generations; the same contracts are required by compiler-runtime
qualification.

Git is an independent local object/revision reader for retained repository and
release tests. It is not a companion OpenC interpreter or first-party verifier.
The native workflow checks `git --version` before bootstrap and writes
`git-prerequisite.json`. On systems where elevation drops a user-specific PATH,
pass `--git-exe=ABSOLUTE-GIT.exe` to `tool workflow`. The process-local
`OPENC_GIT_EXE` selection is inherited by owned children and restored afterward;
ordinary release commands also honor that variable. Native calls enable
`core.longpaths=true` per command, never by changing global or user Git config.
Git remains unnecessary for ordinary compile/run/script/eval/editor use.
Windows environment backups retain raw UTF-16 (including the terminator);
Git command arguments are decoded to UTF-8 before quoting, while restores use
the original UTF-16 bytes and verify the resulting existence/value exactly.
The release workflow's `GITHUB_OUTPUT` preservation uses the same verified
restore instead of reinterpreting a raw Windows backup as UTF-8 text.

`tool qualification-controller-check` exercises the existing JSON/profile
contracts plus owned-receipt rejection controls. It is not qualification.

### Two-worker fast phase

The retained thirteen SH-38 fast gates run in two hidden, same-image worker
lanes. A fresh-file barrier proves that both lanes started before either runs
its gates. Both workers finish and their ordered, image/source-bound reports
are checked before the parent starts any serial gate. Native retention stays
after the retained serial workloads. Each lane still uses the guarded fresh
component process and receipt protocol described above; it does not import old
results or reduce any gate's limits. A lane crash, unexpected output, launch
failure or bounded phase timeout cancels its owned process tree and fails the
phase. Gate failures remain failures in the complete 87-row report.

`tool qualification-pair-check FRESH_DIRECTORY` exercises the actual pair
engine with two barrier actors, a joined-before-serial marker, failure
cancellation and timeout rejection. These actors are embedded in the same
executable, not built or extracted helpers. This check is a regression test,
not qualification. Full report consumers also require the fast-phase join
proof; a source-text ordering search is not accepted as that regression.

These commands are implemented in OpenC inside the executable. They do not
launch Python, PowerShell, batch files, Git, a C compiler, or an unpacked helper
payload. Repository files are inputs, not executable implementations of the
controller. Windows x64 is the supported target; this is not GUI qualification.

## Commands

Flags begin at argument 2, after `openc tool COMMAND`. Values may be relative;
the controller resolves them through the Windows path API. Duplicate flags,
unknown flags, mismatched seed/hash options, and existing evidence directories
are errors.

```text
openc tool qualify --root=ROOT --output=FRESH_DIRECTORY --inventory
openc tool qualify --root=ROOT --output=FRESH_DIRECTORY --gate=sh38-scripting --compiler=EXE
openc tool bootstrap --root=ROOT --output=FRESH_FREEZE_DIRECTORY --freeze-source
openc tool bootstrap --root=ROOT --output=FRESH_BOOTSTRAP_DIRECTORY --source-freeze=FREEZE.json
openc tool qualify --root=ROOT --output=FRESH_QUALIFICATION_DIRECTORY --compiler=STAGE20.exe --source-freeze=FREEZE.json --bootstrap-report=BOOTSTRAP.json --baseline=TRUSTED_SH27.exe
openc tool workflow --root=ROOT --output=FRESH_WORKFLOW_DIRECTORY --source-freeze=FREEZE.json --baseline=TRUSTED_SH27.exe
openc tool ci REQUEST-FILE
```

`--gate=NAME` runs one complete implemented retained gate without requiring a
twenty-generation certificate. Its `component.json` explicitly says
`qualification_claimed:false` and `partial:true`: a component PASS is **not** a
full-matrix PASS. Inner gate reports retain their complete observation inventory.
Unknown or unported gates fail instead of executing their historical scripts.

`--inventory` only writes the port inventory. It neither executes gates nor
issues a qualification certificate. A normal workflow runs bootstrap and then
qualification directly through the OpenC implementations, not through the old
SH-25 daily/full workflow or its five-test/GUI-era assumptions.

## Declarative CI requests

`openc tool ci REQUEST-FILE` reads at most 64 KiB of UTF-8 JSON. The required
fields are `schema`, `operation`, `root`, and `output`. Optional fields are
`source_freeze`, `seed`, `seed_sha256`, `compiler`, `compiler_sha256`, and `baseline`.
All values must be strings. Unknown/duplicate fields, escaped field-name aliases,
NUL/invalid paths, invalid hashes, unused seed/compiler fields, and unsupported
operations are rejected before creating an output directory. Relative paths use
the process working directory, matching the ordinary CLI flags.

```json
{
  "schema": "openc.sh39.ci_request.v1",
  "operation": "freeze",
  "root": ".",
  "output": "build-output/z28/sh39/ci/freeze"
}
```

The supported operations are:

- `freeze`: directly create an exclusive native source freeze.
- `workflow`: require `source_freeze` and the explicitly named `baseline`; run the native twenty-stage controller and
  dispatch complete qualification through the actual stage-20 executable.
- `referencecheck`: run the selected executable's **full** native reference
  pipeline check, never a catalog-only shortcut.
- `assetscheck`, `resourcescheck`, `registrationcheck`: run that executable's
  native `tool assets`, `tool resources`, and `tool register` check modes.

Readonly checks may name `compiler` and an optional expected `compiler_sha256`.
Workflow seed overrides require both `seed` and `seed_sha256`; `compiler` is not
an ignored alias for the seed. A freeze request may pin both `compiler` and
`compiler_sha256`; the selected bytes must equal the running controller, not an
unused alternate compiler. It rejects source-freeze, seed and baseline inputs.
Other readonly operations reject baseline/seed fields. `ci.json` records actual controller/compiler/request
hashes, separated output files, QPC and guard results. Only a genuinely successful
complete workflow can set `qualification_claimed:true`. Successful freeze or
freshness operations do not assert that missing qualification ports have passed.
`captured_operation` is `null` when the CI operation does not launch a child
(including direct freeze/workflow orchestration). A launched child's unobserved
exit is `null`, never an invented zero; observed Win32 exits preserve signed i32
values. Decoded request strings and normalized paths remain owned until the
operation finishes and are released on both accepted and rejected request paths.

A GitHub custom shell can pass the run-step JSON file directly to this entry
point. There is no PowerShell/batch workflow body to interpret. A development CI
seed at `.github/bootstrap/openc-sh39-bootstrap.exe` is an explicitly selected trusted input
only after qualification; it is not embedded into the product or required beside
a delivered executable.

For the hosted runner checkout, the custom shell command is:

```yaml
shell: '${{ github.workspace }}/.github/bootstrap/openc-sh39-bootstrap.exe tool ci "{0}"'
```

The run-step body is the declarative JSON request, not shell commands. Native
CLI contract tests verify request-file handling; they are not evidence that a
GitHub-hosted run or all six operation implementations have qualified.
The runner splits the custom shell at its first space; executable-path quotes
are not parsed. The executable token must therefore be an unquoted, space-free
runner path. The surrounding YAML single quotes are not part of that token.
Ordinary UTF-8 request files without a BOM are supported; no BOM is required.

## Source freeze and bootstrap

Coordinate the freeze after all source/resource producers have stopped editing.
Put evidence under `build-output` or outside the source root. The freeze scans
raw checkout files without Git, rejects reparse-point inputs, sorts the paths,
hashes the bytes with SHA-256, and requires two equal inventories before writing
the exclusive freeze file. It is an SH-39 inventory, not a purported recreation
of the historical Git-derived SH-28 inventory.

When the adjacent repository contains `.github/workflows/openc-sh39.yml`, the
freeze also includes that workflow and non-binary files under `.github/bootstrap`.
`input_roots` records normalized project and repository-CI roots; each file names
its root explicitly. Reparse-point CI inputs are rejected. Historical/development
executables are excluded from source inventory and instead bound as typed seed,
controller and baseline hashes. A copied source tree without repository CI inputs
still supports normal native bootstrap; Git is not needed to discover provenance.

Full qualification/workflow requires an explicitly named `--baseline=EXE` for
native retention. Only the `native-retention` component requires that comparator;
other component gates do not. No developer-tree baseline path is a default.
The separately supplied, hash-validated historical comparison executable is a
qualification input, not a companion delivery or ordinary build dependency.
The CI JSON `baseline` field is required only for `workflow`, normalized like
other paths, and admitted against the pinned historical SHA-256 before bootstrap.

Explicit generated-output exclusions are `.git`, `build-output`, `.dub`, Python
cache directories, `build/generated`, program build directories, compiler/linker
products (`exe`, `dll`, `pdb`, `lib`, `obj`, `exp`), Python bytecode, and the three
named generated `build` report/driver files. Compiler binaries are separately
hashed as lineage inputs. Source, fixtures, SDK inputs, resources, documentation,
and historical verifier sources remain in the inventory.

The **default seed is the running executable**, whose real hash is recorded.
It does not depend on an old executable in a developer's `build-output` tree.
Copying the new executable beside a source checkout is sufficient for the normal
native bootstrap operation. No old compiler is packed into the product.

An explicitly selected trusted seed requires both `--seed=EXE` and
`--seed-sha256=SHA256`. For example, the separately retained SH-38 stage-20 seed
has SHA-256 `96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7`.
That identity is historical provenance only when that input is actually supplied;
it is not a runtime dependency. The old pinned SH-27/Git bridge is not rerun or
certified by this native self-bootstrap command.

Bootstrap copies exactly the canonical project's declared source membership and
Windows manifest into an owned snapshot. It does not silently discover extra
compiler sources, discard resource blobs, or use a reduced compiler-core image
as a product stage. Its private compiler project retains the six builtin
providers; no new SDK module is imported into the compiler implementation.
The generated manifest uses relative `snapshot/compiler/selfhost/...` entries
for sources and its Windows manifest, resolved from the generated manifest's
directory. Copies and hash comparisons use absolute paths. This avoids repeating
long checkout paths for every unit; runtime/SDK locations remain explicit.

There is no generation-count override: exactly 20 native, uncached generations
must succeed. Every stage records input/output hashes, the real native build
record, the executable bytes, the command, and resource observations. Generations
2 through 20 must all have the same complete-file SHA-256. Current source,
snapshot membership/bytes, the input compiler, and the final compiler are checked
again rather than trusting old report rows. Qualification reopens all twenty
stage executables and independently checks the sequence and bindings.

The new size policy reports the actual bytes, 12 MiB goal, exact target deviation,
and 20 MiB architecture-revision warning for each bootstrap stage and candidate.
20 MiB is not the new target. Merely exceeding the goal does not prevent a
functional component run. Historical SH-38 certificates keep their original
identities and limits; this controller does not rewrite them.
Retained verifier image-inspection budgets are separate from that policy;
out-forward admits at most 32 MiB for inspection and still reports the actual
12 MiB goal/deviation and 20 MiB warning.

## Resource supervision

Bootstrap calls `cli_process_run_measured` directly. Its native backend creates
the child suspended, sets 256 MiB process/Job private limits, assigns the child to
the Job, then resumes it. It supervises the existing 64 MiB working-set budget,
4 MiB capture budget, and 900-second stage deadline. Failed supervision or absent
bootstrap measurements is failure. A portable fallback with zero measurements
cannot produce a passing bootstrap. The report names this implementation contract
but does not invent an unavailable measured peak-Job-private counter.

The stage-20 `tool qualify` child uses the distinct typed orchestration capture:
a hard 768 MiB aggregate Job is assigned before resume, while the qualifier root's
256 MiB private and 64 MiB working-set limits are sampled at 5 ms. This profile
does not set an inherited per-process Job cap. Inner compiler captures retain
their own hard 256 MiB process/Job limits and sampled 64 MiB working-set limits;
retention retains its separately frozen 512/512 profile. Workflow evidence records
the actual native root-only flag and sampled/hard enforcement modes, not a hard
root-limit claim or a compiler-cap waiver.

Native retention uses the unchanged frozen CORPUS profile: 512 MiB private/Job
and 512 MiB working set for both the named historical baseline and candidate.
Its validator requires those exact limits in every compile/execution capture
and in both effective/original top-level fields, and bounds all measured peaks
to that profile. Every retention compile and execution capture must also record
the frozen CORPUS sampling interval of 10 ms (0.01 seconds); missing or 5 ms
observations cannot qualify. This is not a historical-certificate rewrite or a
flag waiver.
Bootstrap, ordinary qualification callbacks, and the default capture entry retain
their 256 MiB private/Job and 64 MiB working-set guards.

The required shared-capture contract has nineteen observations, including
invalid-budget range rejections before launch, an 80 MiB actor accepted under
the explicit frozen 512/512 corpus profile, and that actor rejected by a following
default 256/64 capture. Only retention selects the typed corpus profile; no CLI
budget-relaxation switch is exposed. CI observations record the actual selected
limits and require the unchanged default profile for ordinary check children.
The shared capture default sampling interval remains 5 ms, including those CI
children; selecting the retention interval does not change later defaults.
Additional scoped-budget range and real root-versus-descendant orchestration
tests distinguish the sampled qualifier root from independently limited children.

The scripting gate uses the shared `sh39_process_capture` for separated stdout,
stderr, stdin bytes and cwd, with the same 256/64 MiB compiler limits. PATH is
restricted to System32 and `OPENC_HOME`/`OPENC_ROOT` are removed for the child;
the caller's environment is restored. The prompt fixtures additionally use a
private Win64 prompt-gated adapter because the synchronous stdin-file capture
interface cannot prove that the prompt was visible before input was supplied.
That adapter also assigns a limited Job before resuming the child, supervises
working set/output/deadline, and records real QPC ticks/frequency. No input is
provided until the expected prompt has been observed. Native-route observations
also reject newly leaked `openc-sh28-*` temporary entries.

## Complete matrix and independent oracles

`sh39_qualification_matrix.p` contains the exact 73 retained SH-38 gate names in
canonical order, including strict `native-retention`, plus fourteen required
SH-39 groups (87 total). The new groups are the three bootstrap/qualification/
workflow controller groups and:

- `sh39-ownership-regressions` (all 45 regressions).
- `sh39-sdk-collections-json-hash` (success and negative API fixtures).
- `sh39-filesystem` (all eight new fixtures).
- `sh39-host-archive` (public APIs and guarded-process observations).
- `sh39-assets-codec` (40 asset observations and 12 codec checks).
- `sh39-generator-freshness` (all maintained generation phases).
- `sh39-source-registration` (canonical/generated/SDK membership and coverage).
- `sh39-dependency-closure` (first-party versus optional/independent dependencies).
- `sh39-foreign-runtime-unavailable` (fresh copy plus source, no hidden payload).
- `sh39-ci-controller` (strict request contract and actual native operations).
- `sh39-compiler-runtime` (all six parent compiler-runtime cases, twelve
  live-graph observations, four mandatory compiler-memory contracts, and three
  actual serial/parallel ordered diagnostic replay observations).

Every required row is emitted, including unintegrated new groups. Missing prerequisites, missing ports,
failed observations, changed inputs, duplicate inventories, and incomplete
matrices cannot produce a full PASS. Existing reports are never imported as new
execution evidence. GUI/workbench gates remain explicitly excluded, not passed.

Native conformance validates 278 distinct passing observations. PE/COFF and
COM/WinRT validate their exact 40/33 semantic check IDs, not just a report's
top-level PASS string. The scripting port executes the existing fixture JSON:
150 eval/script/native-script/Core rows, eight persistent sessions, nine native
routes, two independent 35-vector Core float-provider PE/COFF rows, and four HTTP
status-rejection rows, in the original 173-row order. It retains failure cleanup,
effects, override provenance, source diagnostics, Unicode argv/cwd/streams,
standalone execution, artifact preservation, forged tooling-map rejection, and
prompt-before-input assertions. The 35 IEEE input/expected-output vectors are
explicit golden constants, not values obtained from OpenC's own formatter.

The inventory distinguishes **unported first-party orchestration** from genuine
independent comparison components. It does not label the remaining legacy Python
verifiers independent. The frozen network driver binding identifies only the
independent HTTP/TLS/socket traffic comparison component of a mixed historical
script. The whole script is explicitly not allowlisted as a production verifier.
Such a separately requested frozen cross-check cannot replace the first-party
network harness, resolved machine profile, or any retained gate.

Git archaeology, legacy seed reconstruction, and comparison C toolchains are
separate explicitly requested operations, not ordinary build dependencies. Where
a first-party port has not been integrated, the matrix reports
`UNSUPPORTED_PORT`, preserving its name and obligations. This document and a
successful component test do not assert that all retained gates or a final
twenty-generation qualification have passed.
An integrated component runner awaiting its full port test instead reports
`UNVERIFIED_PORT`. The name-first content adapter, compiler-first filesystem,
library and semantic adapters, and family-5 native semantics/output adapter are
distinct. The latter requires all 45/14 cases completed and passed, with unchanged
source/compiler bindings; source presence alone does not enable full availability.

## Focused fixtures

## Developer Producer Snapshots

`openc tool snapshot --root=ROOT --output=FRESH-DIRECTORY` publishes a
`component_snapshot.v2` report, compact relative-path compiler project, copied
compiler units/Windows manifest, copied-file hash ledger and matching before/after
declared-input ledgers. Only this developer command narrows its scope to the
canonical compiler project, every declared source, Windows manifest and explicit
runtime/SDK configuration bindings. Unrelated workspace documents are not producer
inputs. The full qualification source freeze remains the unchanged global ledger.
Existing output paths, unsafe parents and source-tree destinations outside
`build-output` are rejected. This command neither builds a compiler nor qualifies
one; the explicit original runtime/SDK directories are not copied.

Snapshot-dependent cache/core component gates require `--source-project=PROJECT`
with this verified ledger, then perform one freshly guarded uncached reproduction
and require exact candidate byte identity before executing the gate. Alternatively
they can derive the producer from a validated bootstrap report and source freeze.
Full qualification always derives it from its validated twenty-generation proof;
it never guesses the changing canonical project. The one-generation component
input proof does not replace the required twenty-generation lineage.

Registered adapters are cache13, core14, migration15, dependency16, assets17 and
SH37 programs18. Their availability remains component-only until complete current
cohort validation; fresh native reports, exact complete inventories and applicable
source/artifact/measurement checks are required. Compilation-only registration of
the held reference freshness/registration units does not enable those groups.

## Focused Fixtures

`tests/sh39/workflow/controller_contract.p` checks JSON rejection, duplicate and
nested status handling, overflow, path/digest admission, mutable-buffer path
joining, exact gate inventory, malformed bootstrap proof rejection, and missing
semantic audit/conformance rows. `tests/sh39/workflow/scripting_gate.p` is a native
test entry for a full 173-row component run. `out_forward_gate.p` executes the
complete 13-case retained port. `freeze_roundtrip.p` actually creates and checks
a freeze/snapshot, changes source and copied bytes, and verifies rejection.
`ci_contract.p` checks nine accepted request shapes, 43 real CLI rejection cases,
and an actual native freeze with a non-qualification CI result. None invokes Python.
It also checks unlaunched/unobserved exit metadata, signed exit boundaries, and
the absence of invented measurements for the direct freeze operation.

`evaluator_gate.p` executes the full retained evaluator inventory: four basic
expressions, persistent failed-cell behavior, 92 native/VM differential vectors,
45 lifecycle cases, piped type/variable inspection, and executable immutability
(144 observations). Native programs use every registered source of the six
original public providers. Both native and VM execution use the supplied image;
the 44 authored expected outputs and eight checked-failure vectors are retained.
The legacy source hashes bind the converted literal inventory, not an external
Python invocation or an independent-oracle claim. All callbacks retain separate
streams, measured guards, original 300-second limits, and the 1200-second suite
deadline. An incomplete inventory cannot pass.

The semantic-LSP implementation retains all 23 original checks and executes both
opposite document-open orders. It builds the requests from the frozen JSON
fixture, compares the semantic transcripts, and validates the complete pinned
transcript-schema shape in OpenC. It does not invoke a JSON Schema runtime.
These evaluator and semantic-LSP units still require candidate component runs
before full-matrix availability can be enabled; parser or CHECK success is not
qualification evidence.
