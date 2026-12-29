# OpenC roadmap

## SH-39: self-contained automation and development tooling

The current implementation work is [SH-39](docs/sh39/PLAN.md): embed real
OpenC replacements for first-party Python, PowerShell and batch workflows,
alongside the library, metadata, process and resource facilities they need.
The product remains a single self-contained executable. Its size goal is
12 MiB; 20 MiB is a revision warning, not a replacement goal or permission to
move required tools into external payloads. See the [size policy](docs/sh39/size-policy.json).
Completion requires complete exact-build evidence, not component passes.

## SH-38: friendly scripting and automation

The preceding milestone is [SH-38](docs/SH38_QUALIFICATION.md): one typed language
for native programs, scripts and interactive cells; explicit `text(...)`
construction and a short public scripting facade; bounded data, JSON, numeric,
process, network, document and binary APIs; and seven maintained acceptance
programs. The [proposal](proposals/0002-friendly-scripting/proposal.md) records
the complete scope, limits and deliberate exclusions. The full reference stays
first; the [scripting guide](docs/sh38/SCRIPTING.md) is the practical path.

Completion requires all 62 retained SH-37 groups plus the SH-38 groups on one
source-frozen executable, pinned twenty-generation bootstrap and fixed point,
actual independently driven 2,000-connection HTTP load, and the complete binary
under 12 MiB. Component passes are not completion. GUI polish is out of scope.

## SH-37: everyday language and libraries

The preceding compiler/library milestone is [SH-37](docs/SH37_QUALIFICATION.md):
source-local imports and consistent type construction; public bounded input,
numeric/text conversion, filesystem traversal and supervised process execution;
three maintained CLI programs; generated/tested contracts; strict same-binary
compiler qualification under 12 MiB. GUI work and a new release are excluded.
Its evidence must identify the exact source fingerprint and executable hash.

## Historical release context

[OpenC 1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0) is the published SH-29 single-binary
Windows x86-64 Hosted workbench. SH-27 production-performance and integrity
work is complete at the recorded 1.0.1 release. Core remains at language level
1.0. Compiler/workbench versions and language authority are separate.

Workbench improvements shipped in 1.2.0 include desktop-first startup,
automatic scratch saving, clearer Run/error handling, Explorer integration
and association toggles. See [WORKBENCH](docs/WORKBENCH.md). Qualification is
bound to source `3b1f3f4` and tree-identical merge `6138b56`; later source or
documentation edits do not inherit it. The [exact qualification record](VERIFICATION_STATUS.md)
also discloses the binary's deliberately retained 1.1.0 labels and CI boundaries.

## SH-30: practical guide and full reference

The source now has two reading paths: [Full Reference](docs/REFERENCE.md)
first, followed by the [Practical Guide](docs/PRACTICAL_GUIDE.md). The reference
includes [Foundations](docs/FOUNDATIONS.md) and
[Engineering Practices](docs/ENGINEERING_PRACTICES.md). Both paths include
canonical tested examples and generated expected results from the same files.
Short type names such as `File` are ordinary typed code, independent of script
or native execution. No new import semantics are introduced.

Generation, source registration, both-path navigation, actual example execution
and retained regressions are bound by the fourteen-gate
[SH-30 qualification contract](docs/SH30_QUALIFICATION.md). Completion requires
one final fixed-point candidate under 12 MiB. Local test windows start minimized
where possible; visible layout/dialog/Explorer checks run on the hosted desktop.
The published 1.2.0 asset remains the immutable SH-29 release.

## Completed SH-29: reference and capability discovery

The primary entry is the [developer reference](docs/REFERENCE.md), followed by
the [capability map](docs/CAPABILITIES.md) and actual
[API declaration catalog](docs/reference/API_CATALOG.md). The full work order
and completion gates are in [the documentation plan](docs/DEVELOPER_REFERENCE_PLAN.md).

The completed work followed this order; maintenance preserves these priorities:

1. Expose all supported possibilities and limitations by target and execution
   mode. Correct outdated current-facing claims in existing pages.
2. Complete direct-lookup language, library and tool reference coverage.
   Generate API/command/diagnostic inventories, capability tables, example
   inclusions and navigation from authoritative inputs where applicable.
   Require deterministic generation and CI drift/coverage checks throughout.
3. Provide a searchable offline reference and example-opening workflow from
   the same maintained sources. Keep the complete executable under 12 MiB.
4. Add task-oriented recipes and complete, executable examples.
5. Build progressive learning material and guided useful projects on top.

The implementation now includes explanatory contracts for all public APIs,
the searchable CLI/GUI/terminal reference, generated topic/API/diagnostic
navigation, canonical runnable recipes and the progressive file-report guide.
Generated outputs and their inputs have read-only freshness checks and
negative drift probes. All ten gates of the
[single-candidate contract](docs/SH29_QUALIFICATION.md) passed in
[run 47318807845](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/47318807845), including network isolation,
all example cases and the complete 12 MiB size gate. The qualified executable
is 9,698,816 bytes; SH-29 is complete and published as 1.2.0.

## Completed engineering milestones

| Milestones | Result and record |
| --- | --- |
| SH-0 through SH-4 | Frontend, semantics, historical bootstrap and self-hosted closure; retained in [compiler history/design](compiler/design/REFERENCE_IMPLEMENTATION_LAYOUT.md). |
| SH-5 through SH-8 | Historical C/TinyCC bootstrap, packaging, native validation and workflow hardening; superseded as the default backend by SH-19. [RC9 record](release/RC9_STANDALONE_EVIDENCE.md) |
| SH-9 through SH-12 | Public commands, project workflow, diagnostics and language-server/editor semantics. [SH-12](release/SH12_NATIVE_SEMANTIC_LANGUAGE_EVIDENCE.md) |
| SH-13 through SH-18 | Throughput work, Windows ABI/machine code, direct PE runtime, metadata and friendly Windows modules. [Native architecture](compiler/design/WINDOWS_NATIVE_INDEPENDENCE.md), [Windows modules](standard_library/WINDOWS_MODULES.md) |
| SH-19 through SH-21 | First-party compiler-capable backend, native build/test/release ownership and removal of C/TinyCC from normal compilation. [SH-19 evidence](release/SH19_COMPILER_CAPABLE_NATIVE_BACKEND_EVIDENCE.md) |
| SH-22 through SH-26 | PE/COFF ecosystem, optional Windows COM/WinRT, editor resilience, finalization and publication. [1.0 publication history](release/PUBLICATION_STATUS.md#immutable-100-publication-history) |
| SH-27 | Production C/D comparisons, bounded memory, cache/package and representative-project certificates, followed by published 1.0.1. [Final qualification](compiler/selfhost/SH27_1_0_1_QUALIFICATION.md) |
| SH-28 | Single-binary compile/script/eval/create/run workflow, TUI and graphical workbench, embedded resources and qualification; published 1.1.0. [Qualification contract](docs/SH28_QUALIFICATION.md), [publication](release/PUBLICATION_STATUS.md) |
| SH-29 | Reference-first discovery, offline CLI/GUI/TUI reader, API/diagnostic lookup, examples and guided project; all ten release gates passed and 1.2.0 published. [Release](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0), [qualification](VERIFICATION_STATUS.md) |

The old benchmark failures and intermediate cache designs retain their exact
source identities in the [SH-27 execution record](compiler/selfhost/SH27_EXECUTION_PLAN.md),
[completion roadmap](compiler/selfhost/SH27_COMPLETION_ROADMAP.md), and
[candidate portfolio](compiler/selfhost/SH27_CANDIDATE_PORTFOLIO.md). Their
historical open items do not reopen the completed milestone.

## Separate future target and language work

Windows x64 is the supported release target. Linux, freestanding, ARM64 and
separate Native providers need their own ABI/runtime/qualification work before
support is claimed. Provisional concurrency remains outside Core 1.0.
These topics are separate from documenting the facilities available today.

Changes to language semantics continue through the
[proposal and accepted-change process](maintenance/ACCEPTED_CHANGE_PROCESS.md).
Documentation corrections do not silently introduce syntax, API behavior or
target guarantees.
