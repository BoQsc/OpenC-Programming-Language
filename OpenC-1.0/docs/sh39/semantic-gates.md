# Retained semantic gates in OpenC

## Entry and ownership

`unsafe bool sh39_semantic_gate(text compiler, text root, text output, text gate_name, ref DBuffer report)` appends one complete JSON object, writes a fresh `output/report.json`, and returns true only for the entire required inventory. Register these four files in the existing `openc.selfhost.main` module:

- `source/sh39_semantic_gates.p`
- `source/sh39_semantic_gates_assert.p`
- `source/sh39_semantic_gates_core.p`
- `source/sh39_semantic_gates_inventory.p`

This is a small data-driven adapter over Hume's existing `sh39_library_*` read/write, JSON-field/array, quoting, capture-validation, and capture-report interfaces, plus the parent's `sh39_process_capture`. There is no second process harness, new scalar OS import, Python execution, or change to backend/CI/matrix ownership. Existing filesystem implementation and gate files were not edited by this semantic track.

The caller supplies a trusted repository root, an existing output parent, a fresh output directory name, and a report buffer of at least 4 MiB. No selection/filter option exists. Missing, duplicate, reordered-by-tampering, malformed, or hash-mismatched golden data cannot qualify.

## Full inventories and goldens

| Matrix name | Logical cases | Native/VM observations |
| --- | ---: | ---: |
| `switch` | 12 | 24 |
| `slice-ranges` | 14 | 28 |
| `compound-assignments` | 49 | 98 |
| `ref-values` | 39 values + 12 rejections | 102 |
| `initialization` | 8 values + 4 build rejections | 24 |
| `reachability` | 15 cases in standard and critical profiles | 60 |
| Total | 168 | 336 |

Each directory under `tests/sh39/semantic-gates/<matrix-name>/` contains `author.golden.json` and both canonical `.p` and `.vm.p` fixtures. The 114 positive/fault cases additionally require native builds; the 12 reference rejections use the retained `--native-check` project invocation. Thus the complete inventory makes 366 guarded child invocations, not just 252 executions with builds omitted.

That 366-invocation count describes the original four gates. Initialization
adds 32 invocations and reachability adds 78, bringing the six-gate total to
476. The same four production sources implement all six names; no new source
registration, imports, or process harness is required. Parent-owned matrix
dispatch must add `initialization` and `reachability` to semantic family 4.

The checked-in Python tables were read literally as migration data, never executed. Their SHA-256 identities are recorded inside the golden JSON. Golden JSON hashes are pinned by the OpenC inventory source. Expected output comes from those authored values and retained assertions, not from either executor's observed output. Each source and its rendered bytes have separate SHA-256 identities. The renderer removes exactly the canonical fixture's final extra LF, preserving the original native/VM source bytes, including reference sources without an EOF newline.

The four pinned golden hashes are:

- Switch: `5536390f87e4a47ae88b5a1235aa2848977336864f30b02e32bdc738f1190d6f`
- Slice ranges: `cd15b649d83e4ea1edb3fd28879192acad206fb3c006ceef661b790b88c358ec`
- Compound assignments: `1c566dc9cbdf374a2b7f14ae7acaff39887eb3a2c0441885d84335561e740b6c`
- Reference values: `5be36a8dc4fe6efbbf16c7f0cfb7ab5e673c7792415b6f6121cbdae27cdc1492`
- Initialization: `fdf41d63c5648d1c5de2b16b252c1c0d96ff3fe8c7545b21179de2b743e19a49`
- Reachability: `43521c4c56a62291e72eafb6b516841f017d2186a4bce0e8b265d27ee9dbf802`

## Assertions retained

- Native return codes compare all 32 bits, preserving negative reference results. Both stdout and stderr use exact byte comparisons where the original verifier requires exactness.
- Switch VM output retains its distinct `RESULT=`-before-main ordering, including `RESULT=subject;33`; other value probes retain their own result trailers. Unsafe-main wrappers are preserved exactly.
- Checked faults require native exit 70 and `OpenC checked failure`, VM exit 1 and `SH28-RUNTIME`, and the original exact stdout. Target faults separately require native exit 70 or 71 and `OpenC target fault`; a checked-failure diagnostic cannot satisfy that class.
- Reference rejections require nonzero native-check status plus `ERROR `, `ACCEPTANCE_ERROR`, or `SEMANTIC_ERROR` in combined diagnostics; VM rejection separately requires nonzero status and `SH28-CHECK` or `SH28-MODULE-CHECK` in stderr. No successful build, unrelated crash, or missing observation is treated as rejection evidence.
- Switch build stdout must be empty. Build/VM warnings admit only `OPENC-STMT-UNREACHABLE-001` with valid source/span metadata and no leftover program stderr. Source excerpts, cell/help locations, and call locations are parsed rather than broadly stripping warning lines. The warning authority file is independently hash-bound.
- Destination/base/bound evaluation count and ordering, snapshot-before-RHS, alias identity, narrowing/float behavior, struct field widths, cleanup-before/after-return behavior, and fault-before-RHS side effects remain represented by their complete original bodies and output/return goldens.

Original wall limits remain 30 seconds for ordinary builds, 10 seconds for ordinary native/VM execution, and 20 seconds for reference-value builds/checks/executions. The shared helper supplies assignment to a 256 MiB process/job before resume and a 64 MiB working-set ceiling. Build capture is bounded to 8 MiB combined output; other phases use 1 MiB. Measurements must be positive, complete, and free of timeout/memory/output violations. VM execution is attempted even when the native build fails, but a missing native executable never passes.

Initialization retains its own original 30-second build/VM and 10-second
program limits. Its four rejections use actual native builds, not the reference
gate's `--native-check`, and require `OPENC-SAFE-INIT-001` in combined native
diagnostics and VM stderr, with empty VM stdout. Positive cases preserve exact
return/output and warning-only assertions. Native source rendering deliberately
has no EOF newline, retaining the sole-function/source-unit span regression.

Reachability retains all 15 original bodies in both profiles and the original
30-second phase limits. The profile project maps `example` to `main.p`.
Native build and optional artifact execution precede rewriting that same
`main.p` to the VM source, matching the retained verifier. Hashes are checked
before and after that deliberate rewrite. All original assertions are retained:
acceptance in both modes, successful-build stdout silence, no effects before
rejection, artifact stdout effects, presence or absence of the rule in each
mode, original UTF-8 byte start/length in the designated native/VM stream,
and warning severity in standard mode. Critical profile rejects unreachable
code; unreachable code still undergoes type checking. Program exit/stderr are
not newly constrained where the original reachability verifier only checked
artifact stdout. The new `contains-all`, `excludes-all`, and stdout-token
policies express these assertions without discarding other required checks.

## Bindings and reports

The compiler image is bounded-read and hashed before/after each complete gate; goldens, authority, canonical sources, and rendered sources are also bound/rechecked. Each actual command has a command-string hash. Rows retain build, VM, and native measurements and expected policies separately.

`observations` counts recorded native/VM slots; `observations_completed` counts completed child observations. `partial=true` explicitly marks unavailable/timed-out observations. Fresh `progress-N.json` checkpoints retain valid nonpassing prefixes. The full fixed inventory is not reduced after failures. A missing compiler and a tampered golden with a valid compiler both return failure, retain all relevant rows, execute no probes, and mark partial evidence.

The verifier input cap is 32 MiB, independent of the product's 12 MiB goal and 20 MiB redesign warning. `within_target`, `revision_required`, and `overall_sh39_qualified=false` are explicit. Functional evidence cannot claim overall SH-39 qualification.

## Executed evidence

Artifacts: `%TEMP%/openc-sh39-semantic-gates-9c52a555bba443de9da57d5e656d0489/`.

The private native driver and final assertion contracts compile successfully. All 126 golden bindings pass. `policy.golden.json` has 32 positive/adversarial warning-policy cases; additional native contracts cover signed exit bits, target-versus-checked fault distinction, stdout side effects, missing measurements, and timeouts. Contract execution exits 0. Both negative-admission probes exit 1 as required.

The complete, sequential SH-38 counter-run uses the originally verified stage-20 compiler, SHA-256 `96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7`:

| Fresh report directory | Cases passed | Observations complete | Status/partial |
| --- | ---: | ---: | --- |
| `baseline-switch` | 12/12 | 24/24 | PASS / false |
| `baseline-slice-ranges` | 14/14 | 28/28 | PASS / false |
| `baseline-compound-assignments` | 49/49 | 98/98 | PASS / false |
| `baseline-ref-values` | 51/51 | 102/102 | PASS / false |

This is current execution of the new OpenC port against SH-38, not reuse of historical reports and not substitution for candidate evidence.

The separate RT2 component run uses `build-output/z28/sh39/initial/openc-runtime2.exe`, SHA-256 `11d4d611d9eef55f20b4f0131dd433bf80fa21ae3ebce39fd6b1ab3fbd8e9143`, 12,539,392 bytes. Its four gates were exercised concurrently:

| Fresh report directory | Native checks passed | VM checks passed | VM timeouts | Status/partial |
| --- | ---: | ---: | ---: | --- |
| `switch` | 12/12 | 0/12 | 12 | FAIL / true |
| `slice-ranges` | 14/14 | 0/14 | 14 | FAIL / true |
| `compound-assignments` | 49/49 | 2/49 | 47 | FAIL / true |
| `ref-values` | 51/51 | 34/51 | 17 | FAIL / true |

All 126 native checks pass. The 90 missing VM completions remain failures, with no timeout relaxation or change to goldens. Compiler and source bindings remain unchanged. The parent identified quadratic SDK whole-source analysis after `system.file` growth as the startup-performance issue; RT2 results therefore require a fresh post-fix component run under appropriate CI scheduling. They do not establish value/alias semantic failures in the timed-out VM cases.

### All-tracks component rerun

The fresh four-gate run uses `build-output/z28/sh39/initial/openc-all-tracks.exe`,
SHA-256 `f7a9aa9c42d03707f4322a806716b50542f711da6e18c7a3b19a46a892148b3a`,
13,980,160 bytes. This is above the 12 MiB goal and below the 20 MiB redesign
warning: `within_target=false`, `revision_required=false`, and no overall SH-39
qualification is claimed. Original time and resource limits are unchanged.

| Fresh report directory | Native checks passed | VM checks passed | Observations complete | Status/partial |
| --- | ---: | ---: | ---: | --- |
| `all-tracks-switch` | 12/12 | 12/12 | 24/24 | PASS / false |
| `all-tracks-slice-ranges` | 14/14 | 12/14 | 28/28 | FAIL / false |
| `all-tracks-compound-assignments` | 49/49 | 49/49 | 98/98 | PASS / false |
| `all-tracks-ref-values` | 51/51 | 28/51 | 102/102 | FAIL / false |

All 252 observations complete, without timeouts or resource-limit violations;
compiler/source bindings remain unchanged. All 25 failing VM rows stop in
embedded `system.http/source/server.p` at line 114 with `SH28-MODULE-CHECK` and
`OPENC-OWN-EXIT-001`, before the semantic fixture executes. The affected slice
cases are `struct-slice-argument-field-width` and `struct-slice-fifth-argument`;
23 reference-value cases hit the same error. All 12 reference rejections instead
diagnose their own authored fixture, not that SDK error. These are completed
failures, not partial inventories or passed semantic probes. The blocker is
reported for parent-owned checker/SDK integration; no golden or assertion was
weakened to hide it. The prior SH-38 counter-run remains separate evidence.

Subsequent root-cause review identified an SDK ownership bug, not an out-parameter
proof defect: assigning `Event.backing = bytes.data` left the local `Bytes`
owner unconsumed. Singer integrated a private consuming helper into canonical
HTTP source, whose reviewed SHA-256 is
`5352cf0cd74d389af38941f46be140990a95842e2d8d139ec00d31e32c369367`.
The historical failing-image results remain unchanged; qualification requires
a freshly embedded candidate and rerun, not a golden or stale-binding waiver.

### Initialization and reachability readiness

The expanded native controller compiles successfully, its six-gate inventory
and all 168 golden/source bindings pass, and the 32 warning goldens plus
fault/exit/resource and positive/adversarial span-token contracts pass.
All 84 new canonical files were byte-compared against literal migration data
before their hashes were authored. No Python implementation was executed.
The original four golden hashes and inventories are unchanged.

| Fresh report directory | Cases passed | Observations complete | Status/partial |
| --- | ---: | ---: | --- |
| `baseline-initialization` | 12/12 | 24/24 | PASS / false |
| `baseline-reachability` | 30/30 | 60/60 | PASS / false |
| `all-tracks-initialization` | 12/12 | 24/24 | PASS / false |
| `all-tracks-reachability` | 30/30 | 60/60 | PASS / false |

The baseline image is the same verified SH-38 stage-20 compiler identified
above; the all-tracks image has the same `f7a9aa9c...` digest and 13,980,160-byte
size identified above. Both complete inventories retain unchanged compiler and
source bindings, original time limits, and 256 MiB private/job plus 64 MiB
working-set guards. There are no timeouts. `flow-evidence.json` binds all four
fresh reports by SHA-256. `semantic-driver-flow.exe` and
`semantic-contracts-flow.exe` are the private controller/contract artifacts.
These two newly passing ports do not replace the four earlier semantic reports
or resolve their 25 embedded-HTTP failures. Parent matrix registration remains
separate; no 87-group or overall SH-39 completion is claimed.

Reproduce with the private `driver.json` in the artifact directory and `tests/sh39/semantic-gates/driver.p`:

`semantic-driver.exe COMPILER ROOT FRESH-OUTPUT GATE-NAME`

No arguments checks inventory totals; `--goldens ROOT` checks all author/source bindings. The isolated test project reuses the previous private provider fixture, actual Hume common helpers, and the parent's actual capture implementation. Test-only `private_support.p` supplies the small shared parser/helper scope without linking the entire compiler; it is not registered in production. Parent-owned backend, global SDK/producer registration, and CI integration remain separate work.

## Fresh ports4 cohort

All six complete gates pass on the same immutable copied image, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes: switch 12/12, slice-ranges 14/14, compound-assignments
49/49, ref-values 51/51, initialization 12/12, and reachability 30/30.
That is all 168 cases and 336 native/VM observations, with `partial=false`
and unchanged source/compiler bindings in every full report. These are fresh
embedded `tool qualify` component runs, not assembled historical results.

Artifacts are under
`%TEMP%/openc-sh39-owned-ports4-0e682ac4ce8b44689420e6f2a7594e0e/`.
Each gate's full report is `<gate>/<gate>/report.json`; `owned-evidence.json`
binds all thirteen owned component reports by digest and records the remaining
non-semantic blockers. All 557 frozen owned fixture files retain aggregate
SHA-256 `215123feeea9d6510a5f2e91b94017096111afbbf5f121d3d43d330e4dd9cab8`.
The above-goal image and component successes are not overall qualification.
