# OpenC

OpenC is a systems language with a self-hosted compiler, explicit ownership and
unsafe boundaries, a standard library, and native Windows development tools.
Source files use the `.p` extension. The Core language level is 1.0; compiler
and workbench releases have their own versions.

## Reference and possibilities

Start by looking up what you need:

1. [Full developer reference](docs/REFERENCE.md) — Core rules and grammar,
   library contracts, diagnostics, tools and project formats, plus
   [Foundations](docs/FOUNDATIONS.md) and
   [Engineering practices](docs/ENGINEERING_PRACTICES.md).
2. [Practical guide](docs/PRACTICAL_GUIDE.md) — friendly runnable tasks through
   all eight canonical examples: native programs, a two-module file report,
   cleanup, scripts, eval and a bounded Windows UI example.
3. [Capabilities and availability](docs/CAPABILITIES.md) — what is supported,
   which libraries are bundled, mode/platform limits, and preview differences.
4. [Public API declaration catalog](docs/reference/API_CATALOG.md) — generated
   from the actual library module sources, preserving overloads and types.
5. [Runnable examples and recipes](docs/sh29_examples/README.md) — canonical
   programs with expected results and failure cases; also see
   [maintained programs](programs/README.md).

An experienced developer can use the reference directly without entering a
beginner course. The [SH-29 documentation plan](docs/DEVELOPER_REFERENCE_PLAN.md)
records that priority, the generation requirements and completion gates.

## Current development: SH-39

SH-39 migrates maintained first-party development automation to implementations
embedded in the single OpenC executable. See the [implementation plan](docs/sh39/PLAN.md)
and [native workflow contract](docs/sh39/workflow.md). This work is **not yet
qualified**: an available command or a component pass does not establish a
complete passing same-binary matrix.

The executable size goal remains **12 MiB**. **20 MiB is an architecture-revision
warning, not a replacement goal.** No companion scripting interpreter or
extracted implementation payload counts as self-contained automation.

See [CI lanes and exact-binary publication](docs/sh39/ci-lanes.md) for fast
commit checks, explicit 20-generation/87-gate release qualification, and
promotion of the immutable qualified artifact without rebuilding it.

## Previous development milestone: SH-38

The current source develops friendly typed scripting and headless automation.
Read the [complete API reference](docs/sh38/generated/API_REFERENCE.md) first,
then the [scripting guide](docs/sh38/SCRIPTING.md) and its seven maintained
programs. Short `print`, `input`, `read`, `write`, `open` and `download` calls
use the same types and ownership rules as native programs; `text(...)` combines
explicit primitive parts without implicit coercion or text `+`.

The [SH-38 qualification contract](docs/SH38_QUALIFICATION.md) defines the
same-binary compiler, library, script, native-program and active-network gates.
Component passes do not qualify this working tree or update published assets.

## Current release

[OpenC 1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0)
is published for **Windows x86-64 Hosted**. Its single `openc.exe` contains native
compilation, scripts, evaluation, a persistent REPL, starter projects, a
terminal workbench, a graphical workbench and the allowlisted offline content.
Normal compilation does not need D, C, Python, TinyCC, an external assembler,
an external linker or a separate CRT.

SH-29 is complete. Use [publication status](release/PUBLICATION_STATUS.md) and
the [qualification record](VERIFICATION_STATUS.md) for the exact released
identity and ten passing gates on source `3b1f3f4` (tree-identical merge `6138b56`).
Later edits, including documentation changes, do not inherit that qualification.
The [workbench guide](docs/WORKBENCH.md) covers the released desktop-first
startup, automatic scratch files and Explorer/file association integration.
The qualified binary deliberately retains `--version` text `OpenC 1.1.0` and
the embedded publication page's old 1.1.0 snapshot; identify 1.2.0 by its release
SHA-256. Existing public assets remain immutable.

The supported workbench baseline is Windows 10 1809+ or Windows 11. Other
target/provider sources and concurrency proposals do not establish qualified
Linux, freestanding, ARM64 or general concurrent-language support.

## Build and use

```powershell
openc new hello --template=console
openc build hello/main.p --output=hello.exe
./hello.exe
openc eval "1 + 2"
openc repl
```

See [commands and interfaces](docs/WORKBENCH.md) for scripting, project builds,
editor behavior, arguments and limits. In the published 1.2.0 binary,
**Reference (F1)** opens a separate searchable offline reader. Use
`openc docs --list`, `openc docs TOPIC` or `openc docs --search TEXT` from a
terminal. See the [offline reference workflow](docs/WORKBENCH.md#offline-reference-sh-29).
These additions shipped in 1.2.0; the historical 1.1.0 asset remains unchanged.

## Project development and authority

- [Current roadmap](ROADMAP.md)
- [Authority order](AUTHORITY.md) and [implementation authority](compiler/IMPLEMENTATION_AUTHORITY.md)
- [Core standard](standard/core/OpenC_Core_Current.md) and [component contracts](standard/README.md)
- [Source/verification record](STATUS.md) and [verification detail](VERIFICATION_STATUS.md)
- [Compiler build/test/release runbook](release/LOCAL_BUILD_TEST_RELEASE_RUNBOOK.md)
- [Contribution guide](CONTRIBUTING.md) and [license policy](LICENSE_POLICY.md)

Software is 0BSD; specifications and documentation are CC0-1.0. Separately
licensed retained third-party material has its own notices. Historical D/C
backends and optional audit tools remain source history, not the normal
standalone compiler's implementation or dependencies.
