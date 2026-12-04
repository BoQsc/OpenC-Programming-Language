# OpenC compiler in OpenC

This directory contains the canonical compiler in [source/](source/) `.p` files,
registered by [openc.project.json](openc.project.json). A previous OpenC compiler
builds the next native Windows x86-64 Hosted compiler. The frontend, semantic
pipeline, IR, public CLI, language service and workbench are implemented here.
The normal backend emits x64 machine code and deterministic PE32+ images directly.

The released 1.2.0 native-build path does not require C, TinyCC, D, Python, an
external assembler/linker or a Microsoft CRT. Retained C11/D emission and older
bootstrap programs are historical/optional reproduction mechanisms, not the
normal backend. This directory also contains **current external Python
qualification tools**; those must not be confused with a Python compiler backend
or a child dependency of normal `openc build`.

## Current entry points

- [Developer reference](../../docs/REFERENCE.md): language, library and tool contracts.
- [Capabilities](../../docs/CAPABILITIES.md): released Windows scope, repository
  interfaces, preview behavior and unsupported targets.
- [Workbench guide](../../docs/WORKBENCH.md): GUI/TUI, evaluation and script use.
- [SH29 qualification contract](../../docs/SH29_QUALIFICATION.md): exact candidate
  identity, source freeze, bootstrap chain, offline/reference and regression gates.
- [SH-29 completion and qualification](../../VERIFICATION_STATUS.md): all ten
  release gates passed on source `3b1f3f4` (tree-identical merge `6138b56`) and
  the exact published 1.2.0 binary. Later documentation edits do not inherit
  qualification; the binary deliberately retains 1.1.0 version/publication labels.
- [Publication status](../../release/PUBLICATION_STATUS.md): published assets and
  release authority; a successful local component build is not a new release.

For an ordinary development self-build, invoke a previous qualified native
OpenC executable from the `OpenC-1.0` directory after creating the output directory:

```text
openc build --project=compiler/selfhost/openc.project.json --output=build-output/openc-dev.exe
```

This is the public project-build path. It does not replace the strict chain,
frozen inputs or full qualification required by the runbook. Use that runbook's
commands unchanged when preparing a release candidate. SH-27's completed 1.0.1
baseline is recorded in [SH27_1_0_1_QUALIFICATION.md](SH27_1_0_1_QUALIFICATION.md);
SH-29 release qualification is complete at the exact identity linked above;
a later workflow run or source revision requires its own evidence.

## Historical bootstrap and milestone reproduction

The instructions and measurements below describe the original SH2-SH27
checkpoints. They are retained for audit/reproduction, not current setup advice,
current performance claims or evidence that a new preview passed. Match the
source snapshot, seed and toolchain to the checkpoint before reproducing them.
The older [self-hosting contract](SELF_HOSTING.md),
[state record](SELF_HOSTING_STATE.json) and [performance notes](PERFORMANCE.md)
retain their historical context; current final-matrix procedure is linked above.
In particular, `bootstrap.py`, DMD closure proofs and generated-C/TinyCC stages
below are not prerequisites for using or normally rebuilding the released native
compiler.

Run from the repository root after building stage 0:

```text
python compiler/selfhost/bootstrap.py
```

That command builds stage 1 and executes the 304-case lexer gate, 303-case
parser gate, 22-case project/module gate, 17-case declaration/symbol/type gate,
10 exact name/constant/overload comparisons, 240 current flow/safety
comparisons, and full semantic-outcome/canonical-IR comparison with 123
accepted IR cases and 153 exact rejections. SH-2A through SH-2D, full SH-2,
SH-3A through SH-3D, and full SH-3 pass. SH-4A bootstrap D-source backend
parity, SH-4B Stage-1 self-compilation, SH-4C Stage-2/Stage-3 closure, and full
SH-4 also pass.

Run the SH-5 DMD-independent Windows closure proof with:

```text
python compiler/selfhost/bootstrap_windows_closure.py
```

Run the native daily or full SH-8 workflow with:

```text
python scripts/windows_native_workflow.py daily
python scripts/windows_native_workflow.py full
```

The resulting native compiler exposes the public build command:

```text
openc build --project=path/to/openc.project.json --output=path/to/program.exe
```

It also exposes the public native conformance command:

```text
openc validate --manifest=conformance/fixtures/MANIFEST.json --output=conformance-report.json
```

SH-9 adds the public developer commands:

```text
openc check --project=path/to/openc.project.json [--output=check-record.json]
openc run --project=path/to/openc.project.json [-- arguments...]
openc version
openc target
openc explain OPENC-LEX-COMMENT-001
```

`check` renders human diagnostics and can preserve the stable native stage
streams in an `openc.check.v1` record. Verify the complete 12-case surface
with `python scripts/verify_sh9_cli.py`.

SH-10 adds the native project-workflow commands:

```text
openc fmt --check (--project=path/to/openc.project.json|source.p)
openc fmt --write (--project=path/to/openc.project.json|source.p)
openc info --project=path/to/openc.project.json [--json]
openc test --manifest=path/to/openc.tests.json [--list] [--no-run]
openc test --project=path/to/openc.project.json
```

They produce stable `openc.format.v1`, `openc.tool_context.v1`, and
`openc.test_result.v1` records. Verify all 21 cases with
`python scripts/verify_sh10_project_workflow.py`.

SH-11 adds the native language-service command:

```text
openc lsp --stdio
```

It provides initialization/capability negotiation, full-document
open/change/close synchronization, stable compiler rule-ID diagnostics,
SH-10 formatting, shutdown/exit semantics, and deterministic
`openc.lsp_transcript.v1` evidence. Verify all 19 cases with
`python scripts/verify_sh11_lsp.py --force`.

SH-12 adds native project-semantic methods:

```text
textDocument/documentSymbol
textDocument/hover
textDocument/definition
textDocument/references
textDocument/completion
textDocument/prepareRename
textDocument/rename
```

Verify all 23 cases, including opposite document-open orders, with
`python scripts/verify_sh12_semantic_lsp.py --force`.

Run the SH-4 proofs with a built Stage-1 executable and configured DMD:

```text
python compiler/selfhost/bootstrap_d_parity.py --stage1 build-output/selfhost-sh4/closure-final/openc-stage1.exe --output build-output/selfhost-sh4/parity-final
python compiler/selfhost/bootstrap_closure.py --output build-output/selfhost-sh4/closure-final
```

Run the complete SH-6 distribution proof with the commands recorded in
`release/SH6_STANDALONE_EVIDENCE.md`. SH-6 is **PASS**.

The published RC9 successor proof is recorded in
`release/RC9_STANDALONE_EVIDENCE.md`. It passes 278/278 conformance, all 4
maintained programs, 123 canonical-IR comparisons, and 153 exact semantic
rejections from the relocated package. Its native compiler is byte-identical
through Stage 2 and Stage 3 at SHA-256
`5924db13e20464d392dd563a086d35c95c61dafc6862ad7ba0fc767c0cdae4a6`.

SH-7 native conformance and tooling independence is **PASS**. SH-8 native
developer and release workflow hardening is also **PASS**; complete evidence
is in `release/SH8_NATIVE_WORKFLOW_EVIDENCE.md`. SH-9 native CLI and diagnostic
usability is **PASS**; its evidence is in
`release/SH9_NATIVE_CLI_EVIDENCE.md`. SH-10 native project workflow
completeness is **PASS**; its evidence is in
`release/SH10_NATIVE_PROJECT_WORKFLOW_EVIDENCE.md`. SH-11 native
language-service completeness is **PASS**; its evidence is in
`release/SH11_NATIVE_LANGUAGE_SERVICE_EVIDENCE.md`. SH-12 native semantic
language intelligence is **PASS**; its evidence is in
`release/SH12_NATIVE_SEMANTIC_LANGUAGE_EVIDENCE.md`. SH-13 native compiler
throughput instrumentation and implementation independence is **PASS**.
SH-14 compiler throughput convergence and stability is also **PASS**: the
five-run clean median is 4.137 seconds versus D's 12.731 seconds, small and
one-source medians are 0.158 seconds, worst scaling is 2.112x, closure is
20/20, native conformance is 278/278, and maintained programs are 4/4.
SH-15 Windows x64 ABI and machine-code substrate is **PASS**: 104 OpenC source
units implement the Microsoft x64/LLP64 model, typed encoder, relocations,
unwind records, and deterministic probe report, with 25/25 static and
executable checks. SH-16 PE32+ and CRT-free runtime is **PASS**: 107 OpenC
source units emit a deterministic PE32+ image directly, and 34/34 checks prove
imports, relocations, TLS, unwind, UTF-8 conversion, process-heap allocation,
file I/O, cleanup, and execution without the Microsoft CRT, an assembler, or
an external linker. SH-17 Win32 Metadata and raw projection is **PASS**: 112
OpenC compiler sources parse the real pinned metadata and generate seven
byte-reproducible raw modules with 30/30 checks. SH-18 idiomatic Windows
modules pass 27/27 checks across twelve modules. SH-19 compiler-capable native
backend and TinyCC exit is **PASS**: 116 OpenC compiler sources reach an exact
native fixed point and the relocated package passes 20/20 checks. SH-20 public
throughput convergence is also **PASS**: the fully validating self-build has a
17.064-second five-run median, 11.352-second validation median, and 20/20 exact
closure while beating the measured C and D reference medians. SH-21
OpenC-native workflow replacement is complete. The 130-source compiler owns
the 13-task full workflow, deterministic standalone/source ZIPs, relocated
package verification, 16-check PE audit, 42-check framed LSP audit, 29-check
residual contract audit, and 20-build exact closure. Final build and validation
medians are 23.094 and 14.827 seconds under unchanged memory gates. SH-22
PE/COFF ecosystem completeness is complete: `openc artifact` emits COFF
objects, DLLs, static/import libraries, resources/manifests, and console/GUI
PE32+ images, while 40/40 native checks exercise load-time and secure run-time
DLL interoperability. SH-23 is also complete: the optional `windows.com` and
`windows.winrt` modules pass 33/33 real ABI/runtime checks while retaining
KERNEL32-only static imports. The 219-source compiler closes exactly, the
full workflow passes 15/15. SH-24 editor integration/language-service
resilience and SH-25 Windows 1.0 finalization are complete. The finalization
gate adds deterministic native VSIX packaging, clean-profile editor evidence,
memory guards, and an honest five-track external-review intake. SH-26 completes
owner authorization, the `v1.0.0` tag, final GitHub publication, and 15/15
remote-asset verification. The following SH-27 starting-point record predates its completed 1.0.1
qualification; it is retained as historical reproduction context. Its first checked-in corpus is
reproduced with `benchmark_sh27_production.py`; local OpenC/DMD correctness and
RAM checks pass, and clean Windows run 34773764974 adds MSVC 19.44, Clang
20.1.8, and DMD64 2.112.0. The large-source result was an explicitly open
performance deficit at that checkpoint, not a current release verdict. See `../../release/SH27_PRODUCTION_CORPUS_EVIDENCE.md`.

The same-host SH-14 clean-build comparator is:

```text
python compiler/selfhost/benchmark_throughput_suite.py --compiler PATH/TO/openc.exe --output build-output/selfhost-sh14/throughput-suite.json --runs 5 --enforce
```

It writes `openc.throughput_suite.v1`, retains every raw OpenC and forced
release D sample, fingerprints both input trees and tool versions, verifies
repeat-build byte closure, and enforces the absolute and D-relative clean-build
gates together. Omit `--enforce` when recording a failing optimization
baseline; command failures still return a nonzero status.

The extended SH-14 regression gates are reproduced by
`benchmark_sh14_extended.py`; complete evidence is recorded in
`release/SH14_COMPILER_THROUGHPUT_CONVERGENCE_EVIDENCE.md`.

The complete SH-15 ABI and encoder gate is reproduced by:

```text
python scripts/verify_sh15_windows_x64.py --compiler PATH/TO/openc.exe --output build-output/selfhost-sh15/sh15-verification.json
```

Evidence is recorded in
`release/SH15_WINDOWS_X64_ABI_MACHINE_CODE_EVIDENCE.md`.

The complete SH-16 PE32+ and runtime gate is reproduced by:

```text
python scripts/verify_sh16_pe_runtime.py --compiler PATH/TO/openc.exe --output build-output/selfhost-sh16/sh16-verification.json
```

Evidence and the bounded direct-backend scope are recorded in
`release/SH16_PE32_PLUS_CRT_FREE_RUNTIME_EVIDENCE.md`.

The complete SH-17 metadata projection gate is reproduced by:

```text
python scripts/verify_sh17_winmd_projection.py --compiler PATH/TO/openc.exe --input PATH/TO/Windows.Win32.winmd --regenerate --repeat 2 --output build-output/selfhost-sh17/sh17-verification.json
```

The exact input is acquired and checked with `scripts/acquire_sh17_winmd.py`.
Evidence is recorded in `release/SH17_WINMD_RAW_PROJECTION_EVIDENCE.md`.
