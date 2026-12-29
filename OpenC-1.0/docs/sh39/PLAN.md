# SH-39 — self-contained OpenC automation

Status: implementation and acceptance contract, not a qualification certificate.
Completed execution status belongs to the repository-root qualification record.

The user-authorized [assessment policy v2](assessment-policy.md) separates
comparative performance warnings from blocking correctness, completeness and
absolute resource limits. All 87 entries and 20 generations still execute;
historical certificates are not rewritten.

The owner also explicitly deferred dormant research, not current tooling or any
product gate. [The bounded deferral catalog](deferred-research.md) preserves the
eight archived workflow identities and enumerates 38 research sources. These
are warnings, not native-port passes or replacement product evidence.

[The maintained-tool review](maintained-tool-review.md) records current native
operations and explicit historical retirements separately from that original
census. Historical GUI certificates are preserved, not re-certified. The old
milestone entrypoints now explicitly name the current native product matrix.

## Product and size policy

OpenC is one self-contained executable. Compiler, scripting, evaluation,
editors, reference resources, libraries, generators and first-party development
workflow implementations must be available from that executable. An external
Python installation, PowerShell/batch implementation, unpacked tool payload or
helper executable is not a substitute for an embedded implementation.

The executable size target is **12 MiB (12,582,912 bytes)**. **20 MiB
(20,971,520 bytes) is a revision warning**, requiring an explicit architecture
and size-reduction review; it is not the new target. Reports must show actual
size, target deviation, warning state and section/resource contributions.
Exceeding the target must never be silently reported as meeting it. Historical
SH-38 certificates retain their original hard limits and identities.

Operating-system services remain platform dependencies. Git and independent
comparison compilers are named external tools only for operations explicitly
requiring them; ordinary compilation and first-party generation must not need
those tools or a foreign scripting runtime. Repository source is input, not a
missing runtime component. Tool implementations themselves must be embedded.

## Parallel implementation tracks

1. Filesystem, paths, text and bounded streaming I/O.
2. Typed collections, streaming structured data and incremental hashing.
3. Native reference/metadata generators using the actual compiler frontend.
4. Native resource compression, packaging inputs and image/asset processing.
5. Native bootstrap, qualification and CI workflow orchestration.
6. Host measurements, archive APIs and dependency inventory/audit.

The parent integrates shared command dispatch, compiler/source registration,
native API admission, embedded resources and the exact-build qualification.
Existing status/out, ownership, Unicode, cleanup and security boundaries remain.
New APIs require both passing and negative fixtures and generated reference
coverage. Full Reference remains the first reading path.

## Required embedded entry points

`openc tool` discovers the first-party automation commands. The work includes
`reference`, `metadata`, `resources`, `assets`, `bootstrap`, `qualify`,
`workflow`, `host`, `audit` and `size`. Commands must implement their work in
OpenC; launching an old foreign-language script does not count as a port.
Check modes are read-only and fail on stale, missing or malformed inputs.

All active first-party Python/PowerShell/batch entry points need an explicit
replacement and call-site migration. An inventory records historical inputs,
independent oracles and optional external tools separately. Moving first-party
work to an exception list does not complete the migration. Historical retirement
must be explicit, source-addressed, outside the unchanged required product
matrix, and visibly reported as not ported or passed.

## Evidence and completion

- Exercise actual generation, not checked-in output copying or mocked success.
- Run normal first-party workflows with foreign scripting runtimes unavailable.
- Preserve independent validation instead of making OpenC its only judge.
- Preserve all retained SH-38 acceptance/qualification obligations and add
  migration, dependency, generator drift and public-API negative tests.
- Bind a source freeze, resource inventory, bootstrap lineage and every gate
  to the same executable. Require twenty native generations and a fixed point
  for generations 2–20, with existing compiler resource guards retained.
- Record full same-binary results, not assembled component passes. Missing
  workflows or unported first-party gates are failures, not completion.
- Report target-size compliance and the 20 MiB revision warning independently.

GUI polish, a new target and publication are not part of this milestone. No
commit, push or release is implied by implementing the milestone.
