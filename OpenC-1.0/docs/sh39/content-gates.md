# Retained native content gates

## Integration

The native MI application association uses the operating-system class
`MSFT_NetApplicationFilter` and raw property `AppPath`; `Program` is the
PowerShell-facing alias. Native provider admission now queries that live class
and verifies the property's string type, not just DLL/procedure availability.
The real administrator v106 copy-alone run passes 82 assertions with verified
owned-rule removal. Earlier failed create/cleanup evidence is retained; the
old audit-owned rule was subsequently removed with verified absence. These
component observations do not replace the required final same-binary audit.

The private entry is:

```text
unsafe bool sh39_content_gate(text name, text compiler, text root,
    text output, ref DBuffer report)
```

Pass canonical absolute paths and a fresh, nonexistent output directory. Reports
are written to `output/report.json` and appended to the supplied buffer. A false
return, missing report, failed assertion, aborted prerequisite, exhausted buffer,
or existing output directory must fail the containing qualification row. These
ports never regenerate canonical content, alter global project registrations,
reuse a legacy report, invoke Python/PowerShell/batch, or bootstrap a compiler.

Register all 12 compiler-private source units:

```text
sh39_content_gate.p
sh39_content_gate_cache.p
sh39_content_gate_common.p
sh39_content_gate_copy.p
sh39_content_gate_embedded.p
sh39_content_gate_environment.p
sh39_content_gate_fixtures.p
sh39_content_gate_imports.p
sh39_content_gate_inventory.p
sh39_content_gate_packages.p
sh39_content_gate_source_inventory.p
sh39_content_gate_vectors.p
```

Dependencies are the native resources producer, private DBuffer/JSON/SHA/path
helpers, existing ZIP writer/reader helpers, `Sh39DirectoryApi` and its UTF-16
name decoder from `sh39_workflow_freeze.p`, and the parent's
`sh39_process_capture`. No SDK imports are added. Every child command uses the
parent capture interface with Job assignment before execution, 256 MiB private
and Job-private limits, 64 MiB working-set limit, timeout, and bounded stdout and
stderr. Each observation retains its command, working directory, exit status,
streams and guard measurements. Command observations embed the parent's
`sh39_capture_report` under `measurement`, including exact stream hex, bounded
valid UTF-8 previews, real QPC timing and null exit status when unobserved.

Add one internal worker dispatch, with exactly three process arguments:

```text
openc tool content-cache-worker DLL
    -> sh39_content_gate_cache_worker(process.argument(2))
```

The controller invokes its own executable for this worker. The supplied candidate
still performs all fixture compilation. The worker is native verification
machinery, not another compiler role or a foreign-language helper.

## Retained assertion mapping

The current native metadata-register producer writes the complete maintained
required set to `compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv`. The checker
independently discovers retained inputs and unions them with explicit contract
members before checking the complete sorted fragment. Project members are
normalized within the source root. Filesystem discovery excludes only the
reviewed generated-output namespaces; explicitly registered members in those
namespaces remain required. Historical archived certificates are unchanged.

The inventory comes from `verify_sh28_final.py`, including its exact script paths
and the `--offline` requirement on content-copy-alone.

### embedded-content

Ported from `verify_sh28_content.py`:

- Two independent source-derived bundle collections, canonical identity equality,
  every generated file byte-current, and no orphan data units.
- All resource normalization, root-path/private-key exclusion, decoded/packed
  SHA-256, compression determinism and round-trip assertions. Input origin
  containment is enforced by the producer's fixed metadata inputs, SDK registry
  and authenticated SH-29 allowlist, not by reading compiled old blobs.
- All six fixed vectors and exactly 120 vectors from Python's `Random(28)`
  MT19937 integer-seeding/getrandbits/randrange sequence. The implementation is
  OpenC; a separate component test checks 10,000 words against its frozen digest.
- All nine hostile binary streams and the zero-gain-reference/literal assertion.
- Every starter module source must be `main.p` or an existing embedded resource;
  every hosted source import must be embedded or one of the two allowed raw
  Windows builtins.
- The complete original native decoder fixture: virtual-path validation,
  malformed hex streams, overlapping back-reference, lookup and SHA checks for
  every resource. Current reader/index/data sources are frozen into a small
  probe project, built by the candidate, then only its EXE is copied into a
  foreign directory. Execution must succeed, stdout must end with the exact
  retained PASS marker, and the directory must still contain only that EXE.

SH-39's registered SDK inputs and base64 literal encoding replace the historical
15-module/hex generation policy, without removing its assertions. The native
producer must already have generated a current canonical source tree; this gate
is read-only with respect to that tree.

### content-cache-coff

Ported from `verify_sh28_content_cache.py`'s final-matrix `--compiler` path; no
local three-generation bootstrap or fixed-point claim is substituted for the
separate final bootstrap proof.

The complete original cache probe is compiled as a DLL, ordinary PE and
restricted module-COFF set. A native exported thread procedure and OS thread
controller replace ctypes/ThreadPoolExecutor, preserving:

- 16 ready/barrier-synchronized threads, each making 256 first-cache touches;
  one nonzero eight-byte-aligned table pointer, sentinel count 4,096 and exactly
  3,072 live table bytes.
- 16 synchronized readers, eight passes each, all resources in ordinal-rotated
  order, one stable nonzero view per resource within and across every thread.
- Deliberate cached-length corruption, error code 3, lock reacquisition and
  restored successful publication; a leaked lock fails the bounded worker run.
- Exact live bytes `3072 + total_decoded_bytes + resource_count`, unchanged
  sentinel 4,096, count <=192, and the explicitly revised SH-39 decoded budget.
- Both produced PE and COFF executables copied into a foreign directory and run
  successfully with the retained PASS marker, no compiler, sources or runtime
  DLL alongside them. The controller checks that directory's exact membership.

The test DLL is loaded by absolute path with DLL-directory/System32 search flags.
It is a newly compiled test artifact, not a product dependency. Failure to create
or join all worker threads terminates that worker process rather than freeing
storage or unloading code while threads could still be using it.

### source-inventory

Ported from `verify_sh28_source_inventory.py`, with `require_plan=true` as used by
the retained final matrix. Discovery preserves all original SH-28 source globs,
canonical compiler membership, explicitly named historical tests, recursive
SH-28 test trees excluding `__pycache__`, Python test globs, and non-source list.
It additionally covers SH-39 source/test/doc trees and current registered SDK
source members; these additions are not a waiver of historical coverage.

The gate checks source/non-source completeness-contract membership, nonempty
authored files, the complete sorted release-additions fragment, release-plan
membership, implementation-inventory membership, all inventoried raw SHA-256
values with the original CRLF-to-LF fallback, and canonical compiler registration.
Only explicitly registered non-source fixtures in the added `tests/sh39/` tree
may be empty; they must still exist. This includes expected-output and ownership
fixtures. Historical required nonempty files are not exempted, and empty `.p`
sources remain errors.
Unreadable or oversized existing regular files cannot be silently treated as
absent and skipped. Reports are structural evidence only, not a release claim.

### reproducible-packages

Ported from `verify_sh28_packages.py`, `verify_native_release_plan.py`'s source
coverage checks, and `sh28_size_budget.py`'s complete PE inspection. It requires
the full inventory/plan checks before packaging. The explicitly revised SH-39
policy is a 12 MiB goal, a 20 MiB architecture-review warning, and an independent
32 MiB verifier input cap. Every gate records the complete compiler SHA-256,
bytes, goal-met flag, actual positive goal deviation and review-required flag,
and verifies the compiler remains byte-identical afterwards. Above-goal images
can therefore be inspected without claiming that the size goal is met.
Historical SH-28 certificates and the old verifier's hard limit are unchanged.

It computes the sorted source `MANIFEST.sha256`, independently writes both source
archives and both copy-only-EXE shipping archives, then reads all four back.
Checks include exact membership, authored bytes, CRC/local/central consistency,
ZIP_STORED, DOS 1980-01-01 midnight, Unix create-system, `0100644` attributes,
identical independent archive pairs and unchanged compiler SHA-256. It never
signs, commits, tags, uploads or publishes anything.

Private ZIP writers still bound members to 16 MiB and archives to a 64 MiB readback;
the shipping verifier can independently read the complete compiler up to 32 MiB.
resource/source sets are bounded to 16,384 names. Unsupported capacity or path
spelling fails closed, never omits a member. Current retained release-plan paths
are ASCII; the safe-path check rejects unsupported spellings before ZIP output.

### content-copy-alone: functional port complete, full gate blocked

The native functional workload ports every assertion in
`verify_sh28_content_standalone.py`: exact copied compiler and size, help,
canonical rule length/hash, named const-pointer casts with 1/2/4 source chunks,
exact chunk timings and PE byte equality, missing-import diagnostics/no output,
all three starter memberships, collision preservation, check/test/build/script,
OS-only PE imports and User32 presence, formatting/project preservation, explicit
module override, invalid virtual paths, independent EXE-only execution, no
installation/extraction directories, and valid/invalid rule explanations.

Only the EXE is initially copied to the foreign working directory. Before child
execution, PATH becomes exactly the Windows system directory and OPENC_HOME and
OPENC_ROOT are removed. Children still run through the parent capture interface;
no alternate subprocess implementation is used. This temporary environment
change is process-local, restored on function exit, and requires serial gate
execution within a controller process. Separate controller processes can run in
parallel. The window fixture is built and inspected, never executed.

**This is not a full passing copy-alone gate.** The final matrix supplies
`--offline`. Its original helper requires unique exact-copy identity, running
MpsSvc, effective ActiveStore profiles/rule, raw CIM enforcement-status array
semantics, stable active profile mask, local-rule merge and excluded-interface
checks, post-workload verification, and verified absence from both persistent
and active stores. Local COM configuration alone cannot prove these assertions.
The current source implements the provider in embedded OpenC through Windows
MI/NetSecurity, the Service Control Manager and FwPolicy2. It does not invoke
the old PowerShell helper. The gate now creates and verifies the exact-copy
outbound block before any compiler/program workload, verifies it again after
the workload, and conditionally removes only its identity-bound owned rule.
Pre-mutation authorization is persisted after proving both stores absent and
hashing the complete copied image. Cleanup uses that separate ownership record
even if the create actor exits or times out before publishing its final report.
Raw MI types, flags and array values are retained rather than formatted as enum
scalars. Unknown propagation is bounded to 5,000 ms and 26 attempts; explicit
denial fails immediately. Changed profile masks require revalidation.
Removal validates owned identity and the exact application filter independently
of journaling. An unwritable/full journal cannot suppress the owned delete;
missing evidence still prevents a passing verdict. The parent retains its
request and observed creation authorization in memory before the workload.
Cleanup supplies the retained JSON request over stdin, so losing a request file
does not strand the owned rule. `--request=-` accepts one bounded UTF-8 JSON
line. If a fresh removal-evidence directory cannot be created, removal is still
attempted without overwriting existing evidence and the actor returns failure.

The development fault backend uses real client MI instances without changing
firewall policy. Its 48 vectors cover the 22 retained helper-test families,
including hash changes, rollback, raw arrays, invalid profiles/COM contexts,
propagation, active-store residue, seed copying and a real negative CLI child.
These fault runs are explicitly not real isolation qualification.
The local non-administrator end-to-end attempt reaches the real policy provider
and fails with access denied before any workload or mutation. All 87 gates
remain required; an administrator-capable positive run and complete same-image
qualification are still needed. This source is not a passing certificate.

## Executed evidence

All component builds use isolated helper snapshots, not a parallel full compiler
build. No canonical generated files are written by these tests.
The runtime runs were repeated using the supplied
`build-output/z28/sh39/initial/openc-runtime2.exe` (12,539,392 bytes). The final
isolated controller and component-test executables also compile successfully
with that candidate.

- On the isolated real-input 153-resource snapshot, embedded-content passed
  427 assertions with two guarded child commands. This includes actual foreign
  EXE-only decoder execution, not a decoder function called inside the compiler.
- Cache/COFF passed all native race/allocation checks and six guarded child
  commands, including actual DLL concurrency and PE/COFF copied-alone execution.
- Copy-alone ran 35 functional child commands with only the exact copied compiler
  available initially and foreign toolchain paths removed. All functional
  assertions passed; the report correctly remained FAIL on the mandatory missing
  offline provider, not PASS with a smaller workload.
- The live, mid-integration source tree correctly fails inventory/release
  coverage/digests. No metadata was rewritten to manufacture a PASS. The complete
  live reproducible-package gate is not claimed passing while those prerequisites
  remain stale. Actual goal deviation is independently reported under SH-39's
  revised policy, rather than silently rejecting an above-goal image as unreadable.
- `tests/sh39/content-gates.p` and `content-gates-main.p` passed the 10,000-word
  RNG digest, all codec vectors, coverage-set parsing/sorting/deduplication,
  deterministic source/shipping archive pair readback and negative mutations of
  dates, create-system and authored payload bytes. These archive helper tests
  are component evidence, not release-package qualification of a synthetic tree.

Build the two test units with these private gate/helper units and omit the normal
compiler main. No arguments runs codec/RNG/set tests; one fresh output-directory
argument additionally runs archive creation/readback/mutation tests. Parent
integration remains responsible for source registration, worker dispatch,
full-image measurement, frozen provenance and retained-matrix availability.

## Integration checkpoint

The 12 gate units and 11 resource/asset producer units are coherent and registered
in the shared compiler project. On 2026-12-11 both isolated controller/component
executables compile with `%TEMP%/openc-sh39-ownership-build/openc-compact3.exe`.
That exact candidate is 14,075,904 bytes, SHA-256
`fa2fe6394d1cb61d8fe8403d89d90f11ed2ba60d51e4c1f654df1f94eff0509d`:
1,492,992 bytes above the goal and below the architecture-review warning.
This component build is not a full self-host/bootstrap claim.

All five gate runs and both read-only producer checks were attempted against
that binary and the current canonical source tree. Reports are under
`%TEMP%/openc-sh39-resources-native/compact3-content-checkpoint/`:

| Check | Observed result |
| --- | --- |
| assets `--check` | PASS: 40 icons, 68,445 packed bytes |
| resources `--check` | FAIL: unregistered SDK `stream_fs.p` |
| embedded-content | FAIL: source-derived bundle discovery; 145 assertions, two actual decoder child commands |
| content-cache-coff | PASS: 15 assertions, six guarded child commands, actual DLL races and copied-alone PE/COFF execution |
| source-inventory | FAIL: required discovery rejects unregistered SDK source; three assertions |
| reproducible-packages | FAIL: same required inventory prerequisite; four assertions, no archives manufactured |
| content-copy-alone | FAIL: 24 assertions, eight actual child commands; console starter ownership diagnostics and missing mandatory offline provider |

The copy-alone run passes the named-pointer cast fixture at all three source
chunk counts, then the candidate's console starter `check` returns five
`OPENC-OWN-EXIT-001` errors: module 3/source 0 at bytes 2565, 3530, 22451 (twice),
and module 7/source 1 at byte 8085. Later functional phases are not claimed run.
The separate offline-provider requirement remains an explicit failure.

The current native unit/component tests pass RNG/codec/coverage checks,
source/shipping archive pairs and negative mutations, plus above-goal PE
inspection, the exact 32 MiB boundary, oversized rejection and invalid section
rejection. The parent still owns SDK source registration, canonical regeneration,
metadata fragment integration, freshness and final-matrix availability. No
canonical generated output, global project or availability flag was changed by
these runs. The newer cache-family breadth was paused before creating files.
