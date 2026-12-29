# Native release automation

## Boundary and current readiness

Release implementation lives in `compiler/selfhost/source/sh39_release*.p`
with native dispatch and CI integration. Historical release intents and
certificates remain unchanged. No GitHub publication, tag, draft, upload or
remote deletion is performed by this development work. Explicit read-only
acquisition can consume a transient credential; it is never retained in evidence.
All original first-party foreign entrypoints remain CONVERT until their complete
replacement and maintained callers are actually migrated.

## Native immutable public-release audit

`openc tool release-public --output=FRESH_DIRECTORY` implements the retained
v1.0.0 public verifier in OpenC. It resolves the real tag, permits only a final
non-draft release, authenticates the original pinned record hash and commit,
requires all fifteen exact asset names, compares API sizes/optional digests,
streams every asset in at most 1 MiB blocks, and checks actual bytes/SHA256 and
nonrecursive checksum coverage. The 48,681,989 downloaded bytes are not retained
as redundant payloads; the output contains bounded JSON evidence.

The transport names Windows WinHTTP explicitly, uses TLS 1.2 with ordinary
certificate validation, rejects HTTPS downgrade, limits redirects to five,
has bounded network waits and elapsed-time checks, and never reads credentials.
Inputs start only at the two fixed GitHub hosts; metadata cannot select an
arbitrary download URL. JSON is capped at 4 MiB and assets at 512 MiB with exact
record-derived bounds. An existing destination is never replaced. Failed
partial owned downloads are removed. `transport.json` exercises an actual
oversized HTTPS response and actual HTTP 404 in addition to policy and
sentinel-preservation negatives; any failed check fails the audit.

`tool ci` operation `releasepublic` executes this same-EXE command inside the
normal pre-resume Job guard (256 MiB private/Job, 64 MiB working set) with a
900,000 ms whole-operation deadline. The maintained post-release workflow
uses this declarative request and retains both transport and verification
reports. Its qualified-input registration is still pending. Local v111 CI
execution passes all transport checks and all fifteen real assets; it is not
an SH-39 completion or hosted-workflow certificate.

The separate `openc tool release-public-contract` runs offline release/header,
duplicate/name-set, digest/size/URL and untrusted-input policy regressions.
These are also mandatory in the full compiler-runtime gate. Neither command
publishes or authorizes a release. Authenticated hosted-evidence acquisition,
candidate assembly and owner-authorized publication remain separate migration
work, not capabilities implied by this read-only verifier.

Current native units:

- `sh39_release_json.p`: strict object/key/count/integer checks and binary64
  parity-bound comparisons, without a new FFI or a duplicated float parser.
- `sh39_release_evidence.p`: exact production/scaling lane/tool/sample rules
  and all 13 module reports, strict20 and nine-check native package identity.
- `sh39_release_policy.p`: 1.0.0/1.0.1 intent policy, functional-source path
  policy, only-G1..G19-to-G1..G29 schema extension, release selection and
  publication-state/gate-header policy. These are validators, not independent
  acquisition of Git/GitHub provenance or publication authority.
- `sh39_release.p`: real local request execution and
  `unsafe i32 sh39_release_command()` for the parent to dispatch from
  `openc tool release --root=ROOT --request=JSON --output=FRESH_DIRECTORY`.
- `sh39_release_io.p`: incremental Windows CNG SHA-256 with the existing portable
  SHA compression fallback, 1 MiB file reads, exact size bounds, fresh binary
  writes/copies, no-overwrite checks and an all-file/reparse-rejecting walker.
- `sh39_release_set.p`: exact 15/16-name directory, record/header/gate,
  artifact-byte/digest, duplicate/self-inclusion, checksum-order and
  nonrecursive SHA256SUMS verification. The local verifier is implemented;
  asset assembly is now implemented internally; the authenticated candidate caller
  and publication operation remain pending.

## Native deterministic assembly and regression boundary

`sh39_release_assembly.p` implements the retained fifteen-file v1.0.0 and
sixteen-file v1.0.1 candidate assembly layouts. It copies the six direct
authorities and seven native release outputs, creates sorted nonrecursive
checksums, and writes the candidate record with no authorization timestamp,
no publication timestamp and `released: false`. Every copy uses bounded
streaming hashes and exclusive destination creation. Source byte/hash bindings
are checked again after the independently implemented publication-set pass.

Evidence ZIP creation uses an exclusive native handle, 1 MiB I/O blocks,
stored members, Unix 0644 metadata and the fixed 1980 timestamp. UTF-8 names
carry the proper ZIP flag. Members in any `downloads` path segment are excluded.
The evidence writer admits 64 MiB per member, 4,294,967,294 bytes per archive
and 262,144 files. It sorts names once, spools the central directory and emits
ZIP64 entry counts. It rejects reparse points and removes only its owned
partial archive on failure. Release I/O uses prepared long Windows paths.
The ordinary hosted reader retains its separate 512 MiB / 30,000-entry limits.
Those are explicit native-writer budgets, not rewritten historical certificate
limits or a claim that the entire acquisition/assembly/publication contract has
already been migrated.

`openc tool release-assembly-check ROOT FRESH_OUTPUT` exercises 52
embedded synthetic-fixture regressions, including both deterministic layouts,
binary/Unicode/empty archive members, CRC/SHA round trips, deep Unicode paths,
existing-output preservation, over-bound cleanup, missing/tampered payloads,
invalid identities and changed source bindings. The required CI-controller gate
includes this suite as an additional obligation; no existing case is removed.
The assembly routine is used by the native candidate controller below.
Its synthetic records are test subjects, not claims
that any real release gate passed. No authority is retired or release workflow
declared migrated by these tests alone.

## Native HTTP and hosted acquisition

`sh39_release_http.p` and `sh39_release_api.p` use Windows WinHTTP directly.
Windows system TLS, networking and Git (for revision comparisons) are explicit
operating-system/tool dependencies. No GitHub CLI, interpreter, extracted tool
implementation or second verifier executable is required. Automatic cookie and
ambient authentication are disabled. Bearer credentials may only target the
GitHub API/upload hosts with redirects disabled; archive redirect requests drop
the credential before the separate allowlisted HTTPS transfer. Owned UTF-8 and
UTF-16 credential/header buffers are wiped before freeing. Neither credentials
nor signed redirect URLs are written to receipts.

`openc tool release-api-check --output=FRESH_DIRECTORY` exercises a real anonymous
repository response, actual rejection of an intentionally invalid bearer token,
and a real 302 Location without automatic forwarding. It reads no credential
environment and sends no mutating request. The internal policy also rejects
invalid host/path/header/body/deadline shapes. JSON request bodies are bounded
to 4 MiB. Release-asset upload uses a separately admitted, locked and prehashed
file with bounded streaming writes, not a whole-payload allocation.

The `collect-hosted` operation accepts this required request shape:

```json
{
  "schema": "openc.sh39.release_request.v1",
  "operation": "collect-hosted",
  "qualification": "@repository/.github/release-evidence/v1.0.1/qualification.json",
  "qualification_sha256": "EXACT_64_LOWERCASE_HEX_DIGEST",
  "authenticated": true
}
```

Execute it with `openc tool release --root=ROOT --request=JSON
--output=FRESH_DIRECTORY`. Authenticated mode requires a nonempty valid
`GH_TOKEN`; missing/invalid credentials fail closed, never retry anonymously.
Explicit anonymous mode ignores that environment variable. The executing image
and exact qualification input are rechecked before a successful receipt.

All five artifacts must be distinct, with two independent production attempts,
two independent module attempts and one representative proof. Before downloading,
the actual attempt and artifact metadata must agree on source/run/attempt,
completed success, digest, name, byte size and non-expiry. Functional source
differences are checked with Git using the retained protected-path policy.
Archives require an exact declared length and SHA-256, at most 512 MiB and
30,000 entries. The ZIP preflight rejects traversal, unsafe Windows names,
symlinks, overlapping ranges and malformed local/central metadata. Evidence is
streamed with CRC and SHA checks, at most 64 MiB per retained member and 256 MiB
expanded per artifact. Case-insensitive JSON/log/text extensions are retained;
malformed JSON remains raw evidence but cannot satisfy a proof. Missing or
ambiguous report basenames fail. Existing destinations are never overwritten.
Raw downloads remain under `downloads/`, excluded from deterministic evidence
assembly. Production/scaling sample counts and all thirteen module reports are
validated by the retained native validators, not status-only placeholders.

`openc tool release-hosted-check ROOT FRESH_OUTPUT` now embeds 75 positive and
negative tests, including actual ZIP extraction, CRC checks, mixed-case filters,
ambiguous reports, malformed raw evidence, collision preservation, diagnostic-only
lanes and read-only cache checks. The v138 development image passes all 58 and
all 323 release-contract cases. Earlier v132 passed the original fifty, 101
release-contract cases and fourteen assembly cases. These observations do not establish that the
five real hosted artifacts were retrieved successfully or authorize publication.
See [the native controller](release-controller.md) for candidate integration,
approved-artifact acquisition and publication implementation status. Legacy
workflow callers are not retired by component observations.

The optional sixth key `cache_directory` names a normalized product-root-relative
directory containing `<artifact_id>.zip`. Each existing entry is copied
exclusively and stream-checked against the live artifact's declared byte count
and the qualification's SHA-256, with a final streaming source check. A bad
existing cache entry fails closed without downloading over it. Missing entries
may be fetched into the fresh output's `downloads/` directory; the input cache
is never modified. The compiler-image hash helper is not used for large archives.

Use the same shape with `operation: "fetch-hosted"` for one-time authenticated
acquisition. It authenticates source/attempt/artifact metadata and exact archive
bytes, but does not extract or validate report contents. The distinct schema is
`openc.sh39.hosted_release_fetch.v1`, with `artifacts_fetched`, per-artifact
`TRANSFERRED`, and final `FETCHED`, not a qualification PASS. Both
`report_content_verified` and `qualification_claimed` are false. A transfer
receipt is not content verification or candidate eligibility. Subsequent
`collect-hosted` requests use its `downloads/` directory as their read-only cache.
This separates token entry and large transfers from repeated local validation.

The v138 real read-only acquisition retrieves all five approved archives,
**788,678,589 bytes** total, with live attempt/artifact identities and exact
lengths/digests checked. Its final status is `FETCHED`, not a content or
qualification PASS. The transient authenticated child has exited. Complete
all-five content replay remains separate and can run from that cache without
another credential handoff. The v142 cached replay subsequently passes all five
real content proofs in **33,687 ms**, reading no credential environment and
retaining the original 256/64 MiB guards. Its exact executing-image hash is
`abab830aab479bb1e06f05cecf4d7654e97c51e3e07752255a337b25987e601b`.
That image also passes all 323 contract cases and 58 hosted regressions. These
are acquisition/content results, not candidate/publication or SH-39 completion.

The release stream now owns a CNG provider/hash handle for its complete
lifetime, feeds bounded chunks, finishes once, destroys the hash and closes the
provider before unloading the module. It never maps a complete archive or
relaxes the compiler-cache mapping limit. Provider setup failure retains the
portable implementation; a mid-stream provider failure fails the operation.
Both implementations are exercised against all ten pinned known-answer groups.
The API lifetime follows the documented [CNG hash interface](https://learn.microsoft.com/en-us/windows/win32/seccng/creating-a-hash-with-cng).

The original validator fixes the parity `ratios` keys and all required lanes,
not the complete diagnostic-lane object. Native validation now permits
`one_source_edit`, `parallel_projects` and `openc_complete_self_build` diagnostics
while preserving required ratio cells, tools, samples and ceilings. All 47
original evidence cases remain; extra diagnostics cannot hide a missing required
lane. The v137 cached replay validates the first real production proof and its
scaling reports, then stops at HTTP 401 for the next uncached archive. That is
**one verified proof, not all five**.

## Embedded release-contract coverage

`openc tool release-contract-check ROOT FRESH_OUTPUT` embeds nine groups:
evidence 47, policy 44, I/O 10, local archives 48, publication sets 39, request CLI
15, DEFLATE 79, ZIP preflight/member checks 41, and actual Git/intent CLI 27
(**350 total**). Original
authored inventories and prototypes remain unchanged. Local and set groups
always execute their CLI vectors against the same executing image; no separate
verifier executable is generated. ZIP checks bind all 53 retained archive members.
An initial v133 aggregate correctly fails because the set report omitted its
actual `admitted` field despite passing 39/39. That field is fixed in the embedded
report. v134, v136, v137 and v138 pass all eight groups. These groups are not the
complete candidate/publication orchestration or the whole 19-family contract.

The v143 image passes all **nine groups / 350 cases** in 17,484 ms within the
unchanged memory guards. Its 27 intent cases now run an embedded same-image
actor against a newly created sparse local Git clone at the pinned historical
v1.0.1 commit. The actor calls the real request/context implementation; no test
verifier executable is compiled or extracted. The main working tree is never
modified. Each owned mutation is restored, and actual Git status must finish
clean. Protected source edits, schema/corpus drift, request/hash/owner/time
faults, allowed documentation changes and the final positive control all remain
required. Git is the explicit local object/revision reader. The executable is
12,526,592 bytes, 56,320 below 12 MiB; this is still component evidence, not
full candidate/publication or SH-39 qualification.

The command admits **`verify-evidence`, `verify-set`, `verify-local`,
`validate-intent`, `fetch-hosted` and `collect-hosted`**. The intent operation is the embedded Git/source-context adapter in
`sh39_release_intent_request.p`. It binds the exact intent and qualification
digests, VERSION, schema and corpus inputs, reads actual repository identity,
HEAD, protected changes and prior schema with Git, then rechecks those inputs.
Git is the explicit revision-reader dependency, not a foreign first-party
implementation. Requests require the six keys `schema`, `operation`, `intent`,
`intent_sha256`, `qualification_sha256` and boolean `for_publication`. This
retained v1.0.1 policy validation never authorizes or attempts publication and
does not replace hosted provenance verification. The existing 27-case prototype
results are not qualification of the newly integrated binary.

Evidence kinds are
`production`, `function-scale`, `file-scale` and `modules`. Reports must match
their supplied exact SHA-256; comparator corpus hashes must also match the
current fixed corpus files under `benchmarks/sh27/`. Production uses the five
original lanes, 20 samples per tool and all 20 ratio ceilings. Function scaling
uses four fixed lanes, file scaling five; each requires five samples per tool.
There is no arbitrary ceiling, lane selection or sample-count relaxation flag.

Example request (replace hashes with the actual expected lowercase digests):

```json
{
  "schema": "openc.sh39.release_request.v1",
  "operation": "verify-evidence",
  "kind": "production",
  "report": "@repository/artifacts/evidence/sh27-production-comparators.json",
  "expected_sha256": "REPORT_SHA256",
  "compiler_sha256": "QUALIFIED_COMPILER_SHA256",
  "corpus_sha256": "FROZEN_CORPUS_SHA256"
}
```

Input paths are source-root relative; `@repository/` explicitly selects the
enclosing repository. Absolute/drive/backslash/control/empty/dot/traversal
segments are rejected. Requests are bounded to 1 MiB, individual report JSON
to the retained 64 MiB evidence-member limit, corpus specifications to 4 MiB.
Output must be fresh. Each receipt explicitly states that no network or
publication was attempted and no release was authorized. Its scope is local
content/digest validation, **not hosted provenance or candidate eligibility**.
Unknown operations (including `publish`) fail; they are not successful stubs.

`verify-set` now calls the native on-disk verifier through the actual embedded
CLI. It requires exactly `schema`, `operation`, `directory`, `intent`,
`intent_sha256`, `commit` and a JSON boolean `published`. Paths follow the same
source-root / `@repository/` policy. The intent digest is checked before use;
the complete 15/16-file set is independently read twice and both byte snapshots
must match, with a final intent-digest check. A fresh `release-receipt.json`
records the actual asset bytes/digests or `assets: null` on failure. It never
authorizes publication, even when verifying a previously published record.
`tests/sh39/release-automation/set.p ROOT OUTPUT COMPILER` adds twelve real CLI
publication-set cases and fourteen strict request/policy rejection cases to the
original thirteen directory-verifier cases. These are synthetic release inputs,
not evidence that candidate assembly or hosted publication has been performed.

`verify-local` accepts exactly four fields: `schema`, `operation`,
`qualification` and `qualification_sha256`. The qualification path uses the same
relative-path policy above; its bytes are limited to 4 MiB and checked against
the supplied digest before parsing. The existing native ZIP/DEFLATE/CRC and
archive-member policy verifier reads the referenced retained archive and writes
its results inside a fresh `verified-local` directory. No archived executable
or extracted implementation is launched. The outer receipt binds the executing
tool separately from the historical compiler and checks the qualification digest
again after verification. This checks retained content, not new qualification,
hosted provenance, candidate eligibility or authorization to publish.

```json
{
  "schema": "openc.sh39.release_request.v1",
  "operation": "verify-local",
  "qualification": "@repository/.github/release-evidence/v1.0.1/qualification.json",
  "qualification_sha256": "8814deade2cc4aaefefda021df84772cfa984e5040d174fd4c42b9a67f5980b2"
}
```

`tests/sh39/release-automation/local.p ROOT OUTPUT [COMPILER]` retains the
32 archive-policy cases. Supplying the compiler adds sixteen real CLI cases:
historical content verification, malformed/schema/path/hash/operation rejection,
and existing-output immutability. The test binds all five archive units, the
request adapter, its own source and the executing compiler. Those 48 cases
remain component evidence until included in the complete exact-image matrix.

The other proposed request operations—`assemble`,
`candidate`, `verify-public` and `publish-plan`—are not available
caller replacements yet. The proposed five-argument `sh39_release_gate`
family interface must not be registered as a complete release-integrity gate
until all retained test families and its native caller are implemented.

## Evidence checkpoints

Ports5 CHECK passes the first evidence slice, but its native component build
exits with heap corruption `0xC0000374`. The identical inputs build with pool2;
its 47-case pass is retained only as an older component diagnostic.

Ports8 (`d281ba24a6e94f9ba9819ffa3fd3acef57adae12c4f5689f9eb0858180e476df`)
builds and executes both slices: evidence **47/47**, policy **44/44**, immutable.

Fresh standalone builds/tests on admitted ports9 use SHA-256
`38d9524542581a6e058fcdb35ccf5b3f58ddf925c29d266e1809a25cf49bc499`,
15,988,736 bytes (above the 12 MiB goal, below the 20 MiB warning):

| Component | Fresh result | Evidence directory |
| --- | --- | --- |
| Evidence content policy | PASS 47/47 | `build-output/sh39-host/release-evidence-ports9-1/` |
| Intent/source/schema/selection policy | PASS 44/44 | `build-output/sh39-host/release-policy-ports9-1/` |
| Standalone entry request/CLI | PASS 15/15 | `build-output/sh39-host/release-command-ports9-1/` |
| Streaming SHA/file/write/copy bounds | PASS 10 vector groups | `build-output/sh39-host/release-io-3/` |
| On-disk publication-set verifier | PASS 13/13 | `build-output/sh39-host/release-set-1/` |

Every ports9 build and test is additionally executed through the real native
`tool measure`, with pre-resume Job supervision and unchanged 256 MiB private /
256 MiB aggregate Job / 64 MiB working-set limits. All supervisors complete,
children exit 0 and no timeout/memory/output flag is set. Guard JSON is retained
as `release-{evidence,policy,command}-ports9-{build,test}-guard.json`.
The producer image hash is unchanged. The mutable canonical producer is not a
matched frozen-source qualification build; these are standalone functional
component observations, not SH39 qualification or retirement evidence.

Tests are authored OpenC plus pinned JSON. They launch no Python or foreign
test runner. Production/scaling test data is a literal port of the original
`test_sh27_release.py` fixture, not a reused hosted certificate. Binary64
boundary cases include values rounding to 1.25, the next rejected value,
subnormal underflow and rejection of booleans/strings as ratios.

I/O vectors independently cover empty/abc, SHA padding boundaries 55/56/63/64/65,
binary 0..255, read/chunk boundaries through 2 MiB+1, Unicode paths, attempted
overwrite, missing/directory inputs and copies verified against the source.
The set verifier exercises fresh independent 16-file fixtures, tampered VSIX,
extra/nested/missing files, empty checksums both with and without relabelled
record digests, missing gates, premature authority, record self-inclusion,
duplicate artifact paths and wrong commits. These synthetic fixtures do not
claim to be native build/hosted proof outputs, an implemented assembler, a
read-only public release verification, or publication authority.

## Actual workflow replacement map

All paths below are under repository `.github/workflows/`. Caller migration
is parent-owned. Until the full operation is available and tested, keep the
existing entry classified CONVERT; a native content validator does not replace
the entire release controller.

| Workflow/callsite | Original entry | Required native replacement and preserved contract |
| --- | --- | --- |
| `openc-release.yml:42` | `sh26_release.py validate-intent` | Canonical 1.0.0 VERSION, SH25 PASS/hash/P0/P1, owner UTC/push intent, bootstrap continuity, fetched canonical-master identity. Policy helper exists; real source/provenance acquisition and command admission remain. |
| `openc-release.yml:49` | `sh26_release.py build` | Three fresh native stages, all exact authorized hashes, full native workflow 19/19 and native release proof. No old certificate substitution. |
| `openc-release.yml:56` | `sh26_release.py package` | Verify source/standalone/VSIX twins, 44 finalization, 278/278 conformance, contract audit; build/compare the exact 15-asset publication set twice with one fixed timestamp. |
| `openc-release.yml:83` | `sh26_release.py publish` | Explicitly authorized immutable publication and resulting public byte verification. No mutation is authorized by this development task; planning/validation is not an apply replacement. |
| `openc-release-1.0.1.yml:40` | `sh27_release.py validate-intent` | Frozen compiler/corpora/source, only allowed metadata/schema changes, candidate versus owner-authorized mode and exact approved artifact identity; preserve native CI mode output without implying that a candidate authorizes publication. |
| `openc-release-1.0.1.yml:55` | `test_sh27_release.py` | Entire 19-family suite, including transport call ordering, binary limits/deadlines, raw ZIP member digests and on-disk publication-set negatives. Current 106 component observations are not that complete suite. |
| `openc-release-1.0.1.yml:60,63` | memory-guard wrapper + `sh27_release.py candidate` | Keep 512/256 candidate supervision, 512/256 transition and 256/64 subsequent compiler budgets; five distinct hosted artifacts/attempts, raw evidence, local archive checks, three generations, workflow19, integer-boundary proof, native-release nine checks/twins/manifests, legacy continuity and deterministic 16-asset assembly twice. |
| `openc-release-1.0.1.yml:107` | `sh27_release.py publish` | Exact owner-approved artifact/run/attempt/commit/digest/payload-manifest pin, branch/source policy, existing draft/published selection, immutable asset verification and unchanged v1.0.0 before/after. No automatic execution or stale-intent authorization. |
| `openc-release-integrity-tests.yml:25` | unittest discovery | Full native 19-family integrity gate, not a launcher for the original Python tests and not only the current policy slices. |
| `openc-post-release.yml:31` | `verify_sh27_post_release.py` | Read-only real tag/annotated-commit resolution, ordinary final-release state, pinned v1.0.0 record hash, exact 15 names, API sizes/digests, streamed file bytes/SHA and nonrecursive SHA256SUMS coverage. |

## Remaining implementation blocks

1. Integrate the now-passing real all-five acquisition/content replay into the
   candidate controller and finish request-ordering/transport fault coverage.
   Missing credentials cannot become a qualification success. The refreshed
   v144 image passes all five real proofs in 31,469 ms and the full 62-case
   CI-controller component, including the 350/58/14 nested release suites.
2. Finish acquisition/candidate integration of implemented ZIP/DEFLATE, local
   SUMMARY/member-digest validation and deterministic stored ZIP writing. The
   writer's current 4096-member/512-MiB development budgets do not establish
   parity with the original five-artifact aggregate limits.
3. Finish the complete 19-family contract, including original deadline and
   truncation faults, approved-candidate acquisition, streamed asset upload,
   publication selection/immutability and owner-bound before/after audits.
4. Guarded native build/candidate orchestration, owner-bound publication
   planning, and the complete 19-family native gate. The real immutable public
   verifier is implemented and locally exercised as described above; every
   remaining legacy caller must still migrate to it.
5. Parent registration/dispatch and actual CI callsite migration, followed by
   reviewed inventory updates. No foreign file is retired by this document.
