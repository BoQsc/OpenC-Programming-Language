# OpenC roadmap

## Current state

[OpenC 1.1.0](release/PUBLICATION_STATUS.md) is the published SH-28 single-binary
Windows x86-64 Hosted workbench. SH-27 production-performance and integrity
work is complete at the recorded 1.0.1 release. Core remains at language level
1.0. Compiler/workbench versions and language authority are separate.

Local workbench improvements after 1.1.0 publication include desktop-first
startup, automatic scratch saving, clearer Run/error handling, Explorer
integration and association toggles. They remain development previews;
current source changes do not replace the published executable or inherit its
qualification automatically. See [WORKBENCH](docs/WORKBENCH.md).

## Current priority: SH-29 reference and capability discovery

The primary entry is the [developer reference](docs/REFERENCE.md), followed by
the [capability map](docs/CAPABILITIES.md) and actual
[API declaration catalog](docs/reference/API_CATALOG.md). The full work order
and completion gates are in [the documentation plan](docs/DEVELOPER_REFERENCE_PLAN.md).

Work proceeds in this order:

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
negative drift probes. Final qualification follows the
[single-candidate contract](docs/SH29_QUALIFICATION.md), including network
isolation, all example cases and the complete 12 MiB size gate. Implementation
and component passes alone do not mark the milestone complete or publish it.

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
