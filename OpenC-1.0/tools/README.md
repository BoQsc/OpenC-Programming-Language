# First-party OpenC tools

The canonical unified driver is
[compiler/selfhost/source/main_driver.p](../compiler/selfhost/source/main_driver.p).
Its supporting OpenC `.p` modules implement the current compiler/tool commands in
the native Windows executable. The D driver at `compiler/source/app/main.d` and
D modules under `tools/source/openc/tools/` are retained historical/reference
implementations, not required tools for the normal released compiler.

Use the [developer reference](../docs/REFERENCE.md) for command contracts and the
[capability map](../docs/CAPABILITIES.md) to distinguish released functionality,
repository interfaces and preview changes. The
[workbench guide](../docs/WORKBENCH.md) covers interactive use; the
[current qualification runbook](../docs/SH28_QUALIFICATION.md) covers frozen-source
verification and external CI tooling.

Current public entry points include `check`, `build`, `run`, `fmt`, `info`,
`test`, `explain`, `validate`, `lsp --stdio`, `eval`, `script`, `repl`, `gui` and
`tui`. Run `openc help` or follow the reference for their arguments and scope.
Legacy driver experiments are not additional supported commands merely because
their source is retained here.

Normal product execution does not invoke D or Python tools. Python scripts remain
useful external verification, packaging and historical-reproduction tools; that
is separate from a product dependency. SH-20/SH-21 and editor integration are no
longer future-work claims: use the current release/capability records instead of
the milestone-era descriptions below.

## Historical implementation checkpoints

The following measurements and check counts describe their original snapshots,
not fresh results for the current compiler or preview. Historical comparison
commands require the corresponding inputs and tool versions.

SH-10 implements `openc fmt`,
`openc info`, and `openc test` in canonical OpenC `.p` source. SH-11
implements `openc lsp --stdio` lifecycle, full-document synchronization,
rule-ID diagnostics, and SH-10 document formatting, with deterministic
JSON-RPC transcript verification from the relocated standalone compiler.
SH-12 adds project symbols, typed hover, definition/references, sorted
completion, safe rename, and open-order-independent semantic transcripts.

SH-13 completes native throughput instrumentation and implementation-authority
cleanup. SH-14 completes the compiler throughput/stability milestone at a
4.137-second five-run clean median, 0.325x the pinned D median, with the
incremental, scaling, closure, memory, and stability gates passing. SH-15
Windows x64 ABI and machine-code substrate passes 25/25 static and executable
checks. SH-16 PE32+ and CRT-free runtime passes 34/34 direct-image parsing and
execution checks. SH-17 Win32 Metadata and raw projection passes 30/30 and
checks in seven reproducible raw modules. SH-18 idiomatic Windows modules pass
27/27 checks. SH-19 direct x64/PE32+ compiler output and TinyCC exit passes the
complete relocated release gate. At that checkpoint, SH-20 throughput, SH-21 workflow replacement and SH-24
editor integration were still planned. That is a historical planning state,
not the current status; consult the capability map and release records above.
