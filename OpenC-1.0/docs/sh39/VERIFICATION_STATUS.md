# SH-39 verification status

This file preserves development checkpoints, not a mutable live certificate.
The authoritative completed result, when present, is the repository-root
`qualification/SH39_QUALIFICATION.json` and its source-addressed evidence.
Without that record, no completed SH-39 qualification is asserted.

Every IN_PROGRESS/NOT QUALIFIED statement, remaining-work list and component
result below describes its recorded checkpoint. Later complete records
supersede those checkpoints; components alone never close the milestone.
Qualification outputs live outside the frozen project/CI inputs so recording
the result cannot change the very source snapshot that was tested.

## Post-q46 supervisor-admission checkpoint

q46 passed twenty actual generations on the byte-exact 12,539,392-byte image
`72266a92d079c0d6abaa589b77a5ea313feffb99f5b09c2e50735e78fd18cd7e`.
The full matrix did not launch: the controller declared five hours but the
low-level supervisor still rejected a timeout over three hours. The workflow
report is FAIL, with no completed matrix process or qualification certificate.

The root-only admission bound and controller now share one limit. Ordinary
compiler supervision keeps the original bound. Before bootstrap, a real
same-image supervised echo launch uses the production full-matrix helper and
profile; ordinary-boundary acceptance and three invalid timeout rejections
are checked too. This is also required by the existing capture and runtime
gates. Metadata-only profile vectors are no longer sufficient preflight.

## Post-q45 enclosing-watchdog checkpoint

q45 passed twenty actual generations with byte-identical output on SHA-256
`dbf331e2613862e67fcda67d6c7fdd1e64eef69b62e5102881eb0855780f4a76`.
Seventy-five required component receipts passed, including the administrator
isolation audit and its cleanup, without a reported product-gate failure. The
enclosing controller then timed out at exactly 10,800,000 ms before the complete
matrix finished. The workflow report is FAIL; there is no completed certificate.

The requested early owned-tree stop was canceled by Windows, so the run and its
frozen inputs stayed unchanged until its own watchdog ended it. The controller
now declares and enforces a separate five-hour whole-matrix envelope. Individual
gate deadlines, compiler resource limits, all 87 obligations and the executable
size goal are unchanged. A new complete same-image run is required; passing
rows from q45 are not imported.

## Post-q44 standalone-index checkpoint

q44 passed twenty generations on the byte-exact 12,538,368-byte image
`6b16a87e3eeda517e36e508f0ee52a59fcc981ff093c1c757c05d28ee5d9e50b`.
Its complete worker-resource suite passed all nine cases in 82,312 ms under
the unchanged 120,000 ms deadline. The resource lookup fix therefore passed
the original deadline in the actual qualification process tree.

The embedded-content and content-cache-coff gates then exposed a shared
packaging error: the generated index called the compiler-private
`project_slice` helper, which is intentionally absent from standalone decoder
and DLL/COFF projects. This failed incomplete cohort was stopped and retained.
The index is now generated with its own bounds-checked borrowed byte view,
using the qualified two-word text ABI inside an explicit unsafe block and
the existing text intrinsic. It does not import a compiler-private helper or
require another executable. The decoder's foreign-directory test, all DLL/
restricted-COFF cache tests and compiler-runtime resource contracts pass as
components with this self-contained index. A new complete cohort is required.

## Post-q43 resource-lookup checkpoint

q43 passed twenty generations on the byte-exact 12,535,296-byte image
`0d2456903a428925bf544b2f53d023fdc41787479f6d473958ad9d4acd002ce6`.
The worker-resource deadline still failed under sustained load: its long
case took 119,391 ms, leaving insufficient time for the rest of the original
120,000 ms suite. This failed incomplete cohort was stopped and retained.

Bounded phase profiling attributed 57,596 ms to module rebuilding and
30,412 ms to flow across 1,102 successful compilations. An owned SDK-parse-copy
experiment did not clear the deadline and was rejected; it is not integrated.
Generated resource tables used byte offsets with the general scalar text
slicer, and resource lookup linearly searched the sorted table. The resource
generator now emits bounds-checked constant-time byte views; lookup uses
binary search over the generator's existing strict byte-sorted path order.

The strengthened resource contract checks every path's order and exact
lookup, missing paths at multiple positions, UTF-8 byte views, empty/end
views and out-of-range/overflow requests. The integrated-contract prototype
passes compiler runtime checks and all nine worker cases in 103,921 ms while
the previous diagnostic cohort and runtime checks also run. Its long case
takes 78,547 ms. The full suite, memory limits and source checks are unchanged.
Fresh generation, source reproduction and a complete new same-image cohort
remain required; this checkpoint is not qualification.

## Post-q42 retained-session checkpoint

q42 passed twenty generations on the byte-exact 12,534,784-byte image
`f362efbaee07a08a0616267627051f22095dff610c2488d403d185e80ee51173`.
Its physical Windows checks passed after the single-close lifecycle fix.
The worker-resource suite then exceeded its unchanged 120,000 ms total
deadline: the long session consumed 101,265 ms and the suite could not launch
its last four cases. This incomplete failed cohort was stopped and retained.

A sequential comparison without competing OpenC builds reproduced the old
deadline failure: 116,734 ms for the 1,104-cell long case and 122,187 ms for
the incomplete suite. OS process counters showed CPU-bound frontend work,
not pipe waiting. The entry source was parsed for its early syntax/budget
check, discarded and parsed again for module discovery, then parsed again
by flow validation despite an existing retained parse cache.

The validated entry parse now transfers into the module generation's owned
cache, and flow validation borrows that same immutable cache. Syntax and
AST limits, imported-source discovery, semantic/flow checks, source-context
copies, failure rollback and generation cleanup remain intact. The corrected
comparison passes all nine cases and 1,422 completed cells in 97,140 ms;
the long case takes 69,250 ms. Compiler-runtime and module/Windows component
checks also pass. No deadline or memory limit was increased. These component
results still require fresh regeneration and a complete new same-image run.

## Post-q41 lifecycle checkpoint

q41 passed all twenty generations with the byte-exact image
`f2e744411d41a1694148cc5a890f6af5e4983ab44a4ae500c1e23062193b73e7`,
12,533,760 bytes. The subsequent matrix exposed a lifecycle race in the
private-desktop Windows API verifier: after successfully posting close to its
owned dialog, its enumeration callback kept querying and closing that same
window while Windows destroyed it. The direct message-box native case failed
supervision after nine sightings in 235 ms, without a timeout or resource
limit violation. This failed cohort was stopped; it is not qualification.

The callback now stops inspecting dialog handles after its successful close
request. Process exit, exact output, empty stderr, deadlines, resource guards
and actual private-desktop execution remain required. A deterministic
64-callback regression supplies an already-destroyed handle after completion;
it must preserve the completed state without another window query or close.
Fresh physical Windows API checks and the complete twenty-generation/87-gate
cohort are still required. An additional extra-deep-path stress run exposed
the existing 260-character build-report path boundary; it is not represented
as a passing check or a waiver of any required matrix gate.

## Post-q40 integration checkpoint

q40 completed all twenty generations with a byte-exact fixed point: SHA-256
`900d160e7f61ad6a842d0e6ba4f2404ec76a4a8e656c63de9b3e6ceb9b003c9c`,
12,521,472 bytes. Its complete matrix is **FAIL: 84/87 gates**. This failed
cohort is preserved; its passing rows are not imported into a later cohort.

The failures were a publication injector still targeting the non-consuming
writer, a reviewed asset-fixture hash differing by one retained trailing
newline, and administrator elevation losing the caller's Git-only PATH entry.
The actual Git launch error was 2, before execution; it was not a compiler or
release-policy rejection. The reviewed fixture bytes remain intact, and the
pin now identifies their exact bytes rather than a normalized temporary copy.

A genuine isolated producer with corrected injector/fixture contracts passes
the complete publication gate (58 assertions, 20 commands), asset/codec gate,
compiler runtime gate, and 75-case CI-controller component. Physical negative
trials reject a changed fixture in 16 ms and a missing injector target in
47 ms without starting bootstrap. Full workflows now perform these source
contracts before twenty-generation work. Runtime qualification retains their
positive path and six total unique/missing/duplicate/empty-target controls.

Repository/release qualification uses Git as an explicitly independent local
object/revision reader, not as a first-party tool payload. Native Git calls
honor process-local `OPENC_GIT_EXE`; `tool workflow --git-exe=EXE` scopes this
selection to its owned process tree and restores the previous value. Git is
checked with `--version` before bootstrap, with a bounded prerequisite receipt.
Per-command `core.longpaths=true` applies to owned deep fixtures without
changing the user's Git configuration. Compilation, scripting, evaluation,
editors and embedded reference do not acquire a Git runtime dependency.

The next corrected source set still requires fresh regeneration, one final
image under the goal, twenty generations and all 87 gates before admission,
commit or push. No individual deadline, resource guard or gate is waived.

## Post-q39 integration checkpoint

The diagnostic q39 cohort completed all twenty generations, with generations
2–20 byte-identical at SHA-256
`6f42ffcb4a4d6b8b9e156a08341ca5fee2484e2333ccf4d53fa47c27b062ffa1`.
That image is 12,486,144 bytes. Its complete matrix is **FAIL: 66/87 gates**;
the failed evidence is retained and is not an admission or qualification.

The corrected development image is 12,520,448 bytes, 62,464 below the goal.
Its document gate passes 50 observations; HTTP functional/load qualification,
ownership, SDK collections/JSON/hash, host/archive, generator freshness, and
the compiler runtime regressions pass as components. These observations are
not combined into a complete certificate. A new complete cohort is required.

Corrections include friendly source-mapped flow failures, current compact-copy
ABI vectors, SDK-registration-based external document actors, Windows long-path
inventory reads, and normalization before narrow local integer updates. The
latter has 24 native regressions with poisoned padding: valid updates succeed
and signed/unsigned overflow and underflow still fail with exit 70.

The compiler now admits projects with up to 16 MiB of source for caching; this
is an eligibility ceiling, not a memory waiver. Serialized frontend snapshots
remain limited to 8 MiB and object bundles to 16 MiB. Cached symbol capacity is
bounded by authenticated syntax counts instead of source-byte worst cases.
Publication completes before linker scratch allocations, and the consuming
linker retires object storage. Large native compilations also reclaim freed
heap caches and select a 56 MiB Windows resident-set policy. This is a product
paging policy, not a reduction in committed/private memory or an exemption
from measurement: the 256 MiB private/Job and 64 MiB observed-working-set
guards remain unchanged. Actual cold and warm cache counters are required;
an uncached fallback is not described as a cache pass.

Asset tests retain all forty original source/pixel hashes and alpha bounds.
They require both the current compact total of 67,234 bytes and legacy
recompression total of 68,445 bytes, with byte-exact decode/recompress replay.
The seven original codec vectors and historical certificates are unchanged.
GitHub job envelopes allow 45 minutes for components including preflight and
240 minutes for the complete workflow; individual product deadlines and
resource limits are not relaxed.

## Current v221 checkpoint and current-tool boundary

The prepared v224 image is **12,485,120 bytes**, 97,792 below the goal. The
eleven-stage native regeneration completed successfully in 478,235 ms. The
CI-controller now has 75 mandatory cases, including all six demos and actual
native release-intent/mode-output execution. Root checkout attributes are
source-frozen and have an actual change/restore falsifier. A supplementary
independent clean-checkout comparison was blocked by execution policy and was
not run or counted as a pass; it is not one of the 87 product gates.

The newer v222 integration is **12,479,488 bytes**, 103,424 below the goal.
Its actual native dependency-closure component passes with zero unresolved
maintained conversions and zero active foreign/shell call candidates across
twelve active workflows. It reports 173 native replacements, 72 explicitly
unported historical warnings and 38 deferred research warnings separately;
the original 310-source classifications remain intact. All twelve original
demo check/run observations also pass. These are components, not the full matrix.

The owner explicitly deferred dormant research while retaining current tooling,
the administrator audit, all 87 product gates and twenty generations. See
`deferred-research.md` and `maintained-tool-review.md` for the exact archived
workflow identities, current native replacements, and explicit historical
retirements. Historical sources are not counted as native ports or passing gates.

The v221 image is **12,498,432 bytes**, 84,480 below the 12-MiB goal. All eight
compiler runtime groups pass in 23,109 ms, including twenty new process-exit
cases: native PE, linked module COFF, CLI evaluation, signed exit-code extremes,
invalid arguments, declared-alias precedence and captured-host protection.
The Core projection previously omitted `process.exit`; that omission is fixed.

The current native release-workflow entry passes an actual frozen-fixture intent
validation in 813 ms, preserves existing GitHub step output and appends exactly
`mode=verify`. It retains the explicit 512/256-MiB controller budget and exports
mode only after successful native intent validation. No publication was attempted.

The 73-case CI-controller development run passes 71 cases; only reference and
registration freshness fail because generated inputs have not yet been refreshed
after the new source registrations. No failed check is treated as a pass.
The next integration also adds the native six-demo driver and its twelve actual
public CLI checks/runs to the mandatory CI-controller group.

Regeneration, current-boundary audit, hosted input admission, administrator
execution and a fresh complete same-binary twenty-generation/87-gate cohort
remain required. This checkpoint is not qualification or permission to push.

## Current policy and v213 development checkpoint

The user explicitly authorized comparative improvement goals as warnings;
[assessment policy v2](assessment-policy.md) records that change. New
qualification/retention reports are versioned accordingly. All 87 entries,
20 bootstrap generations, fresh measurements, administrator observations,
correctness and absolute resource limits remain required. Historical evidence
and its strict pass/fail results remain unchanged.

The actual v204 RAM proofs reduced by v211 still fail the original strict
32-MiB rule. The new assessment succeeds with one warning and explicitly records
`historical_threshold_met=false`. v213 passes all 128 policy decision cases,
six proof scenarios and fifteen request-shape checks, plus the qualification
controller contracts and all eight runtime groups (15,516 ms).

The newer v213 image is **12,599,808 bytes: 16,896 above the 12-MiB goal**.
It is not size-compliant or qualified. The preceding v211 image is 12,573,184
bytes, 9,728 below the goal. The integrated demand-committed diagnostic arena
passes a real v209 two-worker self-build with 91,410,432 reserved / 4,096
committed bytes; its overall Job peak remains 205,647,872 bytes.

The native historical flow-baseline controller now passes its actual three
generations in 34,000 ms, with identical stage-2/3 bytes and owned-checkout
cleanup. The historical fallback recipe remains an observed failure: that
old compiler exits 70 rebuilding current source. A direct current-build
fallback check is implemented and awaiting end-to-end verification; it is not
claimed as equivalent historical-bootstrap evidence.

Workflow/release migration, remaining ports, per-authority review, hosted input
admission, regeneration, administrator audit and the new complete same-image
20-generation/all-87-gate cohort remain open. No completion or push is claimed.

## Latest v204 integration — still not qualification

The v204 image is **12,570,112 bytes: 12,800 bytes below the 12-MiB goal**,
SHA-256 `394d6d4b1dd31a1287d218b8b4790daf5cecec7f87701eed30b2c4d09118acea`.
It passes all three complete native source-worker proofs: two, four and adaptive
workers, each with five actual workloads and both diagnostic fixtures. These
are **75 guarded compilation/negative-test commands** on that one image, not
three assembled historical reports. Every proof records unchanged inputs and
exact compiler bytes; simultaneous diagnostic failures are repeated five times.
Evidence: `build-output/sh39-dev/chunks204-{two,four,auto}.json`.

The initial v202 runs exposed different module-table/global-source traversal
orders. The linker now canonicalizes serialized function records by symbol
identity before assigning addresses. It preserves caller-owned input and all
relocations and rejects malformed/duplicate records. v204 passes all 24 record
permutations, five malformed-input cases and actual serial/two/four/default
builds and executions of a deliberately reordered four-module project.
Its eight runtime groups pass in 17,375 ms; all forty-five native/VM semantic
cases pass in 10,859 ms. The current public diagnostic-stream contract and
256-source concurrency cap are documented in the benchmark port.

**A real RAM tradeoff remains failing.** `tradeoff204.json` accepts the control
flow and large-function workloads, but self-host two/four peaks are 204,378,112
and 219,090,944 bytes: only 14,712,832 bytes saved, below the unchanged 32-MiB
requirement while four workers exceed the unchanged 128-MiB low-memory ceiling.
Original process/Job guards pass; that does not waive this separate requirement.
Allocation-phase tracing and a separate frozen-source code-size/flow-controller
development track are in progress. Draft flow tools and zero-comparison changes
are not integrated or qualified merely because their sources exist.

Remaining workflow/release migration, per-authority review, hosted input
admission, regeneration, administrator audit and the new complete
twenty-generation/all-87-gate cohort remain open. No SH-39 completion, commit,
push or release is claimed.

## Earlier v201 development integration — still not qualification

The v201 image is **12,543,488 bytes: 39,424 bytes below the 12-MiB goal**.
It is a size-compliant development image, not a qualified candidate. Earlier
v198 was 12,583,424 bytes, 512 above the goal, and is retained as an above-goal
observation. Typed stack-field loads, folded scalar-field displacements and
bounded resource packing recover space without removing tools or changing
resource limits. Recheck size after every subsequent integration batch.

The latest regression batch adds reference-text byte/copy and descriptor
mutation tests. They expose a real pre-existing native/COFF defect: unchecked
byte access read the referenced text descriptor instead of its data pointer.
The native pointer/length lowering now distinguishes a view from a reference
to a view. v198 passes all eight runtime groups, including full and sliced
UTF-8 copies with surrounding canaries, in 12,546 ms. v201 passes all eight
runtime groups again in 15,891 ms, including signed/unsigned byte, half-word,
word, wide-integer and floating-point fields read through a reference. The
unchanged native/VM semantic component passed all forty-five cases on v198 in
6,687 ms. Neither is a complete same-image qualification claim.

Release candidate integration now passes the complete frozen v1.0.1 workflow
with all sixteen assets (`lc179`, 387,922 ms), and the original v1.0.0 build and
fifteen-asset package paths pass (`lb191`, 520,562 ms; `lp191`, 2,453 ms).
The corrected receipt does not reuse the earlier incomplete asset map.
v193 passes all forty-six release-controller regressions and twenty-one worker
memory tradeoff boundary/malformed-record checks. The native paired benchmark
passed twenty-one cases, including six actual guarded control-flow compiles,
on v189. The source-worker timing/request contracts pass on v197; the complete
five-workload scheduling/diagnostic driver still requires actual integration.

See [release controller](release-controller.md),
[native benchmarks](native-benchmarks.md) and
[resource compression](resource-compression.md). Maintained workflow/release
caller migration, per-authority review, hosted input admission, regeneration,
the administrator audit and the new twenty-generation/all-87-gate cohort remain
open. The last native census retains **283 CONVERT / zero integrity errors**.
No missing gate or original limit is waived; no SH-39 completion, commit or
push is recorded.

## Earlier v144 integration checkpoint — still not qualification

After all **eleven native regeneration/check stages pass**, the rebuilt v144
image remains **12,526,592 bytes**, **56,320 below 12 MiB**, SHA-256
`07c388243ce368f26a349e105b675d333ed707fd6a75937b2cc79111fdad92ec`.
That exact image passes the complete **62/62 CI-controller component**, including
the nested **350 release-contract / 58 hosted / 14 assembly** checks, real API
and immutable-public-release checks, generated-input checks and runtime-gate
request. Its real administrator copy-alone audit passes **82 assertions /
38 commands / zero failures**, with its exact-copy firewall rule confirmed absent
from both stores. All five real hosted content proofs pass in **31,469 ms**, with
no credential-environment read, timeout or memory/output-limit failure. Peak Job
private is **132,485,120 bytes**, working set **29,794,304 bytes**.

Evidence is under `build-output/sh39-dev/{r143,p144-ci,p144-admin,p144-cache-collection}`.
These are complete named components on one image, not the complete SH-39 matrix.
The fresh native dependency audit still has **283 CONVERT / zero integrity
errors**. Remaining workflow/release migration and the new twenty-generation /
all-87-gate cohort remain open. No SH-39 commit or push is made.

### Earlier v143 acquisition checkpoint

The v143 image additionally embeds the real Git/intent regression driver and
passes **nine groups / 350 release-contract cases**, including all 27 intent
CLI faults and controls, in **17,484 ms**. Its owned sparse clone uses pinned
historical commit `06cdba3e0e4ba5e2539e45bd7f7d142d532347b4`; actual Git status
is clean after all mutations are restored. No separate verifier executable or
main-working-tree mutation is used. Size is **12,526,592 bytes**, **56,320 below
12 MiB**, SHA-256
`9e18a016e486edf6dab4e78de0465841530b09fcec36763ec66b454bd3ff3aa7`.
Generated-input freshness and the full exact-image cohort remain pending.

The v142 image is **12,490,752 bytes**, **92,160 below 12 MiB**, SHA-256
`abab830aab479bb1e06f05cecf4d7654e97c51e3e07752255a337b25987e601b`.
Its guarded real cached collection passes **all five content proofs** in
**33,687 ms**: both production attempts and their scaling reports, both module
attempts with all thirteen required reports, and the representative proof.
The executing image and qualification input remain unchanged. The replay reads
no credential environment. Peak Job private is **131,358,720 bytes** and peak
working set is **29,032,448 bytes**, within the unchanged 256/64 MiB limits.
The same image passes all **323 release-contract cases in eight groups** and
all **58 hosted regressions**, without timeout, memory or output-limit failures.

Release hashing now uses incremental Windows CNG calls over the existing
bounded chunks, with owned provider/algorithm/module cleanup and the portable
SHA fallback retained. Both paths pass all ten pinned known-answer vector
groups, including padding and multi-chunk boundaries. The compiler-cache
32-MiB mapped hash limit is unchanged; release archives no longer depend on
that helper. This is a content-acquisition checkpoint, not completion of the
remaining workflow/release migration or a twenty-generation/87-gate certificate.

### Earlier v138 acquisition checkpoint

The v138 development image is **12,483,072 bytes**, **99,840 below 12 MiB**.
Its guarded build passes; the same image passes all **323 release-contract cases
in eight groups** and all **58 hosted-evidence regressions**. Missing credentials
in the separate fetch operation fail before HTTP and never produce a fetched or
content-verified success. Generated inputs still need regeneration after this
source batch. This is not a qualified candidate.

The v133 real administrator copy-alone audit passes **82 assertions / 38 commands
/ zero failures**, including verified removal of its exact-copy firewall rule.
That result does not qualify a later image or close the complete matrix.

The user's authenticated v133 run downloaded and SHA-verified the actual first
218,355,581-byte Actions archive. Authentication succeeded. Report validation
exposed an overconstraint: genuine production/scaling reports contain diagnostic
lanes beyond the frozen parity lanes. Native validation now preserves the exact
ratio-name set, required lane/tool records, sample counts and 1.25 ceilings while
admitting additional diagnostics. The original 47 evidence cases are unchanged;
four new cases cover diagnostics and missing required lanes.

The initial v136 cache replay exposed an inappropriate compiler-image hash
helper: its 32 MiB fast-path bound led to a whole-file fallback for the archive.
The failure exits 70 and is retained, not reported as a successful memory check.
Release-cache verification now uses bounded streaming file hashes. The v137
replay verifies the complete first real production proof and its scaling reports
within the original memory guards. It stops on the next uncached artifact's real
HTTP 401; only **one of five** proofs is verified.

The new `fetch-hosted` phase retrieves all five approved archives independently
of report validation. A distinct schema and `FETCHED` status explicitly record
`report_content_verified: false`. Later `collect-hosted` runs can reuse a read-only
cache and recheck live metadata, exact byte counts and SHA-256 without retaining
a token. The v138 all-five fetch now passes with **788,678,589 downloaded/cache
bytes**, each archive checked against its exact approved length and SHA-256.
It remains a `FETCHED` receipt with no report-content qualification. The
credential-bearing process has exited; subsequent cached checks do not need
the token. No token or signed redirect URL is retained.

Full candidate/publication orchestration, remaining workflow callers and explicit
per-authority migration review remain open; inventory is still **283 CONVERT**.
No new complete twenty-generation/all-87-gate pass, commit or push exists. No gate,
historical certificate or original resource limit is waived.

## Earlier development checkpoint — not qualification

The v132 development image is **12,362,752 bytes**, **220,160 below 12 MiB**.
It embeds hosted-evidence acquisition and its new **50/50** regression suite.
The guarded build, all eight compiler-runtime programs, fourteen assembly cases,
and the retained **47 evidence + 44 policy + 10 I/O** regressions pass on that
same development image without exceeding the original memory limits.
This is not a fresh complete qualification or a real hosted acquisition receipt.

The v131 compiler image is **12,297,728 bytes**. Its native and COFF cleanup
components, all **45 native semantics cases**, and all **eight compiler-runtime
programs** pass. Those runtime programs now include scoped signed-integer,
f32/f64, small-aggregate and void returns, including a return before a later
scope action is registered. An initial fixture incorrectly returned an f64
literal from an f32 function; both actual compiler rejections are retained.
The corrected fixture uses an explicit conversion and passes both paths.

One common per-function cleanup body now serves normal returns and checked
unwinding for non-traced scoped functions. Its dedicated result and mode slots
preserve return bits across cleanup calls; inactive actions are guarded before
their captures are read. Traced code retains the earlier path. With identical
compiler inputs, the first build using this emitter is 275,968 bytes smaller
than its preceding build. No tool implementation is externalized.

The v129 read-only HTTP API checks pass against real HTTP 200, rejected bearer
401, and manually observed 302 responses. Its separate immutable public-release
audit passes all fifteen assets. The v127 embedded release-contract suite passes
the retained **47 evidence + 44 policy + 10 I/O** regressions. These separate
development results do not qualify v132 or any later image.

The CI-controller gate now requires **62 cases / 55 commands**, retaining its
previous obligations and adding the hosted-acquisition regression suite. Fresh
registration, generated command bindings and the resource bundle still require
regeneration and rebuilding. Administrator audit qualification on the eventual
exact image remains required even though earlier v106/v116 audits passed.

Complete candidate/publication orchestration, remaining workflow callers and
per-authority migration review remain open. Inventory is still **283 CONVERT**.
No new twenty-generation/all-87-gate cohort has passed. No SH-39 commit or push
has been performed, and no gate or historical certificate is waived.

## Earlier release-assembly integration — not qualification

The v121 development image is **12,593,152 bytes**, **10,240 above 12 MiB**.
It is not a qualified candidate and must not be reported as meeting the size
goal. Its guarded compiler-runtime component passes all eight native/COFF
programs, and its embedded release-assembly suite passes **14/14**, with zero
failures. The latter uses synthetic inputs; it is not release eligibility or
authorization. Both retained fifteen-/sixteen-file layouts are deterministic,
and the native ZIP cases exercise Unicode, binary/empty data, checksums,
existing-output preservation, deep paths, over-bound cleanup and input mutation.

The same-image CI-controller gate now requires 59 cases, retaining all earlier
cases and adding the assembly suite. This revised full gate has not yet passed;
its source registration, generated command bindings and resource bundle require
fresh generation and rebuilding. A repeated zero-register initialization in
scope prologues is now hoisted in source without changing flags or cleanup
order. Resource paths use compact offset tables, and generated index slicing
is self-contained rather than depending on a compiler-only helper. These latest
changes still require their rebuilt integration checks.

The v116 real administrator audit passes all 82 assertions with zero failures;
its 48 fault cases and compiler-runtime component also pass. The v118 public
release audit passes all fifteen real assets / 48,681,989 bytes, including the
new actual locked-file deletion-failure test. Validation failure cannot skip
owned-file removal, and deletion failure cannot become a successful asset row.
These observations do not qualify a later image.

Authenticated hosted-evidence acquisition, complete candidate/publication
orchestration, remaining workflow callers and per-authority migration review
are still open. Inventory remains **283 CONVERT**. No class, gate or historical
certificate is waived. No new complete twenty-generation/all-87-gate cohort has
passed, and no SH-39 commit or push has been made.

## Earlier integration checkpoint — not qualification

The v114 Windows-subsystem development image is **12,578,816 bytes**,
**4,096 below 12 MiB**, SHA256
`0b7e1d1ad3e08677b0a9af793e7bf0cfd88acb963f4518a6e58fc409cc4d3fe0`.
Its guarded build passes in 43,359 ms: peak working set 53,661,696 bytes,
sampled private 192,999,424 bytes and peak Job-private 194,703,360 bytes.
These are development measurements, not a new complete qualification.

The real administrator copy-alone audit now passes **82 assertions, zero
failures** on v106, and the same image passes all **48 native fault cases**.
The administrator run exposed the actual Windows CIM application-filter class
and property: `MSFT_NetApplicationFilter.AppPath`. The PowerShell command's
`Program` name is an alias, not that native property's name. The first failed
administrator attempt retained its failure evidence. Its one audit-owned rule
was subsequently removed with verified absence before the successful fresh
audit. No global firewall/profile/service settings were changed.
A positive administrator audit on the eventual final image is still required.

Native read-only public-release verification now resolves the real v1.0.0
tag (including an annotated tag), authenticates the unchanged pinned release
record, and stream-verifies all **15 assets / 48,681,989 bytes** against API
metadata, actual SHA256 and exact checksum coverage. The complete native CI
request succeeds on v111, including real HTTP-404, oversized-response cleanup,
invalid-policy and existing-destination-preservation regressions. WinHTTP is an
explicit Windows platform dependency; no token, foreign interpreter, GitHub CLI,
publication, upload, tag or release mutation is used. The maintained
`openc-post-release.yml` now calls the native controller. Hosted qualification
inputs remain unregistered; this local result is not a hosted CI certificate.

Compiler size work now interns identical immutable literals within a function,
uses bounded data tables for the complete embedded resource/SDK index, and
emits proper frameless Win64 leaf code for eligible constant-return functions.
The strict eligibility check excludes entry functions, parameters, traced
execution and any body with additional IR effects. All six earlier compiler
runtime programs remain, plus native and long-path COFF literal-leaf programs.
The v113 internal report passes **8/8** and its new contracts, but its containing
component correctly fails because the report consumer still expected six rows.
That consumer is corrected in source; a rebuilt complete rerun remains required.
The eight programs cover scalar limits, Unicode, embedded NUL, escaped text,
stable returned views, parameter/call fallbacks and scope cleanup.

Dependency inventory remains **283 CONVERT**: the eleven false oracle/platform
exemptions remain corrected, and no authority is automatically retired by a
component pass. Remaining legacy callers, performance/release orchestration,
explicit per-authority migration review, current input admission, and the final
same-image twenty-generation/**87-required-gate** cohort are still open.
No gate, source obligation, historical certificate or limit is waived.

The v100 development core-differential rerun passes **359/359**, with all
nine coverage checks true, including diagnostic identity/source mapping,
warning phases, hosted API coverage and rule evidence. The checker preserves
declaration/syntax rejections and only requests the private full semantic
observation after successful declaration analysis.

The native offline-provider prototype now compiles with real Windows MI,
SCM and FwPolicy2 calls. Its public request/response actor persists bounded
observations before assertions and rollback, including typed raw rule/profile
properties. Actual non-administrator create, verify and removal observations
fail closed on denied provider access; creation does not attempt mutation.
Those are negative tests, not offline isolation qualification.

Separating immutable evaluator/shared-library test-subject data from compiled
getter functions recovers source and image space without externalizing a tool
implementation. The first combined provider/data prototype is **12,534,272
bytes**, **48,640 below 12 MiB**, SHA256
`4ecff5da22eee38432e6c62e5451fb1ee876dcc95975ed3152981fbc53122994`.
Its evaluator component passes **144/144** with unchanged source/image, and
the eighteen generated shared-library outputs remain byte-identical.
These prototype results do not qualify the later journal/actor source changes.

The later journal/actor development image is **12,554,752 bytes**, **28,160
below 12 MiB**. Fault-backend regression parity, supervised integration of
isolation before the copied compiler workload, administrator-capable positive
execution, workflow/dependency/release migration and a fresh exact-image
twenty-generation/all-87-gate cohort remain open. No gate is waived.

## Current development integration — not qualification

The v94 development image is **12,504,064 bytes**, **78,848 below 12 MiB**,
SHA256 `0dae8d071c41e237c1781afac20b257940abca7ac36064f0630cb78d3b4f1f2b`.
It is not a frozen or qualified release candidate. Its native two-worker pair
regression passes actual overlap/barrier, join, cancellation and timeout checks
in 282 ms. The production qualifier now uses that same engine for the retained
thirteen fast gates, with both lanes joined before serial execution. A full
cohort of that controller has not yet run.

The v92 development image passes the complete hosted-differential component
with the authenticated repository JSON fixture input, including the extended
`path.native` utility case. Moving test-subject data out of compiled getter
functions reduced the development image by 97,280 bytes; no verifier
implementation moved into an external helper. Its SH-37 library component
also passes. The v94 SH-38 scripting component passes all its observations,
including the two unresolved-foreign-call rejections that previously leaked
an internal backend marker to public stdout. These are separate development
observations, not a combined qualification certificate.

The v92 core-differential component fails 352/359. Seven negative cases exposed
an obsolete verifier dependency on raw public-build diagnostic records. The
follow-up source uses the existing private `--native-check` observation instead
of declaration-only `--project`; an actual private-check probe demonstrates the
missing flow identity and span without reopening the public stdout leak.
Concurrent source edits also invalidate that component's final source binding.
It must rerun completely against unchanged inputs. The interrupted r94 refresh
is not a successful regeneration and is not reused as one.

Further source integration routes bounded generator reads, writes, directory
enumeration and reparse-point checks through the prepared long-path adapters.
That includes both SDK operations and private compiler/tooling I/O; fixing only
the SDK wrapper is insufficient for the self-hosted tools' builtin operations.
No source-cache, per-input, working-set or qualification limit is raised.

The v94 utilities component remains a failure (183/376): its explicit native
test projects omitted the new `system.file` dependency on `system.path`.
The project builder now includes that real SDK dependency in each affected
library test project. The shipping selfhost project does not add the typed
`system.path` module over its legacy builtin alias. The full utilities component,
including both emitted-image ABI modes, still needs a clean rerun.

Required offline provider execution, workflow/dependency/release migration,
fresh regeneration and the exact-image twenty-generation/87-gate cohort remain
open. Neither the size result nor these component passes complete SH-39.

### Refreshed Windows-subsystem integration

The public-build v97 Windows-subsystem image, including its embedded manifest,
is **12,503,040 bytes**, **79,872 below 12 MiB**, SHA256
`c853ada59a2a2feb7db4813a49c3bd3c8cfb9b9bc88163d92fe5cbbcef9479db`.
The smaller console-subsystem diagnostic image is not interchangeable release
evidence: its attempted public-build reproduction correctly fails identity.
The Windows image reproduces exactly from the explicit snapshot and its pair
engine regression passes in 203 ms. All eleven ordered r96 refresh stages pass.

Targeted v97 Windows-image results, not full qualification:

- Frontend publication: 58 assertions, zero failures.
- Generator freshness: 10/10 cases, 61 observations.
- Source registration: 10/10 cases, 28 observations.
- Foreign-runtime-unavailable isolation: 11/11 cases.
- Reproducible packaging: 13,770 assertions, zero failures; both source ZIPs
  are 67,904,900 bytes and both shipping ZIPs are 12,503,156 bytes.

The packaging plan initially retained eleven deleted data-only getter paths.
Its current member list now follows the authenticated fixture-data migration;
no historical certificate changes. All authored replacement test data remains
included. The v96 development utilities component passes **376/376**, including
both native and module-COFF same-executable copy-ABI actors. SH-38 contract and
SH-37 generator components also pass on the v97 diagnostic image.

The first complete v97 core-differential rerun fails **206/359**: the private
checker supplies complete diagnostics but no declaration source table. Its
replacement now combines separately captured same-image `--project` source
mapping with `--native-check` records, rather than inventing source identities
or returning raw records to public stdout. An isolated native prototype passes
eight actual formerly failing/representative cases. The fix is promoted to
source, but must still pass all 359 cases and the complete matrix after fresh
generation. These source/docs/plan updates follow r96 and do not inherit its
freshness result.

## v90 complete required matrix — FAIL

All **87 required gates remain required**, including the retained offline audit.
The complete native run finished with **74 PASS / 13 FAIL**; its 84 executable
gate invocations and three controller proofs were all attempted. This is the
whole matrix, not a combination of earlier component results. The source inputs
stayed frozen throughout this cohort. This status update follows that failed
cohort and is not retroactively included in its source freeze.

The candidate and stage-20 image are both **12,508,672 bytes** (11.93 MiB),
**74,240 bytes below 12 MiB**, SHA256
`7661e813af4deb0107f0798f9f1d8760ecf58ffb2c0d1087027220fa488cc76f`.
All twenty generations pass; generations 2–20 are byte-identical. The original
compiler guards remain unchanged. The full qualifier completed without timeout
or aggregate-memory termination; its peak working set was 21,250,048 bytes.

Authoritative failed-run records are `build-output/q90/workflow.json`,
`build-output/q90/qualification/qualification.json`, and
`build-output/q90/bootstrap/bootstrap.json`. No qualification, release or
commit/push authorization follows from the under-goal size or bootstrap result.

The thirteen failed gates are:

- `content-copy-alone`: native retained offline isolation/cleanup provider is
  still unported; administrator-capable positive execution also remains needed.
- `test_frontend_publication`: the two-partition corruption helper incorrectly
  assumes the 32-partition minimum header size; it rejects a valid smaller bundle
  before attempting the retained authenticated reorder test.
- `reproducible-packages`: the complete stored source archive exceeds the
  native port's 64 MiB whole-archive reader cap; whole-archive buffering also
  exceeds the retained 64 MiB verifier working-set limit. Review of the original
  `verify_sh28_packages.py` confirms that it streams archives and imposes no
  64 MiB archive-file limit. The current fix keeps the existing legacy CLI cap,
  adds a separate streaming source-package verifier using the bounded 512 MiB
  native file reader, and retains the 64 MiB working-set guard, 16 MiB member
  cap, stored format, full membership, metadata, CRC and authored-byte checks.
  No required source file is omitted. This change is not yet qualified.
- `sh37-libraries`: two generated cleanup-safe fixtures no longer match their
  legacy runner bindings. Exact reviewed migrations and original authorities
  must be retained, rather than disabling fixture authentication.
- `reference-examples`: absent optional stdin is read as a required JSON string,
  poisoning shared manifest validity before guide validation. A separate native
  root-fix probe passes all 32 examples and all three guides; that fix is not in
  this candidate and cannot change its failed result.
- `sh37-generator-tests`: the source-bound checker rejects legitimate
  project-relative SDK paths. Containment-aware normalization must preserve all
  source checks and the original per-file bound.
- `sh38-scripting`: 151/173 observations pass. Public native/core rejection paths
  leak private compiler records to stdout despite correct stderr diagnostics.
- `sh38-utilities`: both ABI-harvesting modes stop after the eight successful
  127-byte overlap trials. Remaining emitted-copy discovery/reachability and the
  source-built first-party verifier helper need correction; all 64 ABI assertions
  and the single-executable implementation boundary remain required.
- `sh38-contract-tests`: 140/141 cases pass. The remaining controller-ordering
  test searches old implementation text instead of exercising the fresh-worker
  boundary. A genuine retained ordering regression is still required.
- `sh39-generator-freshness` and `sh39-source-registration`: isolated-copy input
  identity setup fails after 1,825 copied files, invalidating downstream mutation
  cases. This is not a successful freshness/registration qualification.
- `sh39-dependency-closure`: maintained foreign workflow/caller migration and
  explicit independent-oracle/first-party-driver review remain unfinished.
- `sh39-foreign-runtime-unavailable`: isolation setup fails after 777 source
  copies, before any of its eleven observations execute. No successful absence
  of foreign-runtime dependency is claimed.

Native cache recovery now passes all **111 assertions / 36 commands**, and cache
retry passes **21 assertions / 6 commands**, in this complete cohort. Worker
fallback and all 28 fault variants also pass. All eleven ordered native refresh
stages passed before building the candidate. A separate native release-intent
acquisition prototype passes 27 actual CLI cases, but is not embedded in v90.
These are useful results, not SH-39 closure. Further integration requires a new
refresh, build, source freeze and the entire matrix on that exact image.

## Current compiler/tooling checkpoint

The v88 diagnostic workflow was interrupted after 47 fresh component executions:
43 succeeded and four failed. Its twenty-generation bootstrap is byte-exact,
but there is no complete qualification certificate. The preserved cohort is
`build-output/q88/`; its compiler is 12,514,304 bytes with SHA256
`83f48d8b539670d7233aeaa8b79fd081ddf9c9a3fa6dbe137fa58a25174e96e5`.
The controller remained near 7 MiB working set instead of accumulating suites.

Follow-up source integration addresses the actual failures without changing
compiler budgets: correct status/out cleanup in the COM example; DCE-aware,
image-bound worker-function locations and both admitted call encodings; and
two-phase mixed-cache merging instead of three simultaneous full code buffers.
The required matrix remains exactly 87 groups, including the unresolved legacy
offline check. No new security feature is part of this work.

Static-count bridge specialization and owned decoder-failure handling are also
integrated. The v89 development image is 12,493,824 bytes, 89,088 below the goal,
SHA256 `ff798087d640f92fa4a3ed9a54b1f04e2b689ea271289337503d4278d53d7345`.
Its 34 actual ABI argument checks, two checked rejection actors, decoder/controller
contracts, five live worker locations and native partition CI contracts pass.
That is not full qualification; regeneration and combined gate rechecks remain.

The native source-partition CI caller now replaces its foreign workflow body.
An earlier prototype passes both historical bootstraps and all eleven guarded
pairs on the eligible SH27 source cut, with exact object/image identity. Current
SH39 sources remain incompatible with that experiment's original SH25 seed;
this is retained as a real rejection, not bypassed by disabling validation.
Other workflow/release migration and qualified hosted-input admission remain open.

## v82 full-run failure and current integration

The v82 image is 12,564,480 bytes (18,432 below the 12 MiB goal), SHA-256
`f5f5f3c3f27d82da3bee2a39e2c033c3e13530c61ea1b2255bcce5658be37880`.
`build-output/sh39-dev/workflow-v82b/bootstrap/bootstrap.json` records twenty
identical generations of that exact image. The subsequent complete workflow
did **not** pass: its qualification controller exceeded the unchanged 64 MiB
working-set limit at 68,644,864 bytes. No qualification certificate was written.
Core differential 359/359 and hosted differential 134/134 passed in that cohort;
script CLI failed, and these component observations do not close the matrix.

A separate twelve-cycle inventory/freeze diagnostic remains stable at roughly
6.6 MiB private bytes between cycles. It does not demonstrate that other gate
lifetimes are correct. A sequential-gate memory diagnostic is in progress.

Current source integration sets `CREATE_UNICODE_ENVIRONMENT` for every custom
UTF-16 child environment, preserves failed-launch error codes in retained rows,
and extends the existing Unicode capture regression to a real child environment.
The source-inventory checker now normalizes project-relative paths and applies
the same explicit output-namespace discovery policy as the generator. Explicit
contract members remain required, including members inside an output namespace.

The frame-addressing prototype centralizes physical RSP slot operands and uses
a shared 1664-byte RBP bias, covering the first 32 eight-byte local slots with
signed disp8 addressing. Its 192 byte contracts and focused runtime checks are
component evidence only. Native `verify-local` and cache-portfolio JSON transport
are now integrated in source; their prior prototype passes do not qualify the
new combined image. Regeneration, same-image tests, full workflow and migration
closure remain required.

## Active follow-up (not qualified)

Real CLI rechecks on v86 pass content-cache-coff (5250 ms, 31,641,600 peak
working-set bytes) and worker-resources (96,110 ms, 21,028,864 bytes). The earlier
custom diagnostic main did not dispatch their internal worker commands; its
exit-64 rows are not product regressions or qualification evidence.

The retained copy-alone offline provider remains missing. This local session is
not an administrator token. An ignored AppContainer diagnostic is not admitted:
it neither passed its asynchronous network probe nor preserves the required
effective ActiveStore/firewall-profile/enforcement/lifecycle assertions. The
canonical gate still fails explicitly; no alternative sandbox waives it.

The native dependency census after the cache CI caller migration reports 272
CONVERT entries and 233 foreign/shell lexical line candidates across 20 workflows.
Six workflows have zero candidates, including the native central workflow.
Audit integrity and unchanged-input checks pass, but closure is **FAIL**.
No classifications were silently changed to reduce these counts.

The v86 integration image is 12,514,304 bytes, 68,608 below the goal, SHA-256
`b15a0aa65536f70c6a4531d4004f49ec537761822a1677801d3aab83fdede1d2`.
It reproduces byte-for-byte in a diagnostic self-build. Ordering large cache
bundle/frontend/image lifetimes gives a traced peak working set of 56,475,648
bytes, versus the earlier v84 guard failure at 68,341,760 bytes. The trace is
diagnostic, not a twenty-generation certificate. Controller receipt/profile
contracts pass. The fresh-process full-matrix path still needs its actual run.

On v83 (12,498,432 bytes), script CLI passes 22/22, the capture contracts include
a real UTF-16 custom environment, codec checks retain 12 old plus 269 ASCII85
cases, and the compiler runtime group passes all six live groups plus its
internal contracts. Native archive/CLI tests pass 48/48; release-set/CLI tests
pass 39/39 after correcting a test-only Windows separator assumption. The
first new archive CLI test run was aborted for a missing loop increment and
is retained as ABORTED, not a pass. These results do not transfer to v86 or
replace full qualification, regeneration and dependency closure.

The v76 twenty-generation run completed: all twenty images are 12,557,824 bytes
with SHA-256 `f9a5e7bb30f53b4774725b5a543ec1bc4a6ded47a40f649d3ff84f33ae4610de`;
generations 2–20 are byte-identical under the original compiler guards.
The subsequent matrix failed the two SH37 ownership fixtures and was stopped;
there is no complete same-image matrix certificate. Their negative-call fixtures
now handle unexpected success by closing/destroying initialized owned outputs.
The compiler's ownership requirements are unchanged. Independent normal and
unexpected-success repros pass; the first complete v77 component attempt hit its
outer 300-second development timeout after 357/359 rows, so is not a pass.

Source-freeze hashing now uses the existing accelerated digest with its exact
portable fallback instead of always running the portable byte loop. The isolated
full freeze dropped from 25,266 ms to 1844 ms with byte-identical inventory JSON.
The v77 image is 12,561,408 bytes (21,504 below goal); its expanded freeze checks
pass, including four portable/accelerated boundary comparisons and same-length
large-file tamper/restore controls. This does not transfer v76 bootstrap evidence
to v77 or a later image.

Release-set CLI integration and denser resource literals are in development.
The intermediate v78/v79 images still contain the old base64 resource cohort and
are above goal (12,615,680 / 12,623,360 bytes). Neither is a qualified candidate.
Only a rebuilt regenerated image may establish the resulting size and full pass.

The regenerated v80 image is **12,554,752 bytes**, **28,160 below goal**,
SHA-256 `ae83a299d95e675ea5c6499678a9117cc75ea45312151aacd09331b8f4a05c7c`.
Its guarded build passes (40,703 ms; 66,310,144 peak working-set bytes).
The ASCII85 producer retains all 164 resources and their original 830,655 packed
bytes/hashes, reducing stored literal bytes from 1,108,424 to 1,039,450.
The twelve original codec checks plus 269 ASCII85 contracts pass in 32 ms.
The native release-set test program, built against current compiler sources,
passes **39/39**, including 26 real v80 `tool release` CLI calls, in 1235 ms.
All ordinary compiler guards remain unchanged. The older partial test project
failed due to obsolete helper dependencies; that failed build is retained.
These are component observations, not the complete matrix or migration closure.

## Current integration checkpoint (v76)

The refreshed v76 image is **12,557,824 bytes**, **25,088 below 12 MiB**,
SHA-256 `f9a5e7bb30f53b4774725b5a543ec1bc4a6ded47a40f649d3ff84f33ae4610de`.
Its guarded build passes (36,515 ms; 61,988,864 peak working-set bytes).
Unlike v75, it contains the regenerated 164-resource cohort: 2,546,194 decoded
bytes, 830,655 packed bytes and 1,108,424 encoded literal bytes. The new bundle
increases the executable by 217,600 bytes; the actual remaining headroom is
25,088 bytes, not the earlier v75 margin.

The complete native SH38 contract group passes on this exact binary:
**141/141 cases, zero failed rows**, 127,641 ms and 31,629,312 root peak
working-set bytes. This includes the real read-only packaging positive and
negative checks and the exact 64 top-level plus 77 nested retained identities.
No Python test runner is invoked. The component certificate is not the final
87-group qualification or the twenty-generation proof.

Native reference, resource and registration generation is complete. All three
read-only freshness checks pass after the final topics-binding pass; the full
reference check takes 118,672 ms with 53,886,976 peak working-set bytes. The
topics pass updates the manifest's raw bundle/project bindings without changing
the resource rows; resources remain byte-identical and their CHECK still passes.
All compiler source units are registered. Actual remaining legacy callsites,
bootstrap admission and dependency migration are still open; they cannot be
closed by this component result. The full workflow is the next execution gate.

## Earlier integration checkpoint (v75)

The v75 image is **12,340,224 bytes**, **242,688 below 12 MiB**, SHA-256
`2568d0ef926507cb42cd8c098ca216891af7f6f829b45e2ca17ffa43c0b16d23`.
Its guarded build passes (34,782 ms; 61,145,088 peak working-set bytes).
The expanded runtime group passes on that image (8344 ms; 21,770,240 root peak
working-set bytes), including all 48 store-forwarding, 156 frame-encoding,
shared-runtime-boundary and canonical-discovery contracts.

The old store-forwarding pass matched only an eight-byte RSP instruction. That
silently missed the compact RBP encodings. It now consumes explicit emission
metadata, still requiring a fresh final scalar store, the exact result slot,
unchanged code position and the existing basic-block barriers. The second
compiler generation saves 185,344 bytes. Tests reject stale stores, intervening
instructions, wrong results, unsupported operations and cleared block state;
both compact and based frames and high registers are covered.

All six remaining unregistered compiler source units are registered; that
structural integration does not make their unexposed release operations
available or qualified. The docs, SH37 and SH38 YAML entry points now route to
the native reusable workflow. Other active legacy call sites and bootstrap
admission remain open. No unported first-party verifier is reclassified as an
independent oracle or silently retired by these changes.

The v71 reference run correctly rejects an in-flight command-source change.
The first v72 reference attempt is explicitly aborted after the membership
audit, not recorded as a pass. Generated freshness, a quiet current contract
rerun, twenty generations and the complete 87-group matrix still remain.

## Earlier integration checkpoint (v71)

The v71 image is **12,520,960 bytes**, **61,952 below 12 MiB**, SHA-256
`ad6912d85338c107f723d7ae0f8c930b6db6e1b358dc5ca11d2c1fd94cd7b2a9`.
Its guarded build passes (36,656 ms; 61,317,120 peak working-set bytes).
This is not final qualification.

The complete native SH38 contract runner is now registered, including all 64
top-level retained identities and the 47 diagnostic plus 30 memory subcases.
The earlier v65 run executes all 141 retained cases: **139 pass, two fail** on
packaging freshness/isolated-copy admission. All diagnostic, memory, actual
wide-copy ABI, compiler-receipt tampering, filesystem protocol and network-profile
contract cases pass on that image. Its four failed report rows remain failures;
no gate pass is claimed or transferred to another image. v65 is also 96,768
bytes above the size goal and is not an eligible final candidate.

Size reductions target emitted duplication rather than removed functionality:
bounded frame-slot encoding, shared path joining (156,160 bytes across v66/v67)
and shared checked file writing (41,472 bytes across v69/v70). These remain
inside the executable, including append/exclusive behavior and error handling.
v67 exposes a real COFF parser inconsistency: its old 4096-byte helper bound
disagrees with the existing 8192-byte emitter bound. The parser, emitter and
validator now share one bound; v70 passes the full compiler-runtime group,
including actual PE and long-path module-COFF execution (8343 ms; 21,778,432
root peak working-set bytes). v71 adds explicit boundary and canonical-discovery
contracts; their results are not assumed from v70.

Registration also rejects legitimate `../../standard_library` project members.
The correction normalizes paths relative to their project directory and still
rejects traversal outside the source root, absolute/drive paths and malformed
members. Registration discovery and read-only isolated copies share an explicit
output-namespace policy, while explicitly declared files remain required even
inside those namespaces. The whole-qualification source freeze is not narrowed.
Freshness publication, complete current-image contract rerun, actual workflow
migration/admission, twenty generations and the entire 87-group matrix remain
open. No SH39 completion, commit, push or release is claimed.

## Earlier integration checkpoint (v60)

The v60 self-contained image is **12,500,480 bytes**, **82,432 below 12 MiB**,
SHA-256 `d783d83a1ecf6cf05fa90a9209f78c4107b22f656d39a9acd3c1c1974c527fc9`.
Shared UTF-8 conversion reduces repeated native code by 67,584 bytes across the
v59/v60 compiler generations. PE and module-COFF use the same embedded helper;
no extracted runtime, shell, interpreter or helper executable is a dependency.

On that exact image, the expanded runtime group passes, including 36 compiler
observation contracts, four library report protocol groups, machine-profile
contracts and two bounded source-syntax failure replays. The real long-path
COFF regression now emits and reads objects beyond the legacy Windows path
limit while keeping logical manifest paths unchanged. Earlier v54/v58 failed
builds remain failed observations, not qualification evidence.

The v60 frozen producer reproduces the image byte-for-byte under the original
guards (37,594 ms; 55,611,392 peak working-set bytes). Its complete SH-38 data
group passes all 62 observations (209,750 ms; 20,987,904 root peak working-set
bytes). The same image passes all 73 network observations with an explicitly
selected machine profile, eight hash-bound fresh compiler observations and
artifact/source/profile bindings (252,109 ms; 30,687,232 root peak working-set
bytes). These are component observations, not the 87-group certificate or the
required twenty-generation lineage. The earlier 27-observation binary result
belongs to v58c and is not transferred to v60.

A separate development harness passes twelve additional retained matrix and
resource contracts, including byte-preserved full resource snapshots and
missing/duplicate resource rejection. It is not the product image and does not
qualify the unfinished SH-38 contract gate. Remaining contract assertions,
actual workflow call sites/admission, generated freshness, the final source
freeze, twenty generations and all 87 groups on one image are still open.
Work after v60 introduces stricter seven-program input/case distribution checks
and honest failure-scope reporting; it requires a new integrated build and
fresh verification. No milestone closure, commit, push or release is claimed.

## Earlier CI checkpoint (v52)

The v52 full product is **12,406,272 bytes**, **176,640 below 12 MiB**,
SHA-256 `4885ffd9cf3518af8a829cb67c6375b6a777ce26152e609e151dce8f69844170`.
Its ordinary automatic-chunk build passes unchanged guards (19,485 ms;
61,714,432 peak working-set bytes). This is a build result, not a whole-matrix
certificate or the required twenty-generation lineage.

The complete v47 network component passes **73/73 observations**: 72 functional
observations and a 30,016 ms active load with 2,000 connections, 1,590,490 exact
binary64 latency observations and p99 23.1062 ms. The raw sample file is
12,723,920 bytes. Peak server private bytes are 57,286,656 and working-set bytes
32,153,600. An earlier v46 run failed because the native load actor had no CLI
dispatch entry; that failure is preserved. These v47 results are not transferred
to later images.

The complete v50 **62-case data gate** passes with the explicitly supplied,
byte-identically reproduced frozen compiler project. Allocator/cache probes no
longer silently build against the live canonical project. Its component run is
155,969 ms at 20,865,024 peak working-set bytes; child guards are unchanged.
The v48 binary gate also passes, exercising the new bounded fixture producer.
These are separate exact-image observations, not an assembled certificate.

The runtime suite now includes 31 latency/file-stream checks and the independently
inventoried **30 retained memory-helper contracts plus their enclosing suite**.
The v48 runtime component passes these additions. Streaming file hashes compare
the OpenC SDK implementation against Windows CNG and a known empty vector;
padded files use at most 1 MiB per write; PE section counts read only six bytes.
Actual temporary-file deletion, I/O failures and caller-error cleanup are tested.
OpenC controllers propagate error statuses/early returns rather than Python
exceptions; the port tests scope release on that actual control path.

The v51 CI parser passes its original 43 negative/nine positive contracts and
20 new native-gate request contracts. Actual declarative freeze and hash-pinned
runtime-gate requests pass, while a wrong compiler digest fails before child
launch. Every receipt explicitly declines whole-matrix qualification. Complete
adjacent `.github` inputs now enter the source freeze; owned-fixture tests catch
workflow, local-action and helper-script mutation/deletion. The actual workflow
call-site migration is still partial. The broader SH-38 contract port, remaining
callers, generated freshness, final freeze, twenty generations and the entire
87-group same-image matrix remain open.

The pinned SH-27 retention comparator has been restored from the official v1.0.1
standalone package, with both archive and executable hashes checked before use:
8,189,952 bytes, SHA-256
`7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5`.
It is a separately named historical comparison input, not a product dependency.
No new retention result is claimed by restoring it.

## Compiler/runtime and network-storage integration (v45)

The v45 complete product is **12,255,232 bytes**, **327,680 below 12 MiB**,
SHA-256 `f53a980fbf08e1068488b58948dd09671a4ec63463a8542fd871de7f1abae942`.
Its automatic-chunk self-build is byte-identical (19,390 ms; 61,149,184 peak
working-set bytes with unchanged guards). Its compiler/runtime gate passes the
six original runtime cases, twelve graph/eight original memory contracts,
28 branch-layout/two diagnostic-sink/six exact-lexer-storage contracts, three
ordered diagnostic replays and **22 native latency/stream contracts**. Evidence:
`verify-v45-runtime/component.json` and `self-build-v45-traced.json` under
`build-output/sh39-dev/`. Its SDK-aware declared-input snapshot also passes;
this is not the global immutable source freeze.

The embedded network actor now records every binary64 millisecond observation
in a bounded 32 KiB-buffered file, without the previous four-million-sample cap
or integer-microsecond rounding. Exact radix-selected percentiles are checked
against an independent heap-sort test oracle. Tests include random finite bit
patterns, subnormals, adjacent/extreme values, negative-zero normalization,
invalid-input atomicity, repeated summaries/appends, actual read/write failures
and scope cleanup. The response parser retains coalesced leftovers and is tested
with fragmented headers/bodies, malformed replies, EOF and header limits.
The full machine-bound 2,000-connection network gate still needs fresh execution;
these storage/protocol checks do not substitute for it or the remaining memory
helper contracts. New temporary-file and maximum-pair regressions are being added
after this checkpoint, so they are not attributed to v45.

## Embedded differential memory fix (v43)

The complete v43 executable is **12,191,232 bytes**, **391,680 below 12 MiB**,
SHA-256 `f4516669872936d943fd6942b89ea130f3f32b9174cb5277f20c8412d85d2fd4`.
Its embedded differential gate and strict adapter pass all **359 retained cases**,
including the coverage inventory, in 270,609 ms. Peak working set is
**39,989,248 bytes** under the unchanged 67,108,864-byte guard. Evidence is
`build-output/sh39-dev/verify-v43-core/component.json`; the bound fresh gate report
has SHA-256 `ad48b733361a2af9cdcab69d1fc9362c770f17dcd7628e352678ed6abfa4899b`.
This is one complete component, not the whole-matrix qualification.

The earlier embedded v41 and v42 runs failed the outer working-set guard;
their partial rows are not passes. The root fix replaces per-node heap
allocations with stable bounded slabs, releases inventory source bodies after
tokenization, and hashes raw artifacts without retaining copies. The preserved
RBP local-frame design supplies the size reduction needed to embed the port.
The v41 semantic, cleanup, ABI and runtime component observations remain specific
to that earlier binary; they are not transferred to v43. The remaining contract
port, workflow migration and exact-image qualification are still open.

## Native differential-port development observations

The v31 complete compiler executes all **359 retained differential cases**
(343 catalog/supplement cases and sixteen REPL sessions) successfully through
the native development runner. The separately executed native coverage analysis
reports no gaps across **466 rules, 34 IR operation names, required Hosted API
names, frontend runtime completions, diagnostic parity or warning parity**.
Evidence remains in `core-cases-v31b/report.json` (SHA-256
`67456a01a2a94c45aa3b100470e161fe895e4c9233b4789c801a4046de1a84ff`)
and `core-coverage-v31a/support-inventory.json` (SHA-256
`75834a77d004d5cbd0056baf82b18568442ffdca41f5505a055670d15d6bc390`).
Those development runners are separate executables, not the delivered product
or integrated qualification. Their child processes retain the original guards;
the complete 359-case execution has no outer memory measurement claim. An
earlier 300-second development wrapper timed out at case 337 and is not a pass.

The complete native differential gate, coverage inventory and strict report
adapter are now registered in the product. Before the v43 result above,
expanding the complete product exceeded the size goal: v39 is
**12,696,064 bytes**, **113,152 above 12 MiB**, SHA-256
`d268cb65052c0e2c2c1883a20c3914ec58790a6d941312afeb7ebb88fbff8539`.
Branch compaction, constant addressing and resource/constant sharing do not
alone close that deficit. That checkpoint predates the preserved
local-frame-register redesign and the v43 component evidence above.

The native SH-38 contract development runner now passes **70 cases and 95
observations** (`contract-diagnostics-v31b/report.json`): 23 of the 64 top-level
retained contracts, all 47 retained diagnostic units and fifteen additional
protocol assertions. The other top-level contracts and the complete 30-case
memory-helper suite remain open. In particular, the native network driver
used capped, rounded-u32 latency storage at that checkpoint; it did not satisfy
the retained uncapped binary64 spool contract. The later v45 integration above
replaces it, but does not close the complete 30-case memory-helper suite.

The first-party workflow migration, generated-resource freshness, final source
freeze, twenty generations and complete 87-group matrix on one exact
under-goal binary remain open. No commit, push or release is authorized by
these component observations alone.

## Earlier complete-image checkpoint (v29/v31)

A subsequent development image, `openc-v31.exe`, adds the lowering-scope
restoration described in `compiler-memory.md`. It is **12,495,872 bytes**,
87,040 below 12 MiB, SHA-256
`7fbbe5f50d47c0fa931c3bd0d0bc1050038724585b470f051e0caef4210260ee`.
It passes the augmented pointer/recursive-call regression that crashes with
v29. A native development harness built by v31 now passes all **47 retained
diagnostic-evidence unit cases**, their source-name inventory check, fifteen
additional protocol assertions and eight SH-38 fixture contracts (55 cases,
75 observations). Its evidence is `contract-fixture-tests-v29d/report.json`;
this harness is not a complete compiler image or qualification substitute.
The two remaining gate ports, workflow migration and exact-binary full matrix
are still open. v29's component results below are not attributed to v31.

The complete development image `build-output/sh39-dev/openc-v29.exe` is
**12,494,848 bytes**, **88,064 bytes below 12 MiB**. Its SHA-256 is
`7b100f3c3563eba254bb206300ded115f9d486abbfeb5702795f1ba2aaf9ed73`.
Its self-build from the same immutable `input-v29/openc.project.json` has the
identical hash. Self-build peak working set is 60,866,560 bytes; the unchanged
256 MiB private/Job and 64 MiB working-set guards pass. This is a development
fixed point, not the required twenty-generation qualification.

The same v29 image passes native conformance (278 cases), ownership (45), native
semantics (45), native outputs (14), the compiler/runtime contracts, and both
SH-38 acceptance-program modes (60 scenarios each). Its module graph gate
passes all 45 graph cases, with nested public Windows (24) and hosted parity
(134) cases. The hosted total retains the original 133 and adds an independently
asserted text/path utility case. Reports remain under `build-output/sh39-dev/`.

Root fixes include last-in-block validation before native branch fall-through,
conservative adjacent scalar store/load forwarding, and explicit compiler-owned
persistent entry lifetime for REPL resources. Ordinary ownership checks remain
enabled. Windows dialog probes use a never-activated private desktop.

The remaining unavailable ports are `core-differential` and
`sh38-contract-tests`; their unregistered development sources are not passes.
First-party workflow migration, generated-resource freshness, final source
freeze, twenty-generation lineage and the complete 87-group matrix on one
exact under-goal image remain open. No milestone closure is claimed. Earlier
checkpoints below describe their original images and are not rewritten.

## Complete-product self-reproduction checkpoint (2026-12-12)

**Still not qualified.** `build-output/sh39-dev/openc-v3.exe` and its actual
self-build output `openc-v3-self.exe` have identical SHA-256
`95425e1c8b6d0b868acc4112e7fed47df4bdc08a555d83aaede3c000ee7d7717`.
The self-build passes unchanged resource guards: 65,789,952 peak WS and
183,021,568 peak Job-private bytes (`full-selfbuild-v3.json`). The consuming
native worker merge and its eighth memory contract are integrated in this
complete image; the smaller development bridge is not the delivered product.

Actual size is **18,254,336 bytes**, **5,671,424 above the 12 MiB goal**, below
the 20 MiB revision warning. `.text` is 16,391,680 bytes and `.rdata` is
1,777,152 bytes (`size-v3.json`). Literal-array templates and bounded aggregate
zeroing are present, but do not close this size gap. No size pass is claimed.

Same-image development observations pass: 278/278 native conformance, 45 native
semantics cases, fourteen native output cases, the SH-37 language gate, all six
runtime programs, twelve live-graph contracts, eight memory contracts and three
ordered diagnostic replay observations. The runtime copy fixture additionally
checks text/Unicode/empty, signed, wide unsigned and floating literal arrays.
Reports are under `build-output/sh39-dev/` with `-v3` suffixes.

The current 87-group inventory still reports six unavailable ports:
`core-differential`, `hosted-differential`, `module-graph-windows`,
`sh38-programs-native`, `sh38-programs-script`, and `sh38-contract-tests`.
Saved but unintegrated source is not execution evidence. Maintained workflow
migration is partial, as documented in `migration.md`. Parallel agent work
stopped with workspace-credit errors; unfinished ports were not marked passing.
No twenty-generation lineage, final source freeze/full-matrix certificate,
milestone completion, commit, push or release is claimed.

## Earlier resumed integration checkpoint (2026-12-12)

`build-output/z28/sh39/initial/resume-integrated.exe` builds successfully from
the current canonical project with the native OpenC measure controller.
SHA-256: `dea9f5025acc8564c2020c096a5944448b6999e1abbc10555d637f45e5437b03`.
Size: 17,973,248 bytes, **5,390,336 above the 12 MiB goal**, below 20 MiB.
The build takes 26,391 ms; peak Job-private bytes are 188,186,624 and peak
working set is 66,961,408, within unchanged 256/64 MiB limits.

The retained SH-37 language and console component gates pass on that image.
All nineteen guarded process-capture contracts pass as well
(`initial/resume-capture.json`).
The runtime runner also passes all six cases, twelve live-graph contracts,
seven memory contracts and three ordered diagnostic observations. Evidence:
`build-output/z28/sh39/resume-language/`, `resume-console/`, and
`resume-runtime/`. These are **not full-matrix qualification**.

Cleanup scopes in the language/console runners now capture named owner
pointers, matching the supported scope-action grammar instead of placing
`reinterpret` expressions directly in deferred cleanup arguments. Full project
CHECK passes with no diagnostics (`initial/resume-check.json`).

The native size report (`initial/resume-size.json`) attributes 16,164,864 bytes
to `.text`, versus 1,725,440 to `.rdata`. Resource compression alone cannot
close the 5,390,336-byte target gap. Further size work must address generated
native code without omitting embedded tools.

Snapshot rejection was isolated to sandbox denial of parent-directory inspection
at `Documents`. The unchanged image successfully creates and authenticates a
675-unit snapshot when granted that inspection access
(`resume-input-unrestricted/snapshot.json`). Path safety rules remain unchanged;
precise diagnostics now identify the rejected guard. This component snapshot is
not a global qualification freeze.

Native conformance on the image fails at **276/278**, accepting
`invalid/ref_resource_whole_assignment` and `invalid/scope_destroy_early`.
Source corrections restore exit obligations for ordinary resource parameters
and deferred `destroy` reservation/double-discharge checking. Updated full
project CHECK passes (`initial/resume-updated-check.json`). A development-only
controller projection of the authenticated snapshot now passes **278/278**
conformance cases with zero infrastructure failures, including exact rejection
diagnostics for both regressions (`build-output/sh39-qualification-focus/dev-conformance2.json`).
Its controller contract fixture passes the added reference-runner mappings and
frozen-ledger negatives (`dev-controller2-run.json`); the build peaks at
64,462,848 working-set bytes under the unchanged guard. This reduced-entry
development projection is not the complete product, a replacement executable,
or full-product qualification. Artifact/copy-tamper integration execution remains
outstanding.

Subsequent full builds fail the unchanged 67,108,864-byte working-set limit,
including the authenticated snapshot build at 69,615,616 bytes
(`initial/resume-frozen-build.json`). The bounded diagnostic trace
(`initial/resume-memory-trace.json`) localizes the peak to native lowering:
70,025,216 peak WS, with 20,232,040 bytes of serialized output at its completion.
No memory limit was raised. The trace is diagnostic evidence, not qualification.
Additional qualification adapters and maintained CI callers are integrated in
source but still require execution. No bootstrap, full qualification, commit,
push or release is claimed for this checkpoint.

## Earlier 661-source development image

`build-output/z28/sh39/initial/consume-compare-2.exe`, 661 registered units.
SHA-256: `376cc84f00163eb51625ef028cd99737786cbd3b084ecc48f47c92004c24ca04`.
Size: 17,599,488 bytes, **5,016,576 above the 12 MiB goal**, below 20 MiB.
This remains a goal miss, not size-qualified completion.

The native v2 `consuming-full-input` snapshot verifies all declared copied
inputs before and after the copy. Buffered and consuming builds of that exact
snapshot pass unchanged 256/64 MiB guards and produce identical image hashes.
A further native reproduction is also byte-identical: 27,000 ms, peak WS
65,642,496 bytes (`consume-full-fixedpoint.json`). This is not a global source
freeze or a twenty-generation certificate.

The image passes all six runtime cases, twelve graph contracts, seven memory
contracts and three serial/parallel diagnostic replay observations
(`consume-full-runtime/report.json`). The newest memory contract verifies
actual in-place heap resizing, overlapping ten-to-six-to-two-MiB retained
patterns, stable pointers, allocator headers and balanced live-byte accounting.
Consuming linker input no longer coexists in full with the completed image;
the remaining peak occurs during lowering. See `compiler-memory.md` for the
measured comparison, including the absence of an overall peak-reduction claim.

The source set continues to change as remaining native workflow ports are
integrated. The complete matrix, native generator refresh, dependency closure
and twenty-generation lineage have not passed on this image.

## Earlier 636-source integration

`build-output/z28/sh39/initial/openc-ports9.exe`, 636 registered source units.
SHA-256: `38d9524542581a6e058fcdb35ccf5b3f58ddf925c29d266e1809a25cf49bc499`.
Size: 15,988,736 bytes, **3,405,824 above the 12 MiB goal**, below 20 MiB.
Native size reporting returns 2, correctly recording the goal miss.

The full build passes the unchanged 256 MiB private/Job and 64 MiB working-set
guards: 37,266 ms; peak WS 63,082,496 bytes (`ports9-build.json`). This is not
a source-freeze certificate or twenty-generation fixed-point observation.

Same-image observations completed:

- All 19 guarded process-capture contracts pass (`ports9-capture.json`).
- All 6 runtime programs, 12 linker graph contracts, 5 memory contracts and
  3 actual serial/parallel diagnostic replays pass (`ports9-runtime/report.json`).
- The 6 emitted runtime executables are independently SHA-256-identical to
  their earlier `ports5-runtime` counterparts, including module-COFF output.
- All 12 asset/codec commands pass, including 40 pixel/source observations,
  12 literal-codec cases, 7 compressor vectors and 3 schema/license rejections
  with no publication (`ports9-assets/sh39-assets-codec/report.json`).

The compiled inventory reports 16 complete first-party port implementations
and 68 component-runner mappings out of 87 required groups. These counts do
not assert that those groups passed. Nineteen groups still lack a component
runner in this image (`ports9-inventory/inventory.json`).

The additional memory correction releases four lowering-only lookup indexes
after successful native lowering, before artifact serialization. Their owning
pointers and context aliases are cleared; remaining type, aggregate and
parameter indexes keep their original lifetimes. Static late-use review and
the observations above pass. Complete cache/library qualification still remains.

The native paired-COFF benchmark also has development component evidence:
four real compiler runs, two byte-exact paired object/image comparisons,
bounded owned-payload cleanup, numeric-contract checks, and eight CLI rejection
checks. Its equal-image experiment correctly remains FAIL because not every
pair improves; no performance improvement or migrated CI controller is claimed.

## Earlier component image (superseded)

`build-output/z28/sh39/initial/openc-ports5.exe`

SHA-256: `755f88808c6652491d557813b652ed6ae4a4eb9fe1f6799c747a46273f003fc6`.

The image is 15,458,816 bytes: **2,875,904 bytes above the 12 MiB goal**,
below the 20 MiB revision warning. Native `tool size` correctly returns 2
for this goal miss. Most bytes are native code, not embedded resources:
`.text` 13,813,248; `.rdata` 1,571,840.

The build is supervised before execution with unchanged 256 MiB private/Job
and 64 MiB working-set limits. Its build observation reports 163,139,584
sampled private bytes, 164,556,800 peak Job-private bytes, and 64,270,336
peak working-set bytes. See `ports5-build.json` in the same evidence directory.

Actual same-image component observations:

- All nineteen guarded process-capture contracts pass (`ports5-capture.json`).
- Six compiler/runtime programs, twelve linker graph contracts, four memory
  contracts, and three real serial/parallel diagnostic replay observations
  pass with unchanged image identity (`ports5-runtime/report.json`).
- Native SH-39 reference-contract production passes (`ports5-contracts39.json`).
- The nine-command asset baseline passes forty original pixel/source/bounds
  goldens, twelve literal-codec cases and seven compressor vectors
  (`ports5-assets2/sh39-assets-codec/report.json`). The current source adds
  three mandatory descriptor-rejection observations, requiring a new build
  and complete twelve-command rerun before that group can be enabled.

Full reference generation/checking, remaining verifier ports and their
integration, active workflow/dependency migration, twenty native generations
with the generations 2–20 fixed point, and the complete 87-group matrix on
one final image remain required. The development-image observations above
must not be assembled into a final qualification certificate.

## Historical integration failures

The then-current source set had 633 registered units. The `ports5` image contains
an early-worker-buffer-release defect: its destructor retained a dangling
pointer, so final cleanup could free the same allocation twice. Do not use
that image as an admitted producer. The source correction nulls the pointer
and requires a fifth memory contract; the new live protocol is
`native-live-validation-12-memory-5-ok`.

A 581-unit development projection produces `openc-merge-fixed.exe`, SHA-256
`b7fa48849f2a73e66a15291ed3f9824565148fbe70df49e72fc4ed28c53db6b4`,
15,046,144 bytes. Its actual five-memory-contract live probe passes. This
projection is a development bootstrap bridge, not the complete product or
a qualification snapshot.

The complete 633-unit build with that corrected producer still fails the
unchanged 64MiB working-set guard: `ports8-build.json` records 68,055,040
bytes, versus 67,108,864 allowed. Earlier `ports7-build.json` records
71,024,640 bytes with the older producer. Neither failed build is admitted;
those failures remain failures. Subsequent lifetime corrections and measured
661-source successes are recorded above; no resource limit has been raised.

The maintained workflow migration is also incomplete: the reviewed census
has 272 CONVERT entries and nineteen legacy workflow YAMLs still invoking
foreign scripting implementations. Newly authored native runners alone do
not retire those callers. Full reference generation failed correctly when
five command-parser bindings changed during generation; the new producer
adds preflight and per-path drift diagnostics rather than suppressing drift.
