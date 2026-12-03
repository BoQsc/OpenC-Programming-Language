# OpenC authored implementation-source inventory

Evidence state: **SOURCE-COMPLETE BY INVENTORY — EXECUTION EVIDENCE RECORDED
SEPARATELY**

## Canonical compiler

The canonical OpenC compiler contains the complete native Windows frontend,
semantic/IR pipeline, OpenC-owned x64/PE32+ backend, conformance runner, and the
SH-9 public `check`, `run`, version, target, rule-explanation, and
human/machine diagnostic surface plus the SH-10 native formatter,
project-context inspector, and deterministic test runner, and the SH-11 native
stdio JSON-RPC lifecycle, synchronized diagnostics, and document formatter in
canonical `.p` source. SH-12 adds the bounded synchronized project workspace,
document symbols, typed hover, project navigation/references, deterministic
completion, and validated safe rename in canonical `.p` source. SH-13 adds
native phase timing records and indexed lowering lookups. SH-15 through SH-18
add the Windows x64 ABI/encoder, PE writer/runtime, WinMD reader/projection, and
friendly Windows modules. SH-19 makes the direct backend compiler-capable and
removes C, TinyCC, D, Python, an assembler, and an external linker from normal
compilation while keeping the OpenC tree as sole compiler authority.
SH-21 makes required workflow and release orchestration OpenC-native. SH-22
adds the OpenC-owned PE/COFF ecosystem: object, DLL, static/import-library,
resource/manifest, subsystem, and secure dynamic-link support plus its
40-check native audit. SH-23 adds optional COM and WinRT projections with
native GUID/HRESULT, IUnknown vtable, apartment, HSTRING, and activation
factory execution plus a 33-check native audit. SH-24 and SH-25 add the
first-party editor, resilience, deterministic VSIX, clean-profile validation,
and finalization gates. SH-26 adds hash-locked GitHub publication evidence;
SH-27 adds bounded public-asset verification and production-performance plans.

The authored SH-28 sources add the embedded content provider and deterministic
compressed bundle, project templates, synchronized process-owned content cache,
script/evaluation/session implementation, editor/terminal and native window
hosts, and shared Win64 bridges. The source contract records the generated bundle
units, their generator and manifest, build/size helpers, and verification tools.
This registration is structural inventory evidence; it does not claim that the
complete SH-28 workbench or its release qualification has finished.

## Legacy bootstrap and comparison material

The earlier D implementation under `compiler/source/` and
standard-library-only Python implementation under
`compiler/bootstrap/python/` remain available for historical audit and
optional differential investigation. They cannot override the canonical
OpenC compiler or the standard, are not required by the native compiler, and
are excluded from the standalone distribution.

## Runtime

The OpenC-owned CRT-free Windows runtime covers startup, checked failures,
UTF-8/text, process-heap memory, console, files, environment, process state,
and cleanup. Legacy D and C provider sources remain optional audit material;
Linux and freestanding hooks remain optional future targets.

## Standard library

Canonical OpenC provider source and legacy D source exist for:

```text
system.io
system.memory
system.file
system.path
system.process
system.text
windows.resources
windows.com
windows.winrt
```

## Tools

Concrete source exists for the unified `openc` driver, formatter, LSP,
explain, info, validation, executable runner, package
manifest/archive/verification tools, and classical/parenthesis command
normalization.

## Tests and conformance

Authored D and Python tests, 278 imported/current Core fixtures, five
maintained programs, six demo projects, native daily/full/release workflows,
performance budgets, the 12-case public native CLI verifier, the 21-case
native project-workflow verifier, the 19-case native language-service verifier,
the 23-case native semantic-language-service verifier, the SH-19 63-check
native-backend and 6-check memory-guard verifiers, the SH-22 PE/COFF fixture
and 40-check audit plan, the SH-23 COM/WinRT fixture and 33-check audit plan,
the SH-27 public-release streaming verifier, transcript schemas and session fixtures,
build scripts, test drivers, release scripts, schemas, and
source-completeness contracts are included.

## Machine-readable inventory

See:

```text
SOURCE_COMPLETENESS_CONTRACT.json
SOURCE_IMPLEMENTATION_INVENTORY.json
SOURCE_COMPLETENESS_REPORT.json
```

These records establish source presence only. They do not establish
compilation, execution, conformance, platform correctness, or release
readiness. Those claims require the separate executed evidence.

While SH-28 source integration is active, inventory hashes are **draft working-tree
snapshots**, not release hash pins. Refresh them after compiler integration is
finished, immediately before freezing qualification inputs. The raw workspace
SHA-256 is retained alongside `canonical_lf_sha256`; the latter explicitly
accounts for Git CRLF/LF checkout conversion in source-eligibility checks.
The final qualification fingerprint still hashes every actual checkout byte.

`compiler/selfhost/verify_sh28_source_inventory.py` checks SH-28 coverage and
the explicit `compiler/selfhost/SH28_SOURCE_RELEASE_ADDITIONS.tsv` integration
list. `register_sh28_sources.py` refreshes the contract, release-plan membership
and hashes without editing the canonical compiler project. Use `--require-plan`
as the eligibility gate. It rejects missing canonical module registrations,
missing release inputs and stale source-content hashes. The inventory check
never edits that plan. Source presence remains separate from execution and
release qualification; see `docs/SH28_QUALIFICATION.md`.
