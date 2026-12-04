# Release source and operations

Start with the [developer reference](../docs/REFERENCE.md) and
[capabilities and availability](../docs/CAPABILITIES.md). They distinguish the
Core language, public APIs, execution modes and supported target from repository
interfaces and local previews.

## Current publication: OpenC 1.1.0

The compiler/workbench release is **1.1.0**; the Core language level remains
**1.0**. The supported target is **Windows x86-64 Hosted**, with the workbench on
Windows 10 version 1809+ or Windows 11.

The primary public delivery is one `openc.exe`, not the historical multi-asset
standalone archive layout:

| Published asset | Bytes | SHA-256 |
| --- | ---: | --- |
| `openc.exe` | 8,506,880 | `9e45c42a66b7c533c503ab117b42cba273811a98a7a1894e184574446d711b6d` |

[PUBLICATION_STATUS.md](PUBLICATION_STATUS.md) records the release URL, source
commit, workflow and immutable asset identity. Use
[standalone Windows instructions](STANDALONE_WINDOWS_README.md) for this delivery
and [the support policy](SUPPORT_POLICY.md) for its boundaries.

The released workbench includes native compilation, bounded script/eval/REPL
execution, templates, terminal and graphical editing, and allowlisted embedded
library/help content. Normal product operation does not require the historical
D, C, Python or TinyCC toolchains, a separate CRT, an assembler or an external
linker. Generated native programs execute independently of the compiler.

Later desktop-first, scratch-save, Explorer and association integrations are
local previews. They are not modifications to the published asset and are not
fully qualified public releases merely because selected tests passed. See the
capability map and the preview distinctions in [WORKBENCH](../docs/WORKBENCH.md).

## Release authority and source

A release is generated from one recorded state of the canonical tree. Release
archives are never edited as development sources. Source snapshots, compiled
tool artifacts and optional design-history collections have distinct roles.
A passing candidate or `RELEASE_READY` record is not a publication act: owner
authorization and recorded publication identify a released artifact. Existing
published payloads, tags, hashes and evidence are retained unchanged; corrected
artifacts receive their own version and qualification.

Current maintainer entry points are the
[build/test/release runbook](LOCAL_BUILD_TEST_RELEASE_RUNBOOK.md),
[release authority](RELEASE_AUTHORITY.md), and
[qualification documentation](../docs/SH28_QUALIFICATION.md).
The retained [SH-28 release draft](SH28_RELEASE_DRAFT.md) is a historical
pre-publication checkpoint, not a pending-publication claim about 1.1.0.

## Historical 1.0 packaging and milestone records

The chronology below is retained for its original evidence and packaging
lineage. Its release-scope, package-layout and then-current milestone statements
refer to those historical checkpoints, not the current 1.1.0 delivery. Follow
the matching tag/archive instructions when reproducing an older release.
Published 1.0.x identities are recorded in the historical sections of
[publication status](PUBLICATION_STATUS.md).

OpenC 1.0 uses the Windows x86-64 Hosted scope in `RELEASE_SCOPE_1.0.md`.
Licensing/governance is ratified and all required candidate gates pass.
`RELEASE_READY` authorizes artifact preparation; only a subsequent owner
publication act marks an immutable artifact `RELEASED`.

The SH-6 Windows standalone package and its RC9 successor refresh are built by
`build_standalone_windows.py`, used as a relocated self-hosting environment,
and verified by `verify_standalone_windows.py`. The immutable RC8 commands,
roles, results, and hashes are in `SH6_STANDALONE_EVIDENCE.md`; RC9 raises the
packaged conformance gate to 278/278. Its published evidence and successor
milestone are in `RC9_STANDALONE_EVIDENCE.md`. Package-user instructions are
in `STANDALONE_WINDOWS_README.md`.

SH-8 native developer/release hardening is implemented by
`scripts/windows_native_workflow.py` and `windows_native_release.py`. The
native compiler is resolved by default, full/release validation is fresh, and
the retained D seed is not executed. Commands, budgets, and measurements are
recorded in `SH8_NATIVE_WORKFLOW_EVIDENCE.md`.

SH-9 native CLI and diagnostics are implemented in the OpenC-authored
compiler and verified by `scripts/verify_sh9_cli.py`. The standalone verifier
requires all 12 public CLI cases, including `check` machine records, human
diagnostics, `run` argument forwarding, and active/historical rule
explanation. Evidence is in `SH9_NATIVE_CLI_EVIDENCE.md`.

SH-10 native project workflows are implemented in the OpenC-authored compiler
and verified by `scripts/verify_sh10_project_workflow.py`. The standalone
verifier requires all 21 formatter, context-inspection, deterministic
discovery/execution, stable-record, and failure-classification cases. Evidence
is in `SH10_NATIVE_PROJECT_WORKFLOW_EVIDENCE.md`.

SH-11 native language-service lifecycle, diagnostics, and formatting are
implemented in the OpenC-authored compiler and verified by
`scripts/verify_sh11_lsp.py`. The standalone verifier requires all 19
JSON-RPC lifecycle, synchronization, rule-ID diagnostic, SH-10 formatting,
error-state, framing, and deterministic-transcript cases. Evidence is in
`SH11_NATIVE_LANGUAGE_SERVICE_EVIDENCE.md`.

SH-12 native semantic language intelligence is implemented in the
OpenC-authored compiler and verified by
`scripts/verify_sh12_semantic_lsp.py`. The standalone verifier requires all 23
project symbol, typed hover, definition/reference, completion, safe-rename,
root-isolation, synchronization, schema, and open-order determinism cases.
Evidence is in `SH12_NATIVE_SEMANTIC_LANGUAGE_EVIDENCE.md`.

SH-13 native throughput and implementation independence added first-party build
phase records, indexed OpenC lowering, a tightened byte-identical rebuild
budget, canonical OpenC-only compiler authority, and standalone packages that
exclude D/Python source and DUB manifests. TinyCC remained an explicit packaged
backend dependency through SH-18. Evidence is in
`SH13_NATIVE_THROUGHPUT_INDEPENDENCE_EVIDENCE.md`.

SH-14 compiler throughput convergence and stability is complete. Its
absolute/relative clean-build, small/incremental, scaling, closure, memory,
correctness, workflow, and 20-run stability gates pass; evidence is in
`SH14_COMPILER_THROUGHPUT_CONVERGENCE_EVIDENCE.md`. SH-15 Windows x64 ABI and
machine-code substrate is also complete: its ABI, LLP64 layout, typed encoder,
relocation, unwind, deterministic closure, and executable-probe gates pass
25/25. Evidence is in `SH15_WINDOWS_X64_ABI_MACHINE_CODE_EVIDENCE.md`. SH-16
PE32+ and CRT-free runtime is also complete: direct deterministic image
emission, imports, relocations, TLS, unwind, UTF-8, heap, files, cleanup, and
execution pass 34/34 without a Microsoft CRT, assembler, or external linker.
Evidence is in `SH16_PE32_PLUS_CRT_FREE_RUNTIME_EVIDENCE.md`. SH-17 Win32
Metadata and deterministic raw projection is complete; evidence is in
`SH17_WINMD_RAW_PROJECTION_EVIDENCE.md`. SH-18 idiomatic Windows modules are complete; see
`SH18_IDIOMATIC_WINDOWS_MODULES_EVIDENCE.md`. SH-19 compiler-capable native
backend and TinyCC exit is complete; evidence is in
`SH19_COMPILER_CAPABLE_NATIVE_BACKEND_EVIDENCE.md`. SH-20 public throughput
convergence is complete. SH-21 required OpenC-native workflow and release
ownership is complete, including deterministic standalone/source ZIP pairs
and relocated closure; see
`../compiler/selfhost/SH21_COMPLETION_EVIDENCE.md`. SH-22 PE/COFF ecosystem
completeness is complete with a relocated 40/40 native artifact audit; see
`../compiler/selfhost/SH22_COMPLETION_EVIDENCE.md`. SH-23 optional COM/WinRT
projection and SH-24 native editor/resilience work are complete; see
`../compiler/selfhost/SH24_COMPLETION_EVIDENCE.md`. SH-25 Windows 1.0
finalization and independent-review intake is complete. SH-26 final GitHub
publication and 15/15 remote verification are complete; see
`SH26_GITHUB_PUBLICATION_EVIDENCE.md`. SH-27 post-release integrity and
production performance expansion is active. Its deterministic bounded corpus,
successful clean-host four-compiler run, and honestly open large-source deficit
are recorded in `SH27_PRODUCTION_CORPUS_EVIDENCE.md`.

The final publication set was assembled and verified by the hash-locked GitHub
Actions workflow at the repository root. It emitted the artifact layout,
mandatory checksum list, and schema-valid owner authorization record, created
the immutable annotated tag, published the release, and streamed every public
asset back for exact verification. The earlier Python builders remain optional
historical/local release tooling.

The current owner authorization and public-tag state is recorded in
`PUBLICATION_STATUS.md`.
