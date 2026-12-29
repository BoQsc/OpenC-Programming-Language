# SH-39 filesystem and foreign-runtime migration gates

The current workflow boundary is now documented in
`maintained-tool-review.md` and `deferred-research.md`. Their explicit, pinned
current resolutions supersede older migration checkpoints in this document,
without rewriting any historical certificate or claiming GUI re-certification.

## Native gate requests and complete CI input binding

`tool ci REQUEST-FILE` now also accepts `operation: "gate"`. Requests must name
a supported component `gate`, a `source_freeze`, an explicit `compiler` and its
`compiler_sha256`, plus the usual `root` and fresh `output`. `source_project` is
required for source-sensitive gates, including SH-38 data allocator/cache probes.
`baseline` is required only by the retention and CI-controller gates. Unknown
gates, missing bindings, duplicate fields, foreign commands and budget override
fields fail closed. The three whole-workflow proof gates cannot be promoted
through this component route.

The child runs the embedded `tool qualify --gate=...`; no interpreter, extracted
tool implementation or shell wrapper is invoked. Guarded execution retains
256 MiB private/Job, 64 MiB working set, 5 ms sampling and bounded separate
streams. A component CI receipt always has `qualification_claimed=false`.
Only a successful complete `workflow` request may claim full qualification.

The v51 image passes the original 52 parser contracts and 20 added gate-request
contracts. Actual freeze and runtime-gate requests pass; an all-zero wrong
compiler digest produces a failure receipt with no captured child. Source
freezes now include **all non-binary adjacent `.github` files**, not just
`openc-sh39.yml`: every workflow, local action, helper script and publication
input is bound. Owned-fixture tests detect their changes and workflow deletion.
These local checks do not register a hosted seed or finish caller migration.

## Maintained CI caller migration (2026-12-12)

The later source-COFF identity workflow also now supplies a strict native JSON
request to `tool partition-pairs-ci`. Its original historical seed, baseline,
pair count, comparison criteria and resource policies are retained. The complete
orchestration is embedded; no old script executes. This brings maintained
caller-source migrations to six files, not complete dependency closure or a
hosted qualification pass. See [partition CI](partition-benchmark.md).

Later integration replaces the complete SH37/SH38 workflow bodies with the
reusable native full-qualification job, and the documentation workflow with its
native preflight lane. The paired revision workflow also now supplies a strict
JSON request to `tool benchmark-revision-ci`, retaining its original measurement
profile, inputs and gain requirement. The command implementations are embedded;
no old script is spawned. The cache-portfolio workflow now uses its embedded
strict JSON transport and retains its original source-cut, baseline, pair-count,
gain, timeout and resource policies. These are five migrated workflow files, not complete
dependency closure. Remaining production, release, legacy workbench and other
controllers still need their own complete replacements and caller migration.
Qualified hosted controller admission is still open; placeholders are not passes.

**Partial migration, not milestone closure.** All twenty current workflow files
were inspected. Three actual `refresh_reference.py --check` callers in
`openc-docs.yml`, `openc-sh37.yml` and `openc-sh38.yml` now call the reusable
`openc-sh39.yml` native freshness job. Their remaining legacy test and final
qualification jobs are independent and unchanged in authority; a failed native
preflight does not silently skip those tests. No workflow or original script
was archived just because its filename names an older milestone.

The reusable input `preflight_only: true` runs the freeze and all four readonly
checks, but deliberately does not run or claim qualification. Push, pull-request
and direct dispatch of `openc-sh39.yml` retain the complete workflow operation;
its default is not preflight-only. Evidence names distinguish these scopes.
The full lane has no path filter: every master/codex commit and pull request
can exercise the end-to-end controller, including changes to scripts/workflows
outside the canonical source directory. No dispatch input can weaken its scope.

`.github/workflows/openc-sh39.yml` now wires the maintained freshness preflight
to the existing embedded `tool ci REQUEST-FILE` controller. GitHub writes each
run body as UTF-8 JSON and passes that file to OpenC as the custom shell; the
body is not Python, PowerShell, batch, or a separately extracted implementation.
The source implementation inspected for this wiring is `sh39_ci.p`, with
dispatch in `sh39_tool.p`. This is a workflow-source migration, not an observed
hosted CI pass or qualification of a controller.
The custom shell is a **job-level default**: workflow per-step shell fields
do not accept the required workspace expression. The native run bodies remain
JSON and inherit that one executable/argument template.

The concrete caller mapping is:

| Existing maintained foreign caller | SH-39 native request / embedded command | Scope |
| --- | --- | --- |
| `openc-docs.yml`, `openc-sh37.yml`, `openc-sh38.yml`: `refresh_reference.py --check` producer stages | `referencecheck` / `tool reference --check --phase=all` | Full native reference producer/check pipeline, not catalog-only; not proof of legacy mutation-test parity |
| Same three callers: resource and icon producers inside `refresh_reference.py` | `assetscheck` / `tool assets --check`, then `resourcescheck` / `tool resources --check` | Native asset and embedded-bundle freshness; no Pillow or Python installation in the shared native job |
| `refresh_reference.py --check` followups: `register_sh29_sources.py --check`, `verify_sh28_source_inventory.py --require-plan` | `registrationcheck` / `tool register --check` | Native structural source inventory, not execution qualification |
| `openc-sh39.yml`: new native qualification lane | `freeze`, then `workflow` requests | Exactly twenty generations and actual stage-20 qualification; the old SH-37/38 final controllers are NOT replaced by this different certificate |
| `openc-docs.yml`: `check_reference_docs.py` | NOT replaced | Its wider page/navigation/heading and repository-README ordering assertions are not established by the reference producer; the original first-party check remains active |

The Python dependency installers also remain in the legacy jobs: the retained
mutation tests and old controllers still need their dependencies. Removing those
installers would not be a migration. No remaining first-party check is called
an independent oracle.

All four readonly requests run after the freeze, name the same explicitly
registered SHA-256-pinned controller/compiler, and pass the same `source_freeze`. The
native controller checks the freeze before/after each operation, enforces
256 MiB private/Job and 64 MiB working-set limits on check children, samples
every 5 ms, and bounds each captured stream to 4 MiB. Check children have a
900-second timeout. Nonzero exits remain failures; there is no failed-check skip,
`continue-on-error`, inventory-only fallback, or cached-report substitution.

Preflight success cannot replace the final `workflow` operation. It retains
the seed/hash pair, required separately hash-admitted historical SH-27
retention baseline, immutable source binding, twenty-stage lineage, and the
complete required matrix on the exact stage-20 image. Component-only runners
and unavailable full-matrix ports must still fail closed. No gate allowlist,
memory limit, size goal, or historical certificate is changed by this wiring.

Artifact selection now matches the native producers:
`workflow/bootstrap/stage20/openc.exe`, `workflow/bootstrap/bootstrap.json`, and
`workflow/qualification/` rather than the old `candidate/stage20` and `matrix`
layout. Uploads retain CI/preflight reports, bounded stdout/stderr, per-stage
build records, qualification JSON/text, and only the final compiler executable
for 14 days. The source admission receipt is also selected explicitly, with
hidden-file upload enabled only over the listed paths. They do not retain all
twenty images, input binaries, or the copied build trees.
Failure evidence is still uploaded with `always()`.

### Explicit CI input source registration

The nonexistent checkout-local controller pin
`90a9b97ff88c65ccbc5efa83236e16f539528a81b4432dad6609ebf706a9e690`
is no longer an executable-source assumption. The native job performs a second,
sparse, credential-free checkout of **this same repository** into
`.openc-sh39-inputs`, without changing the tested source checkout. Registration
is explicit maintainer-controlled repository configuration:

| Repository variable | Required registration |
| --- | --- |
| `OPENC_SH39_INPUTS_COMMIT` | Full immutable 40-hex commit containing the admitted inputs; never a moving branch/tag, pull-request expression, latest artifact, or local development path |
| `OPENC_SH39_CONTROLLER_SHA256` | Exact lowercase 64-hex digest of the qualified controller/seed bytes in that commit |

The registered commit must supply `.github/bootstrap/openc-sh39-bootstrap.exe`,
`.github/bootstrap/openc-sh27-baseline.exe` and
`.github/bootstrap/SH39_ADMISSION.json`. The receipt must identify the controller
digest/size, exact source and twenty-generation lineage, complete required
same-image qualification evidence, and separately admitted baseline identity.
The parent must inspect these bytes and evidence **before** registering them.
The workflow retains the receipt; the current native CI schema does not parse
it as an automatic admission certificate. Repository variables are a trusted
maintainer registration boundary, not untrusted dispatch inputs. The checkout
action accepts arbitrary refs, so immutable-ref review is a registration
obligation, not a purported native regex check.

Missing source registration selects the deliberately nonexistent
`UNREGISTERED-SH39-QUALIFIED-INPUTS` ref and fails checkout rather than falling
back to HEAD or the SH-25 seed. Missing/malformed digest registration fails
native request parsing. JSON hashes use `toJSON` rather than interpolating raw
strings. A valid but wrong digest fails native admission. The frozen baseline
digest remains
`7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5`.

**No qualified source commit or registration was available/created in this
task.** This implements source acquisition and its fail-closed missing-input
behavior, not admission of an unqualified development image. Self-reported
hashes cannot authenticate executable bytes before their first execution;
trust comes from the independently reviewed immutable source registration.
Provisioning the binaries/receipt and setting repository configuration remain
parent-owned, outside these workflow/document paths. No download of a guessed
release or artifact, remote dispatch, commit, push or publication was performed.

### Integration blockers for the parent

- Register the actual qualified controller, baseline and source receipt above;
  do not rename `openc-stage0.exe` or a development image into either role.
- The inspected source still distinguishes component implementations from
  final-matrix availability and includes unintegrated groups. This change
  cannot enable those gates or claim that all required groups pass. In
  particular, full reference checking is not a replacement for the authored
  SH-29/30 mutation tests, GUI-foundations tests, navigation-check parity, or
  SH-37/38 contract/program regressions. Only the three full freshness calls
  have moved; all other foreign callers in those workflows remain until
  equivalent native inventories/assertions are demonstrated. They
  remain first-party migration debt, not independent comparison oracles.
- `tool ci` now accepts the six original operations plus hash-pinned native
  `gate` requests described above. Dedicated benchmark and release-publication
  requests remain unimplemented. Do not fabricate
  operation names or use a custom shell that passes a request-file argument to
  a command that does not consume one. The benchmark portfolio/revision units
  also pin the active original workflow bytes. Their parent-owned policies must
  distinguish preserved historical authorities from migrated callers before
  those YAMLs can change; merely changing the expected hash loses provenance.
- The earlier single-workflow freeze gap is resolved by the complete `.github`
  ledger and native mutation tests described above. Call-site parity,
  qualification and immutable hosted-input admission are still required.
- Generated-output freshness, a global immutable source freeze, the full
  twenty-generation run, and the complete same-image matrix still need real
  execution. This edit does not produce a certificate or a new executable,
  so there is no new image size or size-goal pass to report. The unchanged
  goal is 12,582,912 bytes; 20,971,520 bytes is the redesign-warning threshold,
  not an alternate goal.
- Windows x64 process/Job APIs are operating-system dependencies. GitHub's
  checkout/upload actions are CI infrastructure, not embedded product tools.
  The separately supplied historical SH-27 executable is an explicitly named
  retention comparator. Old first-party Python verifiers are not relabeled
  as independent tools; no new foreign wrapper implementation was added.

### Actual local caller validation

The six workflow run bodies were extracted and rendered as JSON using the
development image's real hash (a test substitution, **not CI registration**).
Actual native `tool ci` operations ran through that image's embedded
`tool measure`, with hidden windows, 30-second deadlines, unchanged 256/64 MiB
guards, and bounded streams. Ten probes completed as expected:

- Real native freeze succeeds on a fresh minimal source tree, with
  `qualification_claimed=false` and no invented child capture.
- All four readonly requests dispatch their actual embedded tool commands and
  return failure on the deliberately incomplete input tree. These are negative
  dispatch/failure-propagation checks, not positive freshness results.
- Missing workflow baseline, a valid-but-wrong controller digest, and drifted
  frozen source fail before a child operation. Every receipt declines qualification.
- Empty digest registration and an unknown operation return usage status 64
  without creating operation-output directories.

Image: `resume-integrated.exe`, SHA-256
`dea9f5025acc8564c2020c096a5944448b6999e1abbc10555d637f45e5437b03`,
17,973,248 bytes, **5,390,336 above the 12 MiB goal**, below the 20 MiB warning.
Its hash is unchanged after these probes. Evidence:
`%TEMP%/openc-sh39-ci-callers-4746427e1eb1446e9712d4d1ad5804c1/`;
the initial ten-probe evidence occupies 30,977 bytes. No new compiler was built.
No hosted run, successful full-tree freshness, twenty-generation bootstrap or
full-matrix pass is claimed. Earlier component observations below retain their
original identities/limits and are not promoted to evidence for this workflow.

The independent infrastructure validator **actionlint 1.7.12** checks all twenty
workflows successfully (exit 0, no diagnostics), including reusable inputs,
custom-shell context placement, triggers and artifact-action inputs. This is
not a relabelled first-party OpenC verifier. Its optional ShellCheck/pyflakes
subprocesses were disabled; it is not installed into the product or CI runtime.
The official Windows amd64 release ZIP was checked against SHA-256
`6e7241b51e6817ea6a047693d8e6fed13b31819c9a0dd6c5a726e1592d22f6e9`
before execution. Source: [actionlint official release assets](https://github.com/rhysd/actionlint/releases/expanded_assets/v1.7.12).
The first lint caught the invalid per-step workspace expressions; moving the
shell into supported job defaults fixed the actual schema error, not merely
the linter output. Native measurement supervised the independent validator
with the unchanged 256/64 MiB limits.

The native dependency-closure component correctly remains FAIL: 310 scripts,
272 CONVERT, inventory integrity PASS, all twenty workflows scanned, nineteen
still with active foreign/shell lines, **267** lexical candidates. See the
current per-workflow census and parent integration handoff in `dependencies.md`.
No historical obligation may be retired without its complete replacement in
the 87-group matrix and actual exact-binary execution evidence.

## Ready filesystem group

Register only these completed sources for the first group:

- `compiler/selfhost/source/sh39_migration_gates_platform.p`
- `compiler/selfhost/source/sh39_migration_gates_filesystem.p`

Entry:

`unsafe bool sh39_migration_filesystem(text compiler, text root, text output, ref DBuffer report)`

Route the required name `sh39-filesystem` directly to this entry. The function
appends one complete JSON object, writes a fresh `output/report.json`, and
returns true only for all eight fixtures and all sixteen build/run observations.
It is a component runner, not overall qualification or a substitution for the
retained SH-37/38 filesystem gates.

The immutable authored inventory is
`tests/sh39/migration/filesystem.author.golden.json`, SHA-256
`f3bc3422dd6641b8d53f1e92e03a3e4c3ffd84d61530ff4b72e672563487ba65`.
It references every unchanged current fixture under `tests/sh39/filesystem/`:
`stream`, `text_path`, `lines`, `tree`, `glob`, `boundaries`, `reparse`, and
`generator`. No selection or smaller smoke subset exists.

Each fixture builds from its complete canonical bytes with the current six
disk modules. `system.file` must contain the preserved baseline source plus
all three stream/tree/walk sources; membership and all module-source hashes
come from the SDK registry and are checked before/after. The resulting program
runs in a fresh empty working directory. Exact authored stdout, empty stderr,
exit 0, positive guarded measurements, native backend metadata, unchanged
source bytes, and empty post-run working directories are required. No test
body, expected failure, whole-file cap, or SDK API is changed by this gate.

Reparse setup is native OpenC: a fresh NTFS mount-point junction is created
using `DeviceIoControl`, without PowerShell, batch, shell expansion, symlink
privileges, or a historical fixture directory. The fixture proves rejection of
link mutation/traversal, and independent checks confirm the external sentinel,
exact inside/outside inventories, and removal of the junction itself without
following its target. Unsupported reparse setup is a failure, never a skipped
case. The procedure is dynamically resolved through the existing Win32 bridge;
no new scalar external/catalog entry is needed.

Builds retain 30-second/256 MiB private/job/64 MiB working-set guards; programs
retain 10-second guards. The verifier image-read cap is separately 32 MiB.
The product goal remains 12 MiB, and 20 MiB remains a redesign warning, not a
replacement target. Reports explicitly set `overall_sh39_qualified=false`.

The schema is `openc.sh39.filesystem_migration.v1`. Admission requires the
bound full inventory. Success requires `cases_total=cases_passed=8`,
`observations=observations_completed=16`, `partial=false`, and
`source_and_compiler_unchanged=true`. Missing execution remains explicit in
all rows and valid partial checkpoints.

## Actual filesystem evidence

The isolated native controller compiles and executes the full inventory.
Artifacts: `%TEMP%/openc-sh39-migration-bf0509405b89465dba94417029a6eb8d/`.
The first current run uses `openc-symbol-bound.exe`, 14,371,840 bytes, SHA-256
`492649877924bf40ae6c5e08bc13672deb1024d5d8fd74cdacbbc8437e535ae4`:
`filesystem-symbol-bound/report.json` is PASS, all 8/16 observations complete,
`partial=false`, bindings unchanged. Its report SHA-256 is
`0c248bbde6930d8431d504b53c1d07125f20f826616e49eb5a9b62b051876ac0`.

The fresh ports4 run uses exactly
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes, from an immutable single-image copy. All eight fixtures and
sixteen observations pass, including native junction setup/cleanup, with
`partial=false` and unchanged bindings. Artifacts are under
`%TEMP%/openc-sh39-owned-ports4-0e682ac4ce8b44689420e6f2a7594e0e/sh39-filesystem/`.
This verifies the supplied compiler's full filesystem fixture set. Embedding
this new controller and its dispatcher is a separate parent-owned cohort step;
these private-controller reports do not falsely claim that ports4 already
contains the new migration entry.

## Full foreign-runtime runner

All eight units are definition-complete and native-compiled for component
registration under `compiler/selfhost/source/`:

- `sh39_migration_gates.p`
- `sh39_migration_gates_platform.p`
- `sh39_migration_gates_filesystem.p`
- `sh39_migration_gates_snapshot.p`
- `sh39_migration_gates_isolation.p`
- `sh39_migration_gates_probe.p`
- `sh39_migration_gates_foreign_run.p`
- `sh39_migration_gates_foreign.p`

Entry: `unsafe bool sh39_migration_gate(text compiler, text root, text output,
text gate_name, ref DBuffer report)`. It routes `sh39-filesystem` and
`sh39-foreign-runtime-unavailable`; unknown names return explicit partial
failure. Direct foreign entry: `sh39_migration_foreign(compiler, root, output,
ref report)`. Existing five-unit registration must not be duplicated.

The immutable authored foreign inventory is
`tests/sh39/migration/foreign.author.golden.json`, SHA-256
`34c412ba3d17bb15454e863a38c5c2b1e34ae6df49f4679b9016febab916c1e7`.
All eleven observations are mandatory: copied-image isolation probe, native
build, separately supervised artifact run, script and eval; a full registered
source self-bootstrap; then the same five observations on the generated image.
The native/script fixtures and exact UTF-8 output are separately hash-bound.
This explicitly tests artifact execution, not a falsely claimed CLI `run`
child launch under the restricted-child policy.

The source snapshot copies every registered compiler unit plus the manifest,
rejects escaping/alias/build-output components, and preserves module scopes.
It omits only legacy SDK/runtime/output-directory overrides. Native embedded
SDK resolution, explicit output paths and `--no-cache` are exercised inside
the boundary. Initial path contracts pass all fourteen cases; the full current
runs copy all 644 registered compiler units, not a subset. Original, staged,
copied-image and produced-artifact hashes are checked after execution and bound
in `source-bindings.json`. Only the copied executable may occupy its package
directory; source inputs and produced outputs live separately.

Schema: `openc.sh39.foreign_runtime_migration.v1`. Success requires all eleven
case passes and completed observations, one generated compiler, immutable
bindings, single-image package, and profile cleanup. Incomplete execution is
explicitly partial. Builds retain 256 MiB private/job and 64 MiB WS limits;
ordinary operations allow 30 seconds and the full bootstrap allows 300 seconds.
The image-read cap is independently 32 MiB. The report never claims overall
qualification; the separately mandatory full 20-generation lineage is not waived.

An empty PATH alone is insufficient because Windows searches system directories.
AppContainer read/execute restrictions and restricted-child policy are proved
with actual positive/negative controls, not assumed from environment settings.
No machine-wide uninstall, shared-directory rename, global ACL/desktop change,
foreign relay, or interpreter wrapper is used.

Windows behavior is defined by Microsoft's
[CreateProcessW search rules](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createprocessw)
and [child-process policy documentation](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-updateprocthreadattribute).
The latter is not presented as an unrestricted security certification; actual
launch and filesystem-denial controls must be observed before qualification.

## Native isolation preparation

`sh39_migration_isolation_create(text directory)` creates only a fresh directory,
a uniquely named current-user AppContainer profile, and package-SID/owner/system
ACLs plus a low-integrity label on that owned root. No network or other
capabilities are requested. Existing roots are rejected, not relabeled.
`sh39_migration_isolation_end(ref value)` deletes the owned profile, releases its
SID and attribute resources, and reports cleanup failure.
`sh39_migration_environment(text directory, ref DBuffer block)` builds a bounded,
sorted, double-NUL-terminated UTF-16 block without changing the parent environment.
PATH, COMSPEC, Python/PowerShell and OpenC overrides are empty; profile/temp
locations are inside the owned root, while SystemRoot/WINDIR come from the OS.

The native `tests/sh39/migration/isolation_contracts.p` passes all seven
lifecycle/environment controls, including a Unicode directory, existing/invalid
root rejection, all fifteen exact environment names, and complete profile
cleanup. The worker timing contract separately passes seven boundary controls.
Artifacts are `isolation-native.*` and `worker-timing-native.*` in the migration
artifact root above, built by exact ports4. These are preparation contracts,
not an observed AppContainer launch or bootstrap.

Private route: `tool migration-isolation-probe ROOT ORIGINAL-EXE ORIGINAL-PROJECT`
calls `unsafe i32 sh39_migration_isolation_probe_command()`. A positive observation
requires reading the copied image; binary/Unicode write/read/delete inside ROOT;
access-denied reads of both original files; seven sanitized environment
variables; denial of a known copied-image child; and all eight bare-name/absolute
system Python, PowerShell and command-interpreter launch attempts. Unexpected
successful children remain suspended and are immediately terminated, never
resumed. Foreign attempts are not made unless the known-child denial and
filesystem/environment controls pass. Missing files do not satisfy the
outside-read controls, which specifically require error 5.

The actual unsandboxed negative returns exit 1 and valid FAIL/partial JSON,
zero foreign attempts, and false isolation controls. Its known self-child is
created suspended and terminated. `probe-native.unsandboxed.log` records this;
no Python, PowerShell, batch or foreign interpreter is launched by the test.

Shared capture integration is implemented in `sh39_process_capture.p`:
`unsafe bool sh39_process_capture_isolated(text command, text cwd, text input,
usize timeout, ptr byte environment_utf16, ptr byte appcontainer_sid,
ref Sh39Capture result)`. It constructs fresh security-capability,
restricted-child and explicit stdin/stdout/stderr handle attributes for each
guarded launch. Normal signatures, defaults, separate streams, input behavior
and 256 MiB private/job plus 64 MiB WS limits remain unchanged. All nineteen
unchanged normal contracts pass, including the actual shipping ports9 image.
All eight isolated-API rejection contracts pass without launching a process.
The profile remains live until every isolated child has closed; deletion failure
retains cleanup state for retry rather than falsely reporting resource release.

Additional APIs use the existing dynamic Win32 bridge, not scalar imports:
CreateAppContainerProfile/DeleteAppContainerProfile (Userenv), FreeSid and
ConvertSidToStringSidW (Advapi32), and Initialize/Update/DeleteProcThreadAttributeList
(Kernel32). Existing SDK/file-host security and OS-directory functions are
reused. The scalar catalog remains unchanged. Profile behavior follows
[CreateAppContainerProfile](https://learn.microsoft.com/en-us/windows/win32/api/userenv/nf-userenv-createappcontainerprofile),
and the ACL/integrity boundary follows
[AppContainer isolation](https://learn.microsoft.com/en-us/windows/win32/secauthz/implementing-an-appcontainer)
and [mandatory integrity control](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control).

## Ports9 measured handoff

Exact admitted image: `openc-ports9.exe`, SHA-256
`38d9524542581a6e058fcdb35ccf5b3f58ddf925c29d266e1809a25cf49bc499`,
15,988,736 bytes. It misses the unchanged 12 MiB goal and remains below the
20 MiB redesign warning. These are component measurements, not qualification
of the parent's mutable producer build.

- Actual `tool capture-check`: all 19 unchanged native contracts PASS.
- Full filesystem group: 8/8 cases, 16/16 observations PASS, `partial=false`,
  source/compiler unchanged. Report SHA-256:
  `0a481e7477693d38c761b03d645257564104db6a2ec534d8b4757cb56d27a8b2`.
- Actual isolated positive probe: read-denied original image/project, owned
  binary/Unicode read/write/delete, sanitized environment, known-child error
  367 (`ERROR_CHILD_PROCESS_BLOCKED`), and all eight foreign launches denied.
  No foreign process is resumed. Native console-subsystem test actors fail
  startup on this Windows AppContainer setup; shipping/compiler and explicit
  Windows-subsystem smoke artifacts execute hidden without desktop changes.
- Earlier copied-ports4 four-operation build/artifact/script/eval smoke passes,
  single-image package and cleanup verified, explicitly not a bootstrap pass.

Both full foreign attempts retain the complete eleven-row inventory:

| Report | Cases/observations passed | Result | Binding/cleanup |
| --- | --- | --- | --- |
| `foreign-ports9-1/report.json` | 11/11 | FAIL, partial false | originals changed / cleanup true |
| `foreign-ports9-frozen-1/report.json` | 5/11 | FAIL, partial true | unchanged / cleanup true |

The first attempt really builds the full 644-unit compiler in 37,328 ms, with
private/job peak 183,685,120 bytes and WS peak 66,252,800 bytes, within 256/64.
The generated image is 17,207,808 bytes, SHA-256
`a3ddf2995fff171cf21a2696684cfbcb844a5d22441b0c794a130449cfea8891`.
Both source and generated-image probe/build/artifact/script/eval sets pass.
However, three outside canonical sources change during the run:
`sh39_reference.p`, `sh39_reference_pipeline.p`, and `sh39_qualification_matrix.p`.
All staged and produced bindings remain unchanged. The gate correctly fails;
the functional observations are not promoted to an immutable full pass.

The native `freeze_inputs.p` then copies only that verified unmodified staged
source snapshot and the three authored fixture inputs into a fresh source root.
No previous report or result is reused as a test observation. Every command is
rerun from scratch. This frozen rerun proves unchanged source/compiler bindings,
but its bootstrap reaches WS peak 70,221,824 bytes, exceeding 67,108,864.
The guard terminates it at 38,625 ms; private peak 174,690,304 and job peak
179,437,568 remain below 256 MiB. No generated-image row is fabricated or skipped:
all five dependent rows remain explicitly unexecuted, and the report is partial.

The current full-pass blocker is the frozen bootstrap's strict 64 MiB WS result.
No cap is increased and no repeated unchanged-image run is selected to hide it.
A fresh admitted producer and immutable-input full rerun remain required.
Neither attempt is a full foreign-group pass or overall SH-39 completion.

Artifacts are in the migration root listed above. First report SHA-256:
`de33d85cac1accfafd76c9e1e6e077a3dcb46701c54df728e0afc7fa9f20009f`;
frozen report SHA-256:
`57dcc48e8e1f54088f98f72a9cb3a9ff5a361e310360bc7f21209290fdec13ec`.
The missing-image negative retains eleven rows, zero passes/observations,
`partial=true`, valid failure JSON and successful no-op profile cleanup.

## Ports13 controls and declared inputs

The next admitted full image is byte-identical ports12/ports13, SHA-256
`32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2`,
17,288,704 bytes. The 12 MiB goal is still missed; the 20 MiB warning remains
a warning, not a replacement goal. Actual shipping-image normal capture passes
all 19 unchanged contracts (`ports13-capture19.log`).

Actual copied ports13 passes all eight foreign-launch denials and every positive
isolation control, with a single-executable package, unchanged image/project
bindings, and successful profile cleanup. The report is
`%TEMP%/oc39-p13/report.json`, SHA-256
`fb8aaebdd9e81a6d2b3c2bb5f722d5a2568df2cd83c2c07580e2a825286bcb20`.
It records 256 MiB private/job and 64 MiB WS limits, pre-resume guarding,
`isolated=true`, exit zero, and no memory-limit violation. Native
build/artifact-run/script/eval all pass in a separate actual copied-image
smoke, also single-image/immutable/cleaned:
`%TEMP%/oc39-s13/report.json`, SHA-256
`b53c4181e0d5f7bf394c1306b9d942e3655b7e3243fe7fddc7d4b233bf6a7c8f`.
Both reports explicitly state that bootstrap was not executed. Private test
controllers compile their compiler-helper sources from the frozen646 snapshot,
not the canonical future memory-contract version.

`tests/sh39/migration/prepare_declared_inputs.p` is an unregistered native test
preparer. It verifies snapshot v2 metadata and the complete copied-file ledger,
copies the declaration project byte-for-byte, preserves every module/member
path as relative, checks that every declaration is present, and verifies all
input/output digests. It does not construct an old g0 producer projection or
replace relative source paths with absolute paths. The actual646 preparation
passes with project SHA-256
`b662d515984aeae76713d78a7c187890cbf5733826a4dc86369e681ba438a99b`
and ledger SHA-256
`4436735a58a3e183a8ecf5d8e2fbd617d0f2e8645856fb1200c13afa4ecb171c`.
The input-only copy is `%TEMP%/oc39-in13/`; it is not a bootstrap result.

The parent identified the old engine's module/source record allocation as
dependent on project JSON byte length; long descriptor paths can inflate its
working set. The canonical string-count capacity/prewrite/null-guard correction
is initially proved only in a development projection, not the admitted full
frozen646 image. Therefore no full isolation bootstrap is run with that old
source or development projection. The complete eleven-observation rerun waits
for a new admitted full producer and its matching new-source inputs containing
the correction. No resource limit is loosened. All eight registered migration
units and the existing shared capture remain held; these test helpers require
no additional registered unit or hook.
