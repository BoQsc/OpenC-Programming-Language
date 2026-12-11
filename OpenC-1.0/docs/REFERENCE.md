# OpenC developer reference

**Full reference:** language, libraries and tools are indexed below, with
[Foundations](FOUNDATIONS.md) for concepts and
[Engineering practices](ENGINEERING_PRACTICES.md) for failure, lifetime and
security review. **Practical guide:** [run complete tasks](PRACTICAL_GUIDE.md)
when you want a progressive path through native programs, scripts and eval.

Use this page to find the full language rules, public declarations, platform
capabilities, and development commands. Experienced developers can start here
without following a tutorial. Read the [capability map](CAPABILITIES.md) for
the difference between specified behavior, the supported Windows target,
execution modes, and release boundaries.

Current development: SH-38 typed scripting and automation. Start with the
[complete API contracts](sh38/generated/API_REFERENCE.md), then the
[practical scripting guide](sh38/SCRIPTING.md). The
[qualification contract](SH38_QUALIFICATION.md) distinguishes implemented
source from same-binary evidence. Run `openc version`
for the version, exact binary SHA-256 and executable path. The historical
reference release is [1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0)
(SH-29 complete); this is not a latest-release assertion. Core language level:
1.0. The links below describe the current source tree; use the matching
tag when reproducing a published binary. A source declaration or specification
entry alone does not establish support in every target or evaluator mode.
The [qualification record](../VERIFICATION_STATUS.md) binds the release to its
exact source and binary; later documentation edits do not inherit qualification.

## Foundations and engineering reference

| Need | Reference |
| --- | --- |
| Understand source units, modules versus types, imports and project mapping | [Foundations](FOUNDATIONS.md#modules-and-types-answer-different-questions) |
| Understand plain values, resources, views, initialization and status/out proof | [Foundations](FOUNDATIONS.md) |
| Design statuses, output publication, ownership and cleanup | [Engineering practices](ENGINEERING_PRACTICES.md) |
| Build small, measurable GUI examples without mistaking them for a qualified framework | [GUI foundations](GUI_FOUNDATIONS.md) |
| Review flush, partial output and replacement policy | [Incomplete output](ENGINEERING_PRACTICES.md#decide-what-incomplete-output-means) |
| Review bounds, Unicode, unsafe/FFI, security and failure-path testing | [Engineering practices](ENGINEERING_PRACTICES.md) |

These are explanatory references grounded in the Core and library sources,
not additional normative language rules. In particular, keep the distinction
between a module dependency and an imported type's ownership category. SH-37
enforces source-local imports and accepts unambiguous imported `File` names
in declarations and constructors; the
[Foundations note](FOUNDATIONS.md#modules-and-types-answer-different-questions)
explains visibility, qualification and ambiguity without adding wildcard
function imports or weakening resource cleanup.

## Language

The [complete Core rulebook](../standard/core/OpenC_Core_Current.md) is the
semantic reference. Its retained candidate terminology records the baseline's
lineage; publication status belongs to the release records. The
[grammar](../standard/core/grammar/OpenC_Core_Grammar.ebnf) defines source
structure. Editorial documentation does not change either authority.

| Topic | Full reference |
| --- | --- |
| Terminology and safety outcomes | [Terms](../standard/core/OpenC_Core_Current.md#terms); [conformance](../standard/core/OpenC_Core_Current.md#1-conformance-terms-and-safety-outcomes) |
| Source encoding and build context | [Translation](../standard/core/OpenC_Core_Current.md#2-source-translation-and-build-context); [lexical grammar](../standard/core/OpenC_Core_Current.md#3-lexical-grammar) |
| Imports, exports, logical modules | [Modules and visibility](../standard/core/OpenC_Core_Current.md#4-modules-imports-and-visibility) |
| Primitive and constructed types | [Type system](../standard/core/OpenC_Core_Current.md#5-type-system) |
| Variables, constants, initialization | [Declarations and scope](../standard/core/OpenC_Core_Current.md#6-declarations-constants-initialization-and-scope) |
| Operators, casts, conversion | [Expressions](../standard/core/OpenC_Core_Current.md#7-expressions-and-conversions); [precedence](../standard/core/OpenC_Core_Current.md#appendix-a-operator-precedence) |
| Branching, loops, switch | [Control flow](../standard/core/OpenC_Core_Current.md#8-statements-and-control-flow) |
| Functions and overloads | [Functions](../standard/core/OpenC_Core_Current.md#9-functions-and-overload-resolution) |
| Structs, enums, resources | [Aggregates and resources](../standard/core/OpenC_Core_Current.md#10-structs-enums-and-resources) |
| Arrays, slices, bytes, Unicode text | [Collections and text](../standard/core/OpenC_Core_Current.md#11-arrays-slices-bytes-and-text) |
| Absence, errors, conditional output | [Optional, status, out](../standard/core/OpenC_Core_Current.md#12-optional-values-status-and-recoverable-failure) |
| Ownership, movement, references | [Ownership and lifetimes](../standard/core/OpenC_Core_Current.md#13-ownership-borrowing-and-lifetimes) |
| Storage, pointers, alignment | [Memory](../standard/core/OpenC_Core_Current.md#14-typed-storage-raw-pointers-and-memory) |
| Unsafe code and safe wrappers | [Unsafe obligations](../standard/core/OpenC_Core_Current.md#15-unsafe-code-and-safe-wrapper-obligations) |
| Diagnostics and rule IDs | [Diagnostics](../standard/core/OpenC_Core_Current.md#16-diagnostics-rule-identity-and-validation) |
| Evaluation order | [Sequencing](../standard/core/OpenC_Core_Current.md#17-deterministic-evaluation-and-sequencing) |
| Flow-sensitive validity | [Flow state](../standard/core/OpenC_Core_Current.md#18-flow-sensitive-state-analysis) |
| Integer and numeric behavior | [Exact execution](../standard/core/OpenC_Core_Current.md#19-exact-numeric-execution) |
| Deferred cleanup and termination | [Scope actions](../standard/core/OpenC_Core_Current.md#20-scope-actions-cleanup-and-termination) |
| Target-dependent behavior | [Portability](../standard/core/OpenC_Core_Current.md#21-target-model-and-portability) |

Lookup by diagnostic: `openc explain OPENC-TYPE-BOOL-001`. The
[rule index](../standard/core/metadata/OpenC_Core_Rule_Index.json) and
[diagnostic catalog](../standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json)
provide machine-readable identities.

## Libraries and external interfaces

The [public declaration catalog](reference/API_CATALOG.md) is generated from
the actual standard-library module sources. It preserves overloads, parameter
modes, result types, unsafe markers, and public type declarations. Its inventory
is distinct from execution qualification. Read module contracts for behavior.

| Area | Reference |
| --- | --- |
| Minimum Hosted environment | [Hosted contract](../standard/hosted/OpenC_Hosted_Current.md) |
| Console output and primitive formatting | [`system.io`](../standard_library/system.io/README.md) |
| Files, UTF-8 reads/writes, binary I/O | [`system.file`](../standard_library/system.file/README.md) |
| Owned byte storage and memory operations | [`system.memory`](../standard_library/system.memory/README.md) |
| Paths and normalization | [`system.path`](../standard_library/system.path/README.md) |
| Arguments, locations, child processes | [`system.process`](../standard_library/system.process/README.md) |
| Unicode scalar and UTF-8 byte operations | [`system.text`](../standard_library/system.text/README.md) |
| Typed Windows modules, COM, WinRT, raw projection | [Windows modules and boundaries](../standard_library/WINDOWS_MODULES.md) |
| Complete Windows declaration/field contracts | [Windows API reference](../standard_library/WINDOWS_API_REFERENCE.md) |
| External symbols, ABI values, layout, strings, linking | [Native interface contract](../standard/native/OpenC_Native_Current.md) |

The six Hosted modules and two Windows modules are embedded in the current
single-binary content bundle. The full repository library contains additional
Windows modules. Consult the [capability map](CAPABILITIES.md) before assuming
a repository module is bundled, automatically registered, or evaluator-ready.
Compiler-private intrinsics and unexported runtime-provider declarations are
not added to the public API solely because the compiler uses them internally.

## Development tools

| Task | Reference |
| --- | --- |
| Practical command forms, flags and results | [Tool reference](reference/TOOL_REFERENCE.md) |
| Compile, run, create projects, scripts, eval, REPL | [Workbench and commands](WORKBENCH.md) |
| Command semantics and diagnostics | [Tooling contract](../standard/tooling/OpenC_Tooling_Current.md); [compiler driver](../tools/specs/COMPILER_DRIVER_SPEC.md) |
| Multi-source projects, modules and build context | [Project specification](../tools/specs/PROJECT_AND_BUILD_CONTEXT_SPEC.md) |
| Formatting | [Formatter specification](../tools/specs/FORMATTER_SPEC.md) |
| Tests and conformance | [Test tool](../tools/specs/TEST_TOOL_SPEC.md); [conformance](../conformance/README.md) |
| Editor integration and language server | [Language server](../tools/specs/LANGUAGE_SERVER_SPEC.md) |
| Rebuild and release the compiler | [Maintainer runbook](../release/LOCAL_BUILD_TEST_RELEASE_RUNBOOK.md) |

Specifications can contain broader target syntax than the supported release
implements. In particular, a Linux target spelling in a tooling example does
not establish a qualified Linux compiler or runtime.

## Examples and learning

After locating the relevant feature, use [complete runnable examples and recipes](sh29_examples/README.md),
[canonical language examples](../examples/CANONICAL_CORE_EXAMPLES.md),
[maintained programs](../programs/README.md), and
[Windows module probes](../tests/sh18_windows_modules/openc.project.json).
Some canonical snippets demonstrate a rule rather than a complete executable;
check their context before pasting them into an editor.

The [documentation work order](DEVELOPER_REFERENCE_PLAN.md) puts capability
coverage and reference completeness before recipes and progressive lessons.
The [practical guide](PRACTICAL_GUIDE.md) follows all eight canonical examples,
including a two-module file-report program, cleanup, scripts, eval and a bounded
Windows UI lifetime. Its complete source and case blocks share the canonical
example files and manifest; expected results are not a new execution record.
[DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md) is a compatibility entry point to that
guide. In the published 1.2.0 binary,
**Reference (F1)** opens a separate read-only reader with search, topic links
and navigation history. `openc docs` exposes the same content from the CLI;
the terminal workbench provides a scrollable reference view. See the
[offline workflow](WORKBENCH.md#offline-reference-sh-29). These features shipped
in 1.2.0; the historical 1.1.0 executable remains unchanged.
