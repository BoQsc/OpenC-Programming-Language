# Native retained filesystem/library gates

## Integration

```openc
unsafe bool sh39_filesystem_gate(text compiler, text root, text output,
    text gate_name, ref DBuffer report);
```

The accepted matrix names are `sh37-libraries` and `sh38-filesystem`. The
function appends **one complete JSON object** to `report`, writes that object
to a fresh `output/report.json`, and returns true only after every required
native/script row passes, the report is written, all bindings remain stable,
and the scoped environment is restored. The caller must provide an existing
output parent and a fresh output directory name. Existing outputs are not
overwritten or adopted. The report buffer should have at least 4 MiB capacity
for this inventory; the production qualification controller can use its larger
existing buffer. A caller embedding this object in another report must emit
its property name before calling, not treat the function as a field-list writer.

Register these five sources in the existing single `openc.selfhost.main`
module, using its existing six built-in provider scopes:

- `compiler/selfhost/source/sh39_files_gate.p`
- `compiler/selfhost/source/sh39_files_gate_common.p`
- `compiler/selfhost/source/sh39_files_gate_host.p`
- `compiler/selfhost/source/sh39_files_gate_inventory.p`
- `compiler/selfhost/source/sh39_files_gate_fixtures.p`

Dependencies are the existing `DBuffer` primitives, `byte_at_or_zero`,
`starts_with_ascii`, `winmd_sha256_hex`, `native_put_quoted`, the private
`sh28_platform_*` bridge, and the parent's `sh39_process_capture.p` API.
No global project, matrix, other agent's source, or public filesystem/text/path
implementation is edited by this track. `files_support.p` is **test-only**;
do not register it in the compiler alongside its real provider definitions.

There is no Python, PowerShell, batch, shell, or helper executable dependency
in the controller. Historical `.py` files are read only as hash-bound inventory
authority, never executed. All child commands use the parent's guarded native
capture helper and shell-free command-line quoting.
Fixture security/metadata helpers dynamically resolve documented `kernel32`
and `advapi32` APIs through the existing private platform bridge. They add no
scalar SDK catalog imports; the retained fixture's `GetProcessHandleCount`
external is already present in the admission/component catalog.

## Complete inventories

The checked-in SH-37 verifier currently contains **19**, not 17, cases. The
17 existing shared bodies compare exactly with the verifier after newline
normalization; `invalid-input` and `environment` are supplied as new fixtures.
The two retained file-copy/temporary cases are not omitted. SH-38 contains 21
cases. Both modes are required for every case: **38 + 42 = 80 rows**.

| SH-37 inventory | SH-38 inventory |
| --- | --- |
| process-path-scratch | temporary-roundtrip |
| process-exit | temporary-exclusivity |
| chunk-input | temporary-missing |
| execution-environment | temporary-denied |
| directory-invalid-path | temporary-invalid-paths |
| utf16-errors | temporary-repeated-cleanup |
| float-specials | copy-unicode-binary |
| integers | copy-empty |
| float-display | copy-limit |
| unicode-text | copy-limit-preserves |
| bytes | copy-collision |
| line-input | copy-overwrite |
| invalid-input | copy-missing-source |
| empty-input | copy-missing-parent |
| line-limit | copy-denied-source |
| environment | copy-denied-destination |
| file-copy-atomic-path | copy-locked-source |
| file-temporary-owned-roundtrip | copy-same-path |
| filesystem | copy-alias |
| | copy-repeated-cleanup |
| | copy-invalid-paths |

SH-37 reads the shared `tests/sh28_core_differential/sh37_*.p` fixtures and
`sh37_environment_child.p` without modifying them. New canonical bodies are
under `tests/sh39/gates/files_sh37_*.p` and `files_sh38_*.p`. Native project
manifests explicitly list the six original `@openc/standard_library` modules.
This is the retained embedded-library gate, not a disk-library substitute.
Script rows use the same rendered source and neighboring explicit manifest.
SH-37 appends its original `test-exit=0` wrapper except where `process.exit`
terminates execution; SH-38 retains `process.exit(main())`.

## Preserved assertions

- Exact stdout bytes, empty stderr, and exit 0 are asserted for each row.
  NUL and invalid UTF-8 input bytes are passed unchanged through the parent's
  capture helper. Reports contain readable JSON text plus lossless stream hex.
- SH-37's helper executable is built afresh. `SH37_HELPER` and `SH37_VALUE`
  are set in the controller's process environment; `SH37_MISSING_9779345` is
  removed. All three original values, including missing/empty values, are
  saved and restored. Calls using this scoped environment must be serialized
  within one controller process, as in the retained gate loop.
- Compiler builds retain 256 MiB process/job and 64 MiB peak-working-set
  guards, assignment before resume, timeouts, separate output/error capture,
  and bounded capture. Native builds have a 120-second timeout and 8 MiB
  combined output ceiling. Runtime rows use 1 MiB combined output; SH-38 has
  a 120-second/128 MiB private limit. SH-37 retains its 30-second/64 MiB
  path-scratch check and 60-second timeout for other rows. The parent helper's
  hard job ceiling is 256 MiB; tighter retained private limits are also checked
  against captured process and job peaks. All three reported peaks must be
  positive; fabricated empty measurements cannot pass.
- SH-38 fixture setup creates actual binary data, a hard link, an exclusive
  source lock, or a temporary DACL as appropriate. Denial uses the original
  protected deny/allow SDDL, masks 1 or 2, and restores the original DACL and
  protection state before independent inspection. No access-denied row is
  replaced by a missing-path or precomputed-result check.
- Independent enumeration compares the **entire actual file set**, every
  expected byte and SHA-256, absence of temporary/copy staging residue,
  absence of an accidentally created missing parent, hard-link volume/file
  identity, and the original selected-temporary parent/name/removal checks.
  The binary fixture remains 1,048,593 bytes. Cleanup cases run 128 iterations
  and independently parse `handles.txt`, requiring positive before/after counts
  and growth at most two. Extra files, altered bytes, wrong links, leaked stage
  files, or failed security restoration fail their row.

The gate uses a private immutable joined-path producer. The current native
`path.join` pointer/length cache can return stale spellings when a mutable
DBuffer allocation is reused; the verifier must not use that cache for its
changing case identifiers. A contract test covers the new producer using the
same mutated input allocation. Win32 metadata is decoded bytewise, without
alignment-dependent typed pointer casts. These changes do not modify the
shared backend or frozen public filesystem APIs.

## Bindings, partial reports, and size policy

Inventory authority hashes are pinned:

- `verify_sh37_libraries.py`: `e9f2a55702c43d0b54960426b3aab02c3d34d33ec63297cfdc3815990e6f3bb7`
- `verify_sh38_files.py`: `60fff3d707f46e7334e2054f0bbe3b0ee0d283a3db0a3bf0e7c6f317f54db52b`

Every canonical fixture and the SH-37 helper has a pinned source hash. The
controller binds and rechecks the compiler, rendered fixture source, canonical
fixture source, six public module sources, and inventory authority. Each
actual command has a command-string SHA-256 binding. Reports list every
required row, even when admission or a build fails; unavailable execution is
never filled with a successful stub. `cases_passed`, `cases_completed`,
`expected_case_count`, `expected_fixture_count`, `expected_inventory`, and
`partial` make missing execution explicit. A terminal failure still returns
false. Fresh `progress-N.json` checkpoints are valid partial, nonpassing
`RUNNING` objects after every completed row and before the first row, so an
interrupted controller retains an inspectable prefix of actual evidence.

The verifier's binary input read cap is **32 MiB**, independently of product
size policy. The product goal remains **12 MiB** and the redesign warning is
**20 MiB**, not a replacement target. Reports explicitly contain `within_target`
and `revision_required` (at or above 20 MiB). A component image above 12 MiB can
still exercise all functional cases; neither that run nor a functional `PASS`
claims overall qualification. `overall_sh39_qualified` is always false here.
The historical SH-38 verifier's original hard-limit source is unchanged.

## Native proof and reproduction

The standalone test driver is `tests/sh39/gates/files_driver.p`; it accepts
`COMPILER ROOT FRESH-OUTPUT GATE-NAME`. With no arguments it checks the complete
19/21 inventory. `files_contracts.p` tests byte-exact JSON/hex output, invalid
UTF-8 reporting, immutable path joins, handle-growth parsing, and rejection of
missing/zero/out-of-bound/timeout/output-overflow measurements.

The private native test project includes the five production files, the real
`winmd_sha256.p`, the parent's real `sh39_process_capture.p`, and the test-only
minimal private provider scope from `files_support.p`. It does not import
public disk modules into that compiler-private scope. Fixture programs still
use their explicit public module projects. This avoids mixing the private
compiler's built-in providers with the public resource/status/out APIs.

Current artifacts are under
`%TEMP%/openc-sh39-files-gates-7ae0ae8437f842fc8cd813350a62d64d/`.
The inventory and native contract executables build and run with exit 0.
The final controller also runs an absent-compiler negative probe with exit 1:
all 42 SH-38 rows remain in the report, none executes or passes, `partial=true`,
and status is `FAIL`. No unavailable row becomes an implicit pass.
Both full component runs finish with exit 0, `status=PASS`, `partial=false`,
unchanged compiler/source bindings, and successful environment restoration:

| Report | Completed/passed | Maximum runtime process/job private bytes | Maximum runtime working-set bytes |
| --- | --- | --- | --- |
| `component2-sh37-libraries/report.json` | 38/38 | 24,240,128 / 28,147,712 | 19,255,296 |
| `component2-sh38-filesystem/report.json` | 42/42 | 25,915,392 / 26,435,584 | 21,762,048 |

Every row has positive process, job, and working-set measurements. The two
fresh reports and their checkpoint/command bindings, not historical reports
or the earlier eight public filesystem tests, are the full retained-case
evidence. The native contract test separately rejects zero measurements and
other invalid resource/output/timeout states.
The compiler under test is `build-output/z28/sh39/initial/openc-integrated.exe`,
SHA-256 `9565a26dae397cb7de75061476d406ef2a083a63bce8f084a168a9f0e51f2c4c`,
12,723,712 bytes. It is above the 12 MiB goal, below the redesign warning, and
is not an overall-qualified SH-39 release.

## Refreshed all-tracks checkpoint

Fresh runs against `build-output/z28/sh39/initial/openc-all-tracks.exe`, SHA-256
`f7a9aa9c42d03707f4322a806716b50542f711da6e18c7a3b19a46a892148b3a`,
13,980,160 bytes, retain the entire inventory but do not pass:

| Fresh report | Passed | Runtime observations complete | Status/partial |
| --- | ---: | ---: | --- |
| `all-tracks-sh37-libraries/report.json` | 34/38 | 36/38 | FAIL / true |
| `all-tracks-sh38-filesystem/report.json` | 36/42 | 39/42 | FAIL / true |

Artifacts are in the same private artifact root listed above. Both runs keep
all required rows, restore the environment/ACLs, and report unchanged compiler
and source bindings. `execution-environment` and `directory-invalid-path` fail
in both SH-37 modes; `temporary-missing`, `temporary-denied`, and
`temporary-invalid-paths` fail in both SH-38 modes. All ten failures diagnose
`OPENC-OWN-EXIT-001` on unexpected-success resource cleanup paths in the retained
fixture bodies. Five native builds are rejected, so their runtime observations
are explicitly unavailable; the corresponding five script invocations complete
with rejection rather than the expected output. No fixture or expected result
was edited to hide these newer ownership-checker failures.

The image is admitted under the separate 33,554,432-byte input cap, while
`within_target=false`, `revision_required=false`, and
`overall_sh39_qualified=false`. The earlier 38/38 and 42/42 integrated-image
passes are preserved separately and do not qualify this newer image.

## Fresh ports4 cohort

The entire retained inventory was rerun on an immutable single-image copy of
ports4, SHA-256
`cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes. SH-37 remains FAIL, 34/38 passed and 36/38 runtime
observations complete. SH-38 remains FAIL, 36/42 passed and 39/42 runtime
observations complete. Both reports are explicitly partial, preserve every
row, restore environment/ACL state, and bind unchanged sources and compiler.
The same five negative fixtures listed above produce ten rejected native/script
rows with `OPENC-OWN-EXIT-001`; no fixture, assertion, or golden was weakened.
Unexpected-success owner cleanup needs a coordinated fixture review rather
than a pass waiver or an unsupported compiler-bug claim.

Artifacts are under
`%TEMP%/openc-sh39-owned-ports4-0e682ac4ce8b44689420e6f2a7594e0e/`.
The reports are `sh37-libraries/sh37-libraries/report.json`, SHA-256
`4965fd8d699ff76f86460b4e4bb0b195325b9816d9abd01b2c1409d663cd3677`,
and `sh38-filesystem/sh38-filesystem/report.json`, SHA-256
`40d97a9a796a3ad44b39c2c54fb9d7512bec6905bfe97111e02eee79610acd5d`.
All 557 frozen owned fixture files have identical before/after aggregate
SHA-256 `215123feeea9d6510a5f2e91b94017096111afbbf5f121d3d43d330e4dd9cab8`.
The separate new eight-case filesystem migration group passes on this image,
but it does not replace these retained failures. The 32 MiB verifier read cap,
12 MiB product goal, and 20 MiB redesign warning remain separate and unchanged.

## Controlled SH-38 fixture migration

The parent's fresh ports9 report at
`build-output/z28/sh39/initial/ports9-sh38-filesystem/sh38-filesystem/report.json`
confirms exactly six `cases[].status == "FAIL"` rows, not three:
`temporary-missing`, `temporary-denied`, and `temporary-invalid-paths`, each in
native and script mode. All six diagnose `OPENC-OWN-EXIT-001`. Three native
builds fail before runtime starts; the three script invocations complete with
source-check rejection. Consequently 36/42 pass and 39/42 complete, with unchanged
source/compiler bindings and explicit partial failure. There are no timeout
waivers or ignored rows. Concurrent test execution is not the cause.

The strict ownership rejection is correct. The original fixture's
`if status.code != EXPECTED_ERROR { return ...; }` includes an unexpected-success
path where its `out File` owner is initialized but never consumed. No SDK or
ownership-analysis rule is weakened. The three owned fixture bodies now add
only an explicit `if status.ok { file.close(owner); return ...; }` before the
unchanged expected-code assertion. The invalid-path fixture preserves all five
original error-code checks and failure returns. Expected stdout, empty stderr,
exit zero, filesystem assertions, public cases, native/script inventory and all
time/output/memory limits remain unchanged. The additional close call is reported
in the public-call metadata because it is a genuine defensive cleanup path.

Original authority remains `compiler/selfhost/verify_sh38_files.py`, SHA-256
`60fff3d707f46e7334e2054f0bbe3b0ee0d283a3db0a3bf0e7c6f317f54db52b`.
It is not edited or executed by the native gate. The original fixture SHA-256
and reviewed migrated SHA-256 are both pinned in the native inventory and in
`tests/sh39/gates/files_fixture_migrations.author.golden.json`, SHA-256
`b0a7d3820ae01ad7848023a07938edbb6d5e2f6bb694d19c7d9cb24f8e208df5`.

Before rendering either mode, the native gate removes only the ordered,
byte-exact approved cleanup insertions from the migrated body and requires its
SHA-256 to equal the original fixture digest. Thus this is a mechanically checked
semantic migration, not merely an unexplained new golden. The native twelve-case
contract checks each of the three valid migrations and rejects missing cleanup,
duplicated cleanup and a modified expected failure-code assertion. Every contract
passes. Rows expose `pre_migration_source_sha256` and
`semantic_migration="unexpected-success-owner-cleanup-v1"` alongside the new
`fixture_source_sha256`.

The existing ports9 embedded gate still contains the old fixture digest table;
it must not be described as passing against the new fixtures. Full refreshed
testing uses the newly native-compiled private controller and exact unchanged
ports9 as compiler under test. The next parent cohort must embed the two updated
existing gate units; no new registered unit, scalar external, API or compiler
ownership change is required. The four analogous SH-37 rows are not silently
waived or changed by this SH-38 migration.

### Complete measured migration rerun

The fresh updated native controller executes the entire SH-38 inventory against
exact ports9, SHA-256
`38d9524542581a6e058fcdb35ccf5b3f58ddf925c29d266e1809a25cf49bc499`:
**42/42 PASS, 42/42 runtime observations complete, partial false**, all compiler
and source bindings unchanged, all security restoration checks true, zero
timeouts. All six previously failing native/script rows now execute and pass;
no retained row or independent filesystem assertion is omitted.

Artifact root:
`%TEMP%/openc-sh39-files-gates-7ae0ae8437f842fc8cd813350a62d64d/`.
Report: `ports9-sh38-cleanup-migration-1/report.json`, SHA-256
`e7776fe86809212dcb1a24de0795295c8c5c7e8ca33ab9c65ca584f70c5af2d7`.
Controller: `migration-sh38-driver.exe`, SHA-256
`4a2eefae6da90116c87be0506302def0c3664c707b4cc198552edc79e3c3f830`.
The twelve native proof contracts are recorded in
`migration-sh38-contracts.run.log`. Reproduction projects are
`migration-sh38-driver.json` and `migration-sh38-contracts.json` in the same root.
They use the real shared capture and native helpers; no Python runtime is used.

The compiled controller and compiler under test are explicitly different
images. This proves the controlled migration and full retained behavior on
ports9, not that its older embedded digest table changed in place. The next
integrated image still needs its own full retained rerun. Ports9 is 15,988,736
bytes, above the 12 MiB goal and below the 20 MiB redesign warning. These are
component results, not overall qualification or historical certificate changes.
