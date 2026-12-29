# Embedded release controller

This describes implementation and integration, not SH-39 qualification.
Historical qualification files and their resource limits remain unchanged.
Git supplies revision/tag transport; Windows WinHTTP supplies HTTPS. No Python,
PowerShell, batch, GitHub CLI, extracted tool implementation or generated
verifier executable implements these operations.

## Candidate

Run `openc tool release --root=ROOT --request=REQUEST.json --output=FRESH`.
The candidate request has exactly these fields and optional `cache_directory`:

```json
{
  "schema": "openc.sh39.release_request.v1",
  "operation": "candidate",
  "intent": "@repository/.github/release-intent-1.0.1.json",
  "intent_sha256": "EXACT_64_LOWERCASE_HEX_DIGEST",
  "qualification_sha256": "EXACT_64_LOWERCASE_HEX_DIGEST",
  "verification_root": "PATH_TO_NATIVE_VERIFICATION_AUTHORITIES",
  "authenticated": false
}
```

`verification_root` identifies authored native-port authority files and the
fixture inventory. The release root identifies the actual frozen release
checkout. Verification inputs cannot change that checkout's compiler sources,
SDK, runtime or pinned expected compiler. Local absolute drive paths are
accepted; UNC paths are rejected without probing. Unknown/duplicate keys,
invalid types, changed pins and reused outputs fail.

The controller performs actual Git/intent validation, all five live hosted
provenance/content checks, fourteen retained local archive checks, three guarded
native generations, the nineteen-task native workflow, all thirty-two original
integer/fallback cases, nine native release checks, independent source/standalone
manifest and source-plan checks, source/standalone/VSIX twin comparisons,
immutable public v1.0.0 continuity, two complete sixteen-file publication sets,
exclusive reviewable copies and final source/input revalidation. A candidate
never authorizes or attempts publication. Failed phases retain measurements.

The explicit `tool measure --profile=release-controller` guard retains the
original 512 MiB private/Job and 256 MiB working-set budget with a 45-minute
ceiling. Compiler commands retain their individual 900-second ceilings, the
first transitional 512/256 MiB budget and subsequent 256/64 MiB budgets.
Ordinary measurement defaults, output shape and five-minute limit are separate.

`build-output/lc174` uses an actual detached checkout of
`0fb9ee35dd46588eaca852887267a98df2d870ff`, unmodified historical intent and
qualification files, and the five original API/SHA-verified artifact archives.
The v174 controller is 12,438,016 bytes, SHA-256
`cc0bd6e1b716c20ff449cc738f48baa51cd4569f880639dbdab1a07d07017ae0`.
Its candidate execution completes in 341,844 ms; final compiler stages match
`7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5`.
All 136 original integer-proof assertions pass. The historical compiler is a
compiler-under-test, not a companion implementation of this controller.

Integration also exposed a receipt inventory defect: all sixteen physical files
were verified, but the asset map omitted the record while deriving the
fifteen-item payload-manifest map. Keep that failed-equivalence observation;
the corrected receipt was verified by a new complete integration run, not by
editing or combining the earlier receipts. `build-output/lc179` completes the
same frozen candidate in 387,922 ms using the 12,499,968-byte v179 controller,
SHA-256 `0ab719973befdc0bf68ce1cc248e44e367f878302b3e3d85df7a295fe14660e5`.
Its complete sixteen-asset receipt retains a separate fifteen-item owner payload
manifest, SHA-256
`3549bd040a56d3e6bd21f7b85ea2dd9639b6f9afa1a7fc6f3b9d7ef889bdbacf`.
This verifies the historical candidate workflow; it does not qualify SH-39.

## Original v1.0.0 build and packaging

The strict four-field request for `operation: "legacy-build"` uses the same
schema, `intent` and `intent_sha256`, without authentication or publication
fields. `legacy-package` adds `native_release` and a full forty-hex
`release_commit`. `validate-legacy-intent` can additionally check that full
commit against canonical master. All paths are admitted before access.

These ports preserve the original v1.0.0 contract: three pinned native compiler
generations, nineteen workflow tasks, eight native release checks and fifteen
published assets. That compiler never receives the newer `--no-cache` switch.
The newer v1.0.1 nine-check requirement is unchanged and separately tested.
Owner authorization time and actual normalized UTC publication time are distinct.
Two independently assembled sets must match before an exclusive reviewable copy
is written. Neither operation creates tags or publishes a remote release.

`build-output/lb191` passes the complete original build workflow in 520,562 ms
against unmodified commit `d0f77f6268154ac06f4206c01cd349b226b53c1b`.
`build-output/lp191` passes original fifteen-asset packaging in 2,453 ms.
The earlier `lb187` native release passed eight checks but its controller
incorrectly expected nine; retain that failed controller result. Similarly,
`lp189` incorrectly applied a later source-archive rule to the original release.
The v1.0.0 standalone archive contains four original authored `tools/dub.json`
files. Its native metadata/twin contract is verified as originally specified;
this is not an exception to the stricter newer archive verifier. Historical
certificates, archives and newer forbidden-member checks remain unchanged.

Remote v1.0.0 publication migration and final same-image SH-39 qualification
remain open. These integration results do not authorize any publication.

## Approved artifact and publication

`operation: "acquire-candidate"` accepts intent/qualification pins and the
authentication flag, but not `verification_root`. It rechecks owner authorization,
canonical master and the allowed intent-only change, actual candidate artifact
ID/run/attempt/commit/name/digest, at most 64 ZIP entries and 512 MiB total
expansion, all seventeen payload files, the candidate receipt, every asset byte
and the exact owner-approved payload-manifest digest. It does not publish.
Extraction uses fresh files, CRC/SHA validation and case-folded duplicate checks.

`operation: "publish"` additionally requires `notes`, `notes_sha256`, and
`authenticated: true`. It creates a separate published-record asset directory,
never overwriting approved candidate bytes. It checks immutable v1.0.0 before
and after, refuses a moved existing tag, selects one existing published/draft
release, verifies every existing remote asset before uploading only missing
ones, downloads all sixteen assets after upload, and only then publishes a
verified draft. Mismatches and unexpected assets are never deleted or replaced.
These write paths must not be exercised without a fresh explicit owner request.
Development checks neither authorize nor establish a real publication pass.

Binary release-asset GETs explicitly handle HTTP 200 or a manually followed
302. Bearer credentials are removed before the allowlisted redirect request.
See the [GitHub release-asset API contract](https://docs.github.com/en/rest/releases/assets?apiVersion=2026-03-10).
Credentials are transient and absent from receipts, arguments and logs.

## Source archives and Unicode

`operation: "verify-archives"` takes a relative `directory`. It retains the
original 64 MiB compressed/expanded, 8,192-member and 16 MiB per-member bounds.
It streams every member through CRC/SHA checks, requires exact manifest and
source-plan coverage, and rejects case-insensitive collisions using Unicode
17.0.0 default full case folding, including expanding and supplementary mappings.
The reviewed table has 1,585 mappings. Regeneration is native:

`openc tool release-casefold-generate CaseFolding-17.0.0.txt FRESH_OUTPUT.p`

Input: [Unicode 17 CaseFolding data](https://www.unicode.org/Public/17.0.0/ucd/CaseFolding.txt),
SHA-256 `ff8d8fefbf123574205085d6714c36149eb946d717a0c585c27f0f4ef58c4183`.
Generated source SHA-256:
`4418809801150baf0722d2de406b832a312fb074a307e59240e0b144c9f36f04`.
The source data is a generator input, not a runtime dependency or extracted
implementation. Ordinary ZIP and historical archive-reader bounds are unchanged.
