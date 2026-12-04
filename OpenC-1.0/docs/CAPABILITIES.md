# OpenC capabilities and availability

This is the discovery map for developers evaluating what to build with OpenC.
Use the [reference](REFERENCE.md) for definitions and signatures. The supported
release target is Windows x86-64 Hosted; the Core language level is 1.0 and the
published compiler/workbench release is [1.1.0](../release/PUBLICATION_STATUS.md).

## Availability labels

- **Released**: included in the published 1.1.0 workbench's supported scope.
- **Repository interface**: authored library surface or projection available
  in the source tree; its presence does not imply it is in the single EXE.
- **Local preview**: current development behavior, absent from the public 1.1.0
  asset. A preview is not a new qualified release.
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
| Full offline reference, API/diagnostic lookup, search and example export/open | SH-29 development binary | `openc docs`; Reference/F1 opens a separate reader; the terminal view preserves the source buffer. [Workflow](WORKBENCH.md#offline-reference-sh-29) |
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

## Local workbench previews

The following source-tree enhancements were tested after the 1.1.0 publication;
they do not describe the immutable public 1.1.0 asset:

- desktop double-click startup selects the graphical editor;
- Run saves untitled code to a random `.p` recovery file without a filename dialog;
- short editor scripts accept the preview's final-expression convenience;
- visible Run/Stop/Save As and persistent error/output feedback;
- Show in Explorer, a clickable file location and Copy Path;
- `.p` opening routes into a graphical editor without executing code;
- per-user association controls read the actual handler and enable/disable
  OpenC's ordinary default and owned candidates. Protected Windows choices may
  still take precedence.

See [WORKBENCH](WORKBENCH.md) and the particular preview's evidence manifest.
The latest local toggle preview passed the Windows workflows and GUI UX/
headless checks; the broader legacy mouse suite has a separate foreground-focus
restriction. No new release qualification or publication is implied.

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
checks. The public 1.1.0 asset has its earlier workbench help.
