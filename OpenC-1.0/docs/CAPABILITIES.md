# OpenC capabilities and availability

## SH-37 current-source additions

The development compiler identifies itself as `1.4.0-dev.SH37` plus its binary
SHA-256 and executable path. This is separate from the historical release labels
below. Full Reference remains the primary lookup path.

- Imports are source-local; exported short type names and constructors agree.
  Missing imports and ambiguous short types are rejected; ownership is unchanged.
- Public line/chunk input, byte access, UTF-16 conversion, integer parsing and
  numeric display remove private FFI from ordinary scripting. Float display is
  not shortest-round-trip serialization; floating-point parsing is not added.
- Directory owners/metadata and nonrecursive create/remove/rename support real
  folder programs. Enumeration order is unspecified; reparse points are explicit.
- Structured child execution takes an executable and argument slice, cwd and
  environment, drains separate streams, and enforces time/output/Job memory bounds.
- [Three complete programs](../programs/README.md#sh-37-everyday-programs) and
  [the qualification contract](SH37_QUALIFICATION.md) define tested scope. No GUI,
  networking framework, concurrency framework, registry or new target is implied.

## Historical release map

This is the discovery map for developers evaluating what to build with OpenC.
Use the [reference](REFERENCE.md) for definitions and signatures. The supported
release target is Windows x86-64 Hosted; the Core language level is 1.0 and the
published compiler/workbench release is [1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0)
(SH-29 complete). See the [exact qualification record](../VERIFICATION_STATUS.md);
later source or documentation edits do not inherit release qualification.

## Availability labels

- **Released**: included in the published 1.2.0 workbench's supported scope.
- **Repository interface**: authored library surface or projection available
  in the source tree; its presence does not imply it is in the single EXE.
- **Local preview**: development behavior outside the exact published 1.2.0
  source/binary. A preview is not a new qualified release.
- **Outside supported scope**: proposals, other target providers, or facilities
  without the release claim stated here.

## Language, execution, and development

| Capability | Availability | Boundary / reference |
| --- | --- | --- |
| Ahead-of-time native executable compilation | Released | Windows x64 PE32+; generated executables run independently of OpenC. [Native backend](../release/SH19_COMPILER_CAPABLE_NATIVE_BACKEND_EVIDENCE.md) |
| Core types, control flow, functions, overloads, aggregates, text, collections | Released native language scope | Exact semantics are in the [Core reference](REFERENCE.md#language). A language rule does not imply support in every evaluator mode. |
| Explicit status/out, ownership, borrowing, scope cleanup, unsafe boundaries | Released native language scope | Check initialization and failure paths; unsafe does not transfer responsibility to the compiler. [Core rules](../standard/core/OpenC_Core_Current.md) |
| Multi-source, multi-module projects | Released | Logical module identity comes from project context, not filenames. [Project context](../tools/specs/PROJECT_AND_BUILD_CONTEXT_SPEC.md) |
| Scripting, expression evaluation, persistent REPL | Released | Bounded evaluator; not an unrestricted substitute for native compilation. Mode and failure behavior are in [WORKBENCH](WORKBENCH.md). |
| Terminal editor and graphical workbench | Released | Windows 10 1809+ or Windows 11; program terminal uses Windows ConPTY. |
| Console, script and window starter projects | Released | `openc new`; the window starter is a small native message-box program, not a GUI framework. |
| Check, format, project test/info, rule explanation, LSP | Released | Read [tool contracts](REFERENCE.md#development-tools) for project arguments and supported behavior. |
| Full offline reference, API/diagnostic lookup, search and example export/open | Released (1.2.0 / SH-29) | `openc docs`; Reference/F1 opens a separate reader; the terminal view preserves the source buffer. [Workflow](WORKBENCH.md#offline-reference-sh-29) |
| CRT-free backend and self-hosted compiler | Released | Normal compilation uses the OpenC backend; D, C, Python, TinyCC, an external assembler and external linker are not required product dependencies. Optional historical tools remain in the repository. |
| Windows ABI / external binary interfaces | Windows implementation and audits exist | Separate from claiming every authored Native provider or target is qualified. [ABI evidence](../release/SH15_WINDOWS_X64_ABI_MACHINE_CODE_EVIDENCE.md), [Native contract](../standard/native/OpenC_Native_Current.md) |

## Libraries: bundled surface versus repository surface

| Surface | Available operations | Packaging / limits |
| --- | --- | --- |
| `system.io` | Print text/primitives, line output, error output | Embedded Hosted module; [contract](../standard_library/system.io/README.md) |
| `system.file` | Open/read/write/flush/close files; UTF-8 and binary helpers | Embedded Hosted module; [contract](../standard_library/system.file/README.md) |
| `system.memory` | Owned byte allocation, cleanup, copy/move/clear | Embedded Hosted module; [contract](../standard_library/system.memory/README.md) |
| `system.path` | Join, absolute-path test, lexical normalization | Embedded Hosted module; normalization is lexical, not a filesystem canonicalization/security check. [Contract](../standard_library/system.path/README.md) |
| `system.process` | Arguments, executable/current locations, child execution | Embedded Hosted module; [contract](../standard_library/system.process/README.md) |
| `system.text` | Unicode scalar and UTF-8 byte access, conversion, comparison | Embedded Hosted module; [contract](../standard_library/system.text/README.md) |
| `windows.foundation`, `windows.window` | Encoding/owned text support and basic window/message-box operations | These two Windows sources are embedded. This is not a complete widget toolkit. |
| Other friendly `windows.*` modules | Files, heaps, process/events, console, graphics, registry, shell, Winsock session/hostname | Repository interfaces; arrange source-module registration for a consuming project. [Exact surface](../standard_library/WINDOWS_MODULES.md) |
| `windows.com`, `windows.winrt` | Explicit COM/WinRT lifetime and interface adapters | Repository interfaces and Windows-specific contracts; not general first-class callbacks or a universal object runtime. |
| `windows.raw.*` | Generated Windows metadata projection | Low-level, separate from friendly wrappers; inventory is not a claim that every metadata record is directly callable. |

The [declaration catalog](reference/API_CATALOG.md) enumerates actual public
source declarations. Native, script and REPL support must be checked separately.
For example, the small `windows.network` module does not supply an HTTP client,
HTTP server, or a full socket framework. Such facilities should not be inferred
from its name.

The embedded allowlist is defined by
[`sh28_generate_content.py`](../compiler/selfhost/sh28_generate_content.py).
The single-source native driver registers six Hosted modules plus
`windows.foundation` and `windows.window` in its temporary project. The full
repository [library project](../standard_library/openc.project.json) registers
the wider surface. These are different discovery paths.

## Released workbench improvements (1.2.0)

The following enhancements shipped in 1.2.0 after the 1.1.0 publication;
the immutable public 1.1.0 asset remains unchanged:

- desktop double-click startup selects the graphical editor;
- Run saves untitled code to a random `.p` recovery file without a filename dialog;
- short editor scripts accept the final-expression convenience;
- visible Run/Stop/Save As and persistent error/output feedback;
- Show in Explorer, a clickable file location and Copy Path;
- `.p` opening routes into a graphical editor without executing code;
- per-user association controls read the actual handler and enable/disable
  OpenC's ordinary default and owned candidates. Protected Windows choices may
  still take precedence.

See [WORKBENCH](WORKBENCH.md) and the [SH-29 qualification record](../VERIFICATION_STATUS.md).
All ten release gates passed on the exact qualified binary; this does not
establish that every later master workflow is green.

## Outside the supported claim

- Linux, freestanding, ARM64 and separate Native-provider target records are
  not qualified release targets merely because sources or metadata exist.
- Concurrency proposals are not Core 1.0 functionality.
- Native 1.0 does not promise general callbacks or first-class function values;
  internal compiler/workbench adapters do not create a public language feature.
- OpenC source is not C-compatible; ABI interoperation is a different contract.
- General framework-sized networking, GUI, package ecosystem, and cross-platform
  compatibility claims require their own implementations and evidence.

## Documentation delivery status

The source tree contains direct language/tool lookup, per-declaration Hosted
and Windows API contracts, generated inventories, canonical runnable recipes,
and a [progressive guide](DEVELOPER_GUIDE.md). SH-29 adds searchable reference
resources and example projects to the executable from these same inputs.
Examples distinguish executable sample cases from illustrative API fragments;
declaration coverage is not per-API runtime qualification. The
[documentation plan](DEVELOPER_REFERENCE_PLAN.md) and
[qualification contract](SH29_QUALIFICATION.md) define freshness and final-build
checks. The public 1.2.0 asset includes this reference. Its `--version` and
embedded publication page deliberately retain the old 1.1.0 labels/snapshot;
use the [release identity](../VERIFICATION_STATUS.md) to identify the binary.
