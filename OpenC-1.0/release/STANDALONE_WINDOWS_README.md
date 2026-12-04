# OpenC standalone Windows delivery

Use the [developer reference](../docs/REFERENCE.md) for full language/API/tool
contracts and [capabilities and availability](../docs/CAPABILITIES.md) for the
supported platform, bundled modules, evaluator limits and preview distinctions.

## Published 1.1.0: one executable

The current compiler/workbench release is **OpenC 1.1.0**, targeting
**Windows x86-64 Hosted**. OpenC Core remains at language level **1.0**. The
complete workbench requires Windows 10 version 1809+ or Windows 11.

The primary public asset is a single `openc.exe`:

- Size: **8,506,880 bytes**.
- SHA-256: `9e45c42a66b7c533c503ab117b42cba273811a98a7a1894e184574446d711b6d`.
- Release/download/qualification identity: [PUBLICATION_STATUS.md](PUBLICATION_STATUS.md).

Copy that executable to a suitable directory and run it without extracting a
runtime/source package beside it. The allowlisted libraries, templates and help
are embedded. The executable contains its first-party Windows runtime and x64/
PE32+ backend; normal compilation does not invoke DMD, DUB, TinyCC, a C compiler,
Python, an assembler or an external linker, or require a separate CRT.

The embedded library surface is smaller than the full repository library
project. Use the capability map for the exact distinction; the presence of a
`windows.*` source file does not mean every module is bundled in this asset.

## Commands and workbench

Invoke the graphical or terminal workbench explicitly:

```powershell
.\openc.exe gui
.\openc.exe tui
.\openc.exe repl
```

In the published 1.1.0 binary, no-argument startup selects the terminal workbench
when attached to a terminal and prints CLI help when redirected. Desktop-first
GUI startup in later previews is a separate behavior.

Compile or run a source file, evaluate an expression, or execute a script:

```powershell
.\openc.exe build C:\project\main.p --output=C:\project\program.exe
.\openc.exe run C:\project\main.p -- "an argument with spaces"
.\openc.exe eval "1 + 2"
.\openc.exe script C:\project\task.p -- first second
```

`script`, `eval` and persistent REPL execution are released, bounded evaluator
modes; they are not unrestricted equivalents of native compilation. Generated
native executables run without OpenC. For complete mode semantics, limits and
session commands, see [WORKBENCH](../docs/WORKBENCH.md).

Existing project workflows remain available:

```powershell
.\openc.exe build --project=C:\project\openc.project.json --output=C:\project\program.exe
.\openc.exe check --project=C:\project\openc.project.json --output=check-record.json
.\openc.exe run --project=C:\project\openc.project.json -- arguments
.\openc.exe fmt --check --project=C:\project\openc.project.json
.\openc.exe info --project=C:\project\openc.project.json --json
.\openc.exe test --manifest=C:\project\openc.tests.json --report=test-result.json
.\openc.exe lsp --stdio
```

`version`, `target` and `explain RULE-ID` expose compiler, target and rule
information. F1/workbench help is not a completed searchable offline full
reference manual; the reference links above remain the documentation front door.

## Local integration previews

Later source-tree work includes automatic scratch saves, direct GUI startup,
Explorer/location actions and per-user `.p` association toggling. Those changes
are not part of the immutable public 1.1.0 asset and do not inherit its full
qualification. Preview evidence and known limits belong to the particular
preview, as identified by its binary/source hashes. See the workbench guide and
[capability map](../docs/CAPABILITIES.md) before relying on preview behavior.

## Historical multi-asset standalone packages

The 1.0.x and earlier release-candidate standalone archives used a different
layout. Instructions referring to `bootstrap/openc-stage0.exe`, adjacent source
or conformance directories, `STANDALONE-MANIFEST.sha256`,
`STANDALONE-RELEASE.json`, source ZIPs and editor VSIX assets describe those
historical packages. They are not files a current single-EXE user must install.

To reproduce a historical package's self-hosting or conformance checks, use its
matching tag, archive and bundled instructions. In particular,
`openc.exe validate --manifest=conformance/fixtures/MANIFEST.json` requires the
referenced fixture tree; it is not a copied-alone 1.1.0 installation step.
The [SH-6 record](SH6_STANDALONE_EVIDENCE.md),
[RC9 record](RC9_STANDALONE_EVIDENCE.md) and historical sections of
[publication status](PUBLICATION_STATUS.md) preserve those artifacts' roles,
results and identities. Existing published assets are not rewritten.

[Support terms](SUPPORT_POLICY.md) and the project
[license policy](../LICENSE_POLICY.md) apply. The software license is
[0BSD](../LICENSE); specifications and documentation use
[CC0-1.0](../LICENSES/CC0-1.0.txt), with separate notices for retained third-party
material. Linux, freestanding and other target/provider source records do not
extend the supported Windows Hosted release claim.
