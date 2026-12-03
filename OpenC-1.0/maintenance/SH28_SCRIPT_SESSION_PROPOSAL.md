# SH-28 script and session tooling integration record

State: owner-selected implementation contract; authored integration and final
qualification pending. This file does not establish a published language change
or independent review. The selection is recorded in the root SH-28 workbench
plan (2026-12-03); final execution evidence must identify the frozen source and
shipping binary. Candidate product version: 1.1.0, additive tooling feature.

## Problem and scope

Users need one offline Windows executable for native compilation, small scripts
and persistent evaluation in both workbenches. Recompiling accumulated cells
would replay filesystem writes and other effects. A distinct script entry form
uses the existing lexer, parser, type/ownership checks and typed Core IR while
committing only newly executed successful cells. Ordinary Core module grammar,
the 278-fixture Core suite and independent native application behavior retain
their existing authority.

## Entry forms and lowering

`script FILE -- ARGS` parses imports, Core top-level declarations, local
declarations and ordered block statements. The compiler's declaration, local,
statement and expression productions determine their boundaries; line prefixes
do not select a second language parser. Script statements lower into the shared
typed execution entry. `eval SOURCE` and REPL cells additionally permit one final
unterminated expression; its typed result is printed once. Complete source-file
`build` and `run` continue to select the native `main` entry.

Imports resolve through the same module provider: explicit project sources,
configured library source and then embedded allowlisted modules, with virtual
path traversal rejected. Source contexts and source maps retain ownership for
the lifetime of compiled cells and imported definitions. Native and evaluation
values, output, faults, cleanup and primary diagnostics must agree wherever
the shared Core rules apply. Unsupported required operations block acceptance.

## Session semantics

Successful cells retain bindings, definitions and values. Earlier cells never
execute implicitly. A compile failure performs no user operation and commits no
binding. Duplicate definitions follow existing duplicate-name diagnostics;
mutable bindings support ordinary assignment. No function hot replacement is
promised. `:type` checks without execution and leaves retained values unchanged.

Retained resources and borrows keep their Core move/borrow/cleanup rules across
cells. Scope cleanup, reset and shutdown discharge each owned resource exactly
once. Native code must use explicit field clones rather than unsafe aggregate
copies from references, and a stable owner pointer where deferred cleanup needs
the latest state. A runtime fault invalidates the affected worker/session.
Already completed external effects are not rolled back; reset starts fresh.
Cancellation/restart preserves editor history but reports lost execution state.

`:help`, `:type`, `:vars`, `:reset`, `:load`, `:save`, `:export` and `:quit` are
documented in `docs/WORKBENCH.md`. Export records normalized committed source;
fresh execution intentionally performs those recorded statements once again.
Loading another source context requires reset. EOF in an incomplete cell reports
an incomplete-input error. Each cell has a 64 KiB source limit, with bounded
retained source, values, steps, output and worker protocol frames.

## Diagnostics, security and compatibility

Core errors retain their rule authority; final native/evaluation diagnostics
need exact primary rule and source-byte/span parity where applicable. Tooling
errors use the implemented SH28 command, module, source-limit, incomplete-input,
session and runtime error families. Worker protocol input is versioned, framed
and bounded. Redirected plain REPL emits no terminal screen-control sequences.
Process separation supports cancellation and responsiveness; it is not a
security sandbox, and user code retains ordinary operating-system permissions.

The candidate minor version adds tooling commands and changes interactive
no-argument startup to the terminal workbench; redirected startup remains plain
CLI help. Existing project commands remain synchronous with stable stream and
exit behavior. The full workbench baseline is Windows 10 1809+ or Windows 11
because its program terminal uses ConPTY. New platforms are outside this scope.
Native frontend rule changes discovered during integration need their own
compatible-change/rule record; this tooling proposal does not waive Core rules.

The accompanying 1.1.0 Hosted API change adds the source-level
`system.path.normalize(text) -> text` export, matching a previously accepted
compiler builtin spelling. This is an additive minor library change; existing
`join` and `is_absolute` signatures and the Hosted 1.0 minimum remain unchanged.
Its pure lexical Windows behavior is defined in
`standard_library/system.path/README.md`; native and evaluation execution share
the ordinary OpenC body and require no new OS provider. The public Hosted gate
includes independent expected normalization values and idempotence checks.
Those component fixtures still need the frozen final compiler matrix.

## Integration and review evidence

Implementation is authored in `compiler/selfhost/source/sh28_script.p`,
`sh28_session.p`, `sh28_eval*.p`, the worker and both shared workbench hosts.
Fixture/evidence entry points include `verify_sh28_core_differential.py`, its
`tests/sh28_core_differential/` supplements, `verify_sh28_eval_hosted.py`,
`verify_sh28_script_cli.py`, the worker/resource verifiers and both UI suites.
Source-package contracts, candidate version, compatibility notes and offline
user documentation are integrated alongside those sources.

No independent reviewer is asserted. Component runs and implementation-owner
observations are intermediate evidence only. Final acceptance remains contingent
on the complete one-binary matrix, no unresolved P0/P1 findings, two clean jobs,
deterministic packages and the owner-authorized release procedure. See
`docs/SH28_QUALIFICATION.md` and `release/SH28_RELEASE_DRAFT.md`.
