# SH-39 native reference and metadata tools

Status: implementation in progress, **not full reference-pipeline closure**.
Full Reference remains the first reading path. Practical Guide and Foundations
are complementary views of the same authored examples, not replacement authorities.

## Integration

Register these units in `openc.selfhost.main` together before connecting callers:

- `source/sh39_metadata.p`
- `source/sh39_reference.p`
- `source/sh39_reference_json.p`
- `source/sh39_reference_contracts.p`
- `source/sh39_reference_foundations.p`
- `source/sh39_reference_guides.p`
- `source/sh39_reference_sh38.p`
- `source/sh39_metadata_register.p`
- `source/sh39_reference_topics.p`
- `source/sh39_reference_api.p`
- `source/sh39_reference_commands.p`
- `source/sh39_reference_links.p`
- `source/sh39_reference_pipeline.p`

Assigned entry points are `unsafe i32 sh39_reference_command()`,
`unsafe i32 sh39_metadata_command()` and `unsafe i32 sh39_register_command()`.
`process.argument(0)` is `tool`, argument 1 is the action, flags start at 2.
Only the existing six compiler SDK modules are imported. The registration unit
also reuses `Sh39DirectoryApi`, `sh39_directory_api`, `sh39_wide_name` and
`sh39_freeze_excluded` from the parent's native workflow support.

No command launches Python, PowerShell, batch, Git, an unpacked generator or a
helper executable. Repository files are inputs. Embedded resource compression,
source encoding and resource-bundle freshness belong to the separate resource
producer; `reference --check` does not check or rewrite the resource bundle.

## Implemented commands

```text
openc tool metadata [--root=ROOT] [--project=PROJECT] [--output=FILE] [--check]
openc tool reference [--root=ROOT] --phase=catalog [--check]
openc tool reference [--root=ROOT] --phase=contracts37 [--check]
openc tool reference [--root=ROOT] --phase=contracts38 [--check]
openc tool reference [--root=ROOT] --phase=contracts39 [--check]
openc tool reference [--root=ROOT] [--phase=all|topics] [--check]
openc tool reference [--root=ROOT] --refresh-commands
openc tool reference [--root=ROOT] --phase=foundations [--check]
openc tool reference [--root=ROOT] --phase=guides [--check]
openc tool register [--root=ROOT] [--check]
```

The SH-38 implementation is `sh39_reference_contracts38(root, outputs)` in
`sh39_reference_sh38.p`. Its command connection followed confirmation of parent
project registration, avoiding unresolved callers during concurrent integration.

| Producer | Real inputs | Outputs / scope |
| --- | --- | --- |
| Metadata | Library project and every registered `.p` source | `openc.public_metadata.v1`, stdout or selected file |
| Catalog | The same native frontend inventory | `docs/reference/API_CATALOG.md` |
| SH-37 | Authored `docs/sh37/library_contracts.json`, baseline README prefixes, registered baseline sources | Five generated README tails and `HOSTED_CONTRACT_COVERAGE.json`; all six baseline modules are covered |
| SH-38 | Authored SH-38 contracts, all registered source units of its nine modules, authored README sections | Nine README indexes, API reference and coverage; source adapters/families remain distinct |
| Foundations | GUI catalog, canonical `host.p.in`, example manifest | Six sources, six READMEs, six provenance records and updated example manifest |
| Guides | Three authored templates, authoritative example manifest and allowlisted example resources | Three reading-path documents and `sh30_guides.json` with source and expected-case hashes |
| Registration | Existing tracked contract, compiler/library projects and bounded native checkout walk | Completeness contract/report, source implementation inventory, release additions and release plan |
| SH-39 contracts | Explicit reviewed additions input, frontend metadata, authored README sections and real fixture files | Separate SH-39 API reference and flattened source/field/fixture-bound coverage |
| SH-29 | Core, rules, diagnostics, grammar, terms, current declaration/contract inventories, actual CLI/UI frontend tokens, authored docs/examples and publication record | Offline topics, alias ranges, example exports, help source, API/language/command/search/link/capability/publication metadata and resource manifest |

`metadata --check` requires `--output`; it regenerates and compares that file.
`reference --check` regenerates its selected producer's complete outputs before
comparing bytes. Neither creates directories, updates hashes, registers inputs
or repairs drift in check mode. Missing and stale outputs fail. Generation
validates inputs before publishing; an I/O failure can leave earlier files
published, so publication is not a multi-file atomic transaction.

The native formats retain the relevant historical schemas and identities, but
JSON formatting and native producer attribution need a coordinated one-time
regeneration. A stale historical output is not accepted merely because its
schema or counts look plausible.

## Frontend authority

Declaration discovery uses `lex_source` and `parse_source_syntax`, including
the existing type/declaration nodes. There is no replacement regex declaration
parser. Diagnostics, unsupported top-level `when`, invalid UTF-8/NUL and export
parity mismatches fail closed. Comment metadata is never promoted into APIs.
Private external providers are excluded; explicitly exported external
declarations are included. Overloads remain separate declarations.

Metadata carries normalized signature text/hash, raw source SHA-256, source
line and byte offset, fields/variants and their signature hashes, parameter
spellings, result type, unsafe and owned-result flags. Enum member signatures
retain explicit initializers. `declaration_id` is module/name plus the first
12 signature-hash digits; it is a fingerprint locator, **not an authored API
contract ID**. Syntax type spellings are not resolved ABI layouts. There are
no invented offsets, packing, sizes, runtime availability or execution claims.

The library project is the inventory authority, not a hard-coded old module
list: new `system.host`, `system.archive`, collection/streaming `system.data`
units, and file/path/text additions enter the catalog when registered there.
SH-37 and SH-38 contracts do not automatically extend to those new exports.
Unreviewed source/signature/field drift makes contract generation fail.

Inputs are bounded (4 MiB per declaration source, 131,072 lexer records,
128 KiB library project, 16 MiB metadata/catalog buffers). Generated SH-38 and
GUI source resources retain a 256 KiB output bound. These are implementation
limits, not new language or resource qualification limits.

Native `path.join` identity caching cannot safely be used with reused mutable
path buffers. These tools use immutable text joins for filesystem operations;
the native fixture includes two same-length names in one reused path buffer.

## SH-39 authored contract input

The separate source-reviewed SH-39 input is `docs/sh39/library_contracts.json`;
its explanatory authority is `docs/sh39/library_contracts.md`. It binds 100 new
declarations and 100 stored fields in eleven registered source units, including
all three filesystem extension units while retaining the legacy file source.
This is source review, not human sign-off or runtime qualification. It does not
silently append generated guesses to retained SH-37/38 specifications.
Future additions and intentional changes must explicitly enumerate:

- An explicit stable `api_id` and README anchor; retain an existing ID when the
  declaration already has one. Use metadata's fingerprint to locate the source,
  not to substitute for human API identity.
- Module, source path, raw source SHA-256, exact signature and signature SHA-256;
  explicit field names/signatures/hashes for public aggregates. List every new
  registered source unit, including multi-source data modules.
- Reviewed README section bindings covering parameters, results/failures,
  ownership/lifetime, encoding, safety/unsafe obligations, limits, target and
  supported execution modes. READMEs and passing tests are inputs to this
  review, not permission to invent missing behavior contracts.
- References to authoritative positive and negative fixture IDs, their source
  paths/hashes, and shared expected-case records. Do not copy observed output
  into a supposedly authored expected result.
- `execution_verified: false` and no execution evidence until the same-binary
  qualification owner records real runs against the exact compiler/source
  identities. Source presence, generation and a parser pass do not qualify an
  API, its ABI, or any native/script/eval/repl mode.

SH-39 coverage joins those reviewed records to actual frontend
declarations, detect missing/orphaned IDs and fields, and bind the same IDs and
source/contract hashes into Full Reference and fixtures. The adapter is in
`sh39_reference_api.p`; it never creates the authored input or invents prose.
SH-29 reuses the same authored-record contract SHA and parent-scoped field IDs;
identical field spellings in different resources are not merged or ambiguous.

The implemented input shape is `openc.sh39.library_contracts.v1` with
`evidence_state: AUTHORED_NOT_QUALIFIED`, `reading_order` beginning with
`docs/REFERENCE.md`, a `sources` array of repository-relative library source
paths, and an `entries` array. Each entry requires `api_id`, `module`, `kind`,
`signature`, `signature_sha256`, `source`, `source_sha256`, `readme`,
`readme_sha256`, `readme_anchor`, `documentation`, `fixtures` and
`execution_verified: false`. SHA values bind the actual bytes (signatures use
the frontend-normalized spelling). Documentation is an array of existing,
nonempty authored section titles. Fixtures are `{id, path, sha256}` records
pointing to real authored tests/programs/conformance/example inputs, not saved
build-output observations. A resource/struct additionally requires a `fields`
array in source order, each with `name`, `signature`, `signature_sha256` and
an authored `description`. Stored-field IDs are the reviewed parent API ID
plus `.` and the exact field name; matching README anchors must exist.

Generated catalogs/reference pages cannot be used as explanatory contract
authority. SH-39 documentation bindings exclude legacy generated README tails.
The whole README raw SHA is checked; bind a stable authored SH-39 document when
an older module README is also regenerated by SH-37/38. Retained producers skip
only exact source/hash/signature matches explicitly assigned to SH-39; newly
registered multi-source units must appear in `sources`. An SH-39 VERSION without
this separate authored input fails rather than extending retained coverage.

## Registration boundary

`register` preserves existing contract groups and historical release-plan
ordering, adds canonical project inputs and discovered first-party source/docs,
updates VERSION, and hashes actual source bytes plus canonical CRLF-to-LF bytes.
Traversal excludes native workflow build/cache outputs, rejects traversed
reparse points and has bounded depth. The reports explicitly say structural
source inventory/check, not execution or release qualification. It checks every
owned output, not merely a saved report's PASS string.

Authored non-source fixtures under `tests/` may have zero bytes (for example an
expected empty stderr file). The completeness report counts these explicitly;
it does not replace them with guessed expectations or claim that a test ran.
Required source and documentation inputs must remain nonempty.

It also regenerates canonical generated-content source membership from the
bundle manifest: generated IDs must be contiguous and their real source units
must exist; unrelated source ordering is retained. The candidate project is
published only by explicit generation, never by check mode. The additions fragment covers
the complete native registration set, rather than only the historical SH-28
glob subset.

## Tests and evidence

`tests/sh39/reference/native_reference.p` is a native test main. Compile it in
the compiler module with the normal compiler main renamed/excluded. It tests
real parser declarations, Unicode/comments, resources, overloads, constants,
private/exported externals, malformed input, unsupported conditionals, SHA-256,
read-only drift and real source mutation. Pass an existing disposable output
directory. `--pipeline ROOT DEST` regenerates foundations and guides twice and
checks only the disposable destination.

`native_registration.p` is a separate native test main. It creates a minimal
real project/contract tree in its selected disposable directory, registers it,
checks a fixed point, mutates source to detect hash drift without repair, and
rejects an empty required source. `native_commands.p` is an isolated CLI test
main, not an additional production dispatcher.

Observed with the verified SH-38 seed: native fixtures pass; foundations/guides
fresh generation and regeneration/check pass; registration fixed-point, drift
and empty-input fixtures pass. SH-37 reproduces all 92 baseline coverage rows,
including contract hashes, from real `2c1f168` authored inputs. SH-38 generates
280 baseline rows and preserves authored contract hashes from those inputs.
These are component tests, not the integrated SH-39 same-binary qualification.

## Still incomplete

- Integration/API reviewers still own final sign-off and source freeze of the
  authored SH-39 records; these tools do not synthesize missing contracts.
- Guide authoring-directory orphan detection and complete parity of every
  legacy link/fixture validation rule.
- Full integrated generation/freeze/bundle-refresh fixed point, same-binary
  qualification and size evidence (12 MiB goal, 20 MiB revision warning).
- The retained generator mutation-test, exported-example execution and SH-37/38
  acceptance-program verifier ports requested after this producer work remain
  separate obligations; none is silently marked available by these components.

Unqualified `openc tool reference` now invokes the native full producer chain.
Both `all` and `topics` validate the required SH-39 authored contract input
before publishing any producer output. Missing or invalid input is an error,
independent of VERSION; there is no optional stage-5 success path.
It fails on drift, missing reviewed contracts or unregistered CLI facts; it no
longer returns the temporary catalog-only/incomplete-phase result. Explicit
command refresh is separate and is forbidden with `--check`. Assets/resources
and registration remain separate native commands in the parent's complete
replacement for `refresh_reference.py`; no legacy script is a fallback.

Latest component checkpoint: all thirteen production units pass compiler CHECK with the
verified native seed. Real Core generation verifies 21 chapters and 466 rules,
renders and rechecks alias ranges/search/manifests, and observes all 19 UI/CLI
binding functions through the actual frontend. Native SH-39 contract fixtures
generate and recheck four source/field rows, then reject a changed fixture hash.
These observations do not constitute the parent's fresh reference/resources/
register chain or completion of the 87-group qualification matrix.

Fail-closed checkpoint: a fresh isolated native CLI artifact builds successfully.
With `docs/sh39/library_contracts.json` absent, default all/check, all/generate
and topics/check each return 1 with an explicit required-input diagnostic.
Generation against an absent disposable root does not create that root.
No canonical generated output is published by this checkpoint.
Full-root metadata export now passes, including all 28 real OpenC query
declarations in the seven raw modules. The 3,092,289-byte foundation projection
exposed an accidental 1 MiB UTF-16 helper limit. Source validation now reuses
the existing strict UTF-8 validator without that unrelated path-conversion
limit; the 4 MiB source bound remains. Metadata-comment records are still not
invented callable declarations, and no raw source is skipped. A native fixture
also places four real exports after a greater-than-1-MiB comment.

Current full-producer evidence: a fresh native CLI generates the complete
reference producer chain in a disposable snapshot of real checkout inputs,
then `reference --check` passes without repair. The earlier read-only pass
also leaves all hashed reference files unchanged. All 764 API/field rows are
joined; all 200 SH-39 rows retain the exact shared source and contract hashes
and reviewed IDs. Omitting a reviewed declaration rejects generation without
publishing coverage; restoring the authored record restores CHECK PASS.
Full-root metadata regeneration/check passes, including all raw bindings.
No canonical generated file is published here; parent-owned resources/register
generation and final same-binary/retained-gate closure are still required.

`native_checkpoint.p` combines the metadata and SH-39 contract regressions.
Build it with the production compiler units plus the helper bodies from
`native_reference.p` and `native_contract39.p`, renaming/excluding their
standalone mains. Its optional `tool reference|metadata|register` dispatcher is
test-only and is not another production unit.

## Native supervised metadata allocation fix

The integrated `openc-automation.exe` initially succeeded outside supervision
but returned checked-failure exit 70 under `tool measure`. The Job remains
limited to 256 MiB: an allocation can be denied before sampled private bytes
reach that threshold, so `memory_limit_exceeded: false` is not proof that an
allocation succeeded. This was distinct from the earlier UTF-16 length guard.

The native lexer had two source-byte-sized packed-record allocations. For the
3,092,289-byte raw foundation input each requested 123,691,640 bytes, before
the metadata/catalog and source buffers. A raw-file-only control succeeded
under supervision; a raw-foundation-only control reproduced exit 70.

`sh39_metadata.p` now uses the real frontend `skip_ignored` to establish a safe
token upper bound after the leading ignored prefix, without removing source
bytes or changing offsets. The actual `lex_source` still processes the entire
source. Its write-only token and diagnostic sinks share scratch: any lexical
diagnostic rejects the unit before token records are inspected. Successful
tokens are compacted to their actual count before the unchanged declaration
parser runs with a separate diagnostic buffer. No frontend stub, replacement
lexer/parser, new import, source skip, or increased limit is involved.

Compiled by the integrated image with the complete compiler helper bodies, the
fixed native child passes metadata generation and read-only CHECK under that
same supervisor. Output remains byte-identical at 470,999 bytes. The generation
report records 77,352,960 peak Job-private bytes (73.77 MiB), no guard failures,
and exit 0. CHECK leaves the output hash unchanged. Native regressions also
pass under supervision, including a 1 MiB leading comment, a 3 MiB comment
after an import, malformed escapes/numbers, and contract drift. Evidence is in
`build-output/sh39-reference-agent/metadata-nativejob-fixed.json`,
`metadata-nativejob-fixed-check.json` and `metadata-nativejob-fixtures.json`.
The parent's integrated executable must be rebuilt to include this source fix;
the already-built original image is not silently rewritten.

Allocation-site instrumentation of the real metadata/reference bodies confirms
the failed request: old diagnostic scratch asks for another 123,691,640 bytes
while process private usage is 193,429,504 bytes. No after-allocation event is
reached under the 268,435,456-byte Job. The unconstrained diagnostic control
does return from that request at 315,379,712 private bytes and produces the
same output SHA; it is a control, not a pipeline limit waiver. Fixed foundation
scratch is 8,040 bytes, compacted tokens 1,680 bytes, parse diagnostics 6,880
bytes and syntax records 10,160 bytes. Full helper bodies remain in use. The
compact report is `build-output/sh39-reference-agent/allocation-profile/summary.json`.
This establishes an allocation/cohort explanation for that old metadata
failure, not DCE causality or a conclusion about the parent's independent
backend experiment; that frozen experiment is not modified here.

## Guarded full-reference checkpoint

The newer integrated `metadata-isolation/live-relative.exe` passes metadata
but its guarded all-reference run initially still fails at 268,181,504 peak
Job-private bytes in SH-29. No memory limit is raised. The remaining producer
changes are in already-registered units: `sh39_reference_json.p` grows packed
JSON records from 256 slots according to actual nodes rather than source-byte
count, while `sh39_reference_topics.p` supplies a read-cache-only context and
`sh39_reference_api.p` uses it instead of allocating unused topic/output arenas.
Sparse 1 MiB JSON and dense 600-object relocation/cache fixtures pass.

A full-helper component built by that integrated compiler now generates and
read-only-checks all owned reference outputs under the unchanged native Job:
generation peak Job-private 198,160,384 bytes, CHECK 197,988,352 bytes; peak
working sets 42,721,280 and 42,659,840 bytes respectively. Both exit 0 with
guards installed before execution. Evidence is `reference-capped-generate.json`
and `reference-capped-check.json` under `build-output/sh39-reference-agent`.
The input copy binds the current compiler project, bundle manifest and SDK
project; the parent's frozen backend experiment remains untouched. Parent
integration must rebuild these three producer units and publish/check its
canonical chain before availability changes. These component observations do
not close retained gate ports or the 87-group same-binary matrix.

## HTTP source review refresh

The private consuming `event_take_backing(own memory.Bytes)` helper changes
`standard_library/system.http/source/server.p` to raw SHA-256
`5352cf0cd74d389af38941f46be140990a95842e2d8d139ec00d31e32c369367`.
Native SH-38 regeneration binds all fourteen declarations/fields from that
source to the new hash; reviewed IDs, signature hashes and authored contract
hashes are unchanged. Function lines are event_destroy 21, listen 25, poll 107
and respond 137. The complete SH-29 join has no HTTP source/contract mismatch.
These are retained SH-38 APIs: SH-39's authored additions input intentionally
contains no HTTP claims, and no legacy contract is silently extended.

The current disk SDK compiles the authored HTTP service and network client
under the native guard. The native functional controller then passes 36/36
observations, including all thirteen server cases (keep-alive/HEAD/status,
fragmentation, seven rejection vectors, deadline, cancellation, backpressure,
and shutdown). The source hash is unchanged after execution. Reports are
`http-reviewed-service/compile-measurement.json`,
`http-reviewed-client/compile-measurement.json` and
`http-reviewed-client/functional-component.json` beneath
`build-output/sh39-reference-agent`. This is native disk-SDK component evidence,
not script/embedded/load qualification. Canonical generated contracts are left
for the parent's native publish/register/resources chain, without a stale-hash
waiver.

## Reviewed SH-39 input refresh

The ports3 image `a39e77f06509430204ffcc4957bee41533ffe950c5947c80513865adc55705f1`
exposes the same 100 SH-39 declaration signatures and 100 stored-field signatures.
The host public/limits and task snapshot fixtures now accept an explicit helper
executable for script execution; their assertions remain present. Their 22
authored fixture bindings are deliberately refreshed, not ignored by CHECK.

The archive implementation subsequently changes `open` from a fixed maximum-size
allocation to a file-length preflight, exact bounded allocation and separate EOF
probe. The fourteen archive declaration source bindings, fourteen stored-fixture
bindings, reviewed operation description and authored document hashes are updated
together. The stored fixture places successful owner cleanup before its later
value assertions; it does not remove those assertions.

All five affected checked-in fixtures build and run with exit zero under the
unchanged native supervisor on ports3: host public, host limits, task snapshot,
archive stored (including disk round-trip) and archive rejection. Reports are
`build-output/sh39-reference-agent/review-fixtures-ports3/*-build2.json` and
`*-run2.json`; the largest observed Job-private usage is 26,947,584 bytes.
This is native disk-source fixture evidence, not script or complete retained-gate
qualification. The earlier diagnostic project that unnecessarily registered the
whole SDK fails build with checked failure 70; it is not counted as a pass.
Canonical generated-reference publication remains the parent's operation.

## Ports4 owned-gate checkpoint

Fresh observations in this section use `openc-ports4.exe`, 15,371,776 bytes,
SHA-256 `cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`.
They do not reuse ports3 reports or close the 87-group matrix. The 12 MiB goal
is unmet; the image remains below the 20 MiB architecture-revision warning.

The following additional units are ready for coordinated registration; none is
called by the thirteen already-registered producer units yet:

- `source/sh39_reference_gate_common.p`: fresh candidate/source/raw-artifact
  bindings, exact byte capture, inherited 256 MiB private/Job and 64 MiB working
  set guards, explicit complete case counts, and fail-closed reports.
- `source/sh39_reference_gate_projects.p`: real frontend import discovery,
  canonical SDK closure, embedded library manifests, and guarded preparation.
- `source/sh39_reference_programs37.p`: entry
  `sh39_reference_programs37_gate(compiler, root, output, script, report)`;
  all 27 retained cases, including all ten output-limit observations.
- `source/sh39_reference_cases37.p`: authored native shared case table and
  `sh39_reference_cases37(outputs)`; 17 Core inputs plus the environment helper.
  The bodies are ported from authored acceptance cases, not read from generated
  expected outputs. No Python runs or parses inputs during production.

The SH37 program component passes 27/27 in both native and CLI-script modes on
ports4. Native mode captures 31 child commands, peak Job-private 26,300,416 bytes,
peak working set 17,158,144 bytes; script mode captures 28 commands, corresponding
peaks 36,638,720 and 21,950,464 bytes. Every child is guarded before execution.
Reports are `build-output/sh39-reference-agent/program37-{native,script}-ports4-1/report.json`.
These are native-controller observations against the exact candidate, not an
availability change before coordinated integration and full canonical checks.

Native shared-case generation matches all eighteen existing files, regenerates
them from its native authored table into a disposable root, and rejects deliberate
output drift without modifying the damaged file in CHECK mode. Its guarded
fixture report is `ports4-shared-cases-fixtures.json` under the same evidence
directory (exit zero, peak Job-private 47,493,120 bytes). Generated output is never
used as the producer's input authority.

`sh39_reference_freshness.p` and `sh39_reference_registration_gate.p` remain
unregistered, not availability-ready. Their native entries implement full positive
producer checks and isolated, restored negative mutations. The latter joins every
SDK declaration and stored field, including raw-foundation declarations, to
exactly one reviewed reference row; it rejects omissions, duplicates, stale
source hashes, wrong field ownership and false execution claims. Compilation and
guarded positive/negative membership fixtures pass; the fixture report is
`ports4-registration-coverage-fixtures.json` (exit zero, 16,969,728 peak Job-private
bytes). End-to-end gate validation remains blocked on coherent published outputs.

Fresh ports4 metadata generation and read-only CHECK both pass, with output SHA
unchanged and peak Job-private 69,758,976 / 70,086,656 bytes. Full all-reference
CHECK fails at stale `docs/reference/API_CATALOG.md`; resource CHECK fails on
the bundle manifest/index and data unit 122; register CHECK fails on its six
owned outputs. The canonical SH29 API catalog still has 564 rows and lacks the
200 SH39 rows, so the complete native coverage check correctly fails. These are
failures, not partial passes. Canonical regeneration, new asset projection
publication, resource embedding, registration and a coherent next-image rerun
remain parent-owned. The reviewed SH39 input itself has zero current hash drift.

Remaining retained breadth is explicit: groups 58/59/60 and 69/70/71 are not
complete native gate ports. Groups 81/82 still need full end-to-end validation.
The retained SH38 program authority currently declares a hard 12,582,912-byte
image limit; ports4 does not satisfy it. No generator or test silently converts
that retained requirement into the SH39 size goal, and no limit is waived here.

## Ports13 retained-reference checkpoint

This checkpoint uses the actual ports12/13 byte-fixed-point image, SHA-256
`32f34a4cd581e768cfbf2632976fea1b379f68b81538236b87d949fdbdd119a2`,
17,288,704 bytes. It is component evidence, not full-reference availability or
an 87-group qualification result. No canonical generated output is published by
this work. The registered thirteen producers and six reference gate/support
units remain unchanged during the parent's source-cohort hold. The previously
held freshness and registration units are now registered, but still unavailable.

Four further units are compile-coherent for coordinated registration:

- `source/sh39_reference_examples.p` and
  `source/sh39_reference_examples_guides.p`: entry
  `sh39_reference_examples_gate(compiler, root, output, report)`, gate
  `reference-examples`, exactly 32 executable cases from all fifteen maintained
  examples. A healthy run requires seventy guarded commands, including five
  native builds of the original exported multi-module projects. Exact exports,
  owned binary sentinel preservation, read-only destination rejection, stdin,
  streams, exit codes, fixtures and filesystem effects remain mandatory. GUI
  examples require their explicit hidden argument. Three guides are verified
  independently against whole fenced source files, authored tokens, result
  contracts, normalized input hashes and exact provenance; the verifier does
  not use the generator's rendering function as its expected-output oracle.
- `source/sh39_reference_catalog37.p` and
  `source/sh39_reference_generator37.p`: entry
  `sh39_reference_generator37_gate(compiler, root, output, report)`, gate
  `sh37-generator-tests`, exactly seventeen retained method intents. The catalog
  validator uses the real lexer/parser/declaration spans and tokens, not a new
  regular-expression language parser. The suite copies actual SDK inputs and
  the separate reviewed SH39 addition authority; it never attributes new SDK
  APIs to SH37 automatically. The source-change and undocumented-export probes
  use baseline `system.memory` so a stale SH39 text/path source binding cannot
  confound either assertion. Every deliberate mutation is isolated and restored.

The full native SH37 generator suite passes 17/17, with zero failures and all
bound source/compiler/raw-artifact identities unchanged. Its strict supervisor
observes 16,640 ms, 112,689,152 peak Job-private bytes and 25,686,016 peak working
set bytes. Evidence is
`build-output/sh39-reference-agent/generator37-frozen-1/full-component.json` and
`component-output/report.json`. Expected negative-generator diagnostics are
retained, not suppressed or treated as compiler failures. The helper-complete
private controller is built by ports13, not by a Python helper or stub frontend.

The independent guide parser positive/negative fixtures pass, and the actual
three-guide component passes in 9,562 ms, 48,676,864 Job-private bytes and
24,805,376 working-set bytes. Evidence is under
`build-output/sh39-reference-agent/examples-frozen-1/` in
`parser-fixtures.json`, `guides-component.json` and `guides-output/report.json`.
The latest example controller build passes in 18,531 ms with 159,252,480
Job-private bytes and 55,689,216 working-set bytes.

The full example gate correctly fails the current publication at stale
`VERSION`; it does not refresh input identities. An independently executed
fifteen-export component reports FAIL, 9/15, because the six GUI-foundation
README resources embedded in ports13 still name
`scripts/generate_gui_foundations.py`, whereas their canonical source files now
name `openc tool reference --phase=foundations`. All six README byte/hash
differences are real; the program sources match. Evidence is
`examples-frozen-1/exports-component.json` and `exports-output/report.json`.
An extra `.exe` in an export is detected by the exact tree walker, not hidden by
the repository snapshot's generated-file exclusions. This failure remains open
until the parent deliberately publishes and embeds a coherent reference cohort.

Remaining work is not waived: generated-reference admission (58), complete
SH38 maintained-program native/script ports (69/70), the full sixty-four-intent
SH38 contract suite (71), complete fresh ten-case freshness/registration runs
(81/82), and a quiet full reference/resources/register chain on the final image.
Canonical registration and isolated read-only copies now share the explicit
`sh39_discovery_policy`: only generated output namespaces under the two reviewed
test roots are excluded from filesystem auto-discovery. Explicit contract and
project members are still retained and hash-bound in those namespaces. Other
test roots are not excluded. Compiler project members such as
`../../standard_library/system.text/source/text.p` normalize within the source
root; escaping or rooted members are rejected. The separate whole-qualification
source freeze retains its original broader input scope. These changes require
fresh complete generator/registration gate results; they are not qualification.
FullReference and TOOLING updates must be coordinated with the final integrated
automation command set before an explicit command refresh and read-only CHECK.
