# Friendly scripting, automation and live execution foundations

## Status

`accepted`; standards integrated; **not qualified**. This packet records the
owner-selected SH-38 scope and [OP-CHANGE-0002](../../changes/0002-friendly-scripting/CHANGE.md).
The parent explicitly extended existing Core rules, Hosted section 11 and
Tooling section 10. Core retains 466 rule IDs and 174 grammar productions;
text construction uses the existing word/call-suffix shape, not an additional
grammar production. Implementation support still requires the complete frozen
matrix; accepted normative text is not execution evidence.

## Problem

Everyday tasks currently need repeated module/type wording and low-level
status plumbing. An unknown function can reach an internal runtime-bridge
fallback instead of producing a useful name-resolution diagnostic. Separate
execution paths risk different capabilities, failures and resource lifetimes.
Networking, structured data and live documents lack a coherent public base.

## Proposed change

### One language and three execution contexts

Keep type-first declarations, braces, semicolons, checked arithmetic, ordinary
imports, resource ownership and Core shadowing rules. Use the same frontend,
resolved declaration identities and typed representation for scripts,
interactive cells and native compilation. No spelling-based dispatch to an
undeclared user-visible builtin is permitted.

`openc script FILE.p -- ARGS` executes a fresh script. `openc eval SOURCE` and
REPL cells retain their existing final-expression behavior. The explicit
native route is `openc build --script FILE.p --output=PROGRAM.exe`; the result
runs without the compiler. Ordinary `build FILE.p` retains its `main` entry.
Script argv and cwd are those specified at launch, not a build-cache directory.

Native lowering records a versioned internal project marker bound to the exact
generated entry source and expansion map. The compiler recognizes the tooling
entry only after the shared script parser reproduces that source and map.
An ordinary Core function with the same name receives no exemption, and absent,
duplicate or forged metadata fails closed. This identifies a top-level tooling
execution boundary; it does not make the entire entry unsafe. Explicit unsafe
regions remain required and ordinary callable-function safety rules remain in
force for source-authored declarations.

### Text construction and ordered output

```c
text name = input("Your name: ");
text greeting = text("Hello, ", name, "! Count: ", 3);
println(greeting);
write("greeting.txt", "Hello, ", name);
```

`text(...)` is a typed Core construction expression in every context, not a
library function selected by an unqualified spelling. It accepts text, bool,
byte as a numeric value, the existing signed/unsigned integer types and f32/f64. Evaluate each part once,
left to right. Preserve UTF-8 bytes of text and insert no spaces, separators,
or newlines. Zero parts produce empty text. Unsupported aggregates, resources,
pointers and user-defined conversions are rejected before execution.

Primitive conversion is locale-independent. Integers use exact decimal form;
bool uses `true`/`false`; floating parts use the same display contract as
`system.text.format_f64`, including documented special values and negative
zero. Round-trip numeric formatting/parsing is a separate library deliverable;
JSON has its own stricter precision and finite-value policy.
`text("a", 1)` permits explicit construction; assignment, arithmetic and
ordinary calls do not gain implicit text/number coercion. No text `+` is added.

`print`, `println`, `write` and `append` accept the same ordered parts.
`println` adds exactly one LF after the parts. Zero-part print does nothing;
zero-part println emits LF. `write(path)` writes an empty file. `append(path)`
does not add bytes. Argument commas do not change grammar elsewhere.
The closed constructor family supports up to 256 typed parts and a 1 MiB
constructed UTF-8 result. This is not general user-defined variadic syntax.
Value arguments are evaluated once, left to right, before output begins.
Part/result limits and failure-before-publication are boundary-tested.
Output may stream parts without constructing one intermediate text, provided
observable evaluation and failure ordering remain identical.

### Prelude and ordinary library access

Script entries automatically select the public `system.script` facade. An
explicit declaration or import resolves before a prelude fallback, without
changing Core local-shadowing, duplicate-name or ambiguity rules. Do not
inject private `runtime_*` aliases into user lookup. Qualified missing names
such as `io.no_such_function` must fail even when an unrelated builtin exists.

Ordinary Core code can explicitly `import system.script;` and use `script.*`.
`text(...)` needs no such import. A prelude operation resolves to a declaration
and signature; its availability is checked for the execution context before
any user effect. User declarations named `print` remain ordinary declarations,
not instructions to bypass type checking or call a host bridge.

### Friendly I/O facade

| Surface | Required behavior |
| --- | --- |
| `input(prompt)` | Write the prompt before blocking; return one UTF-8 text line; empty line is valid, EOF is a distinct failure |
| `open(path)` / `open(path, mode)` | Return an owned File; default read mode; explicit read/write/append modes; no browser/application dispatch |
| `read(path)` | Read bounded UTF-8 text; no replacement decoding of malformed data |
| `write(path, parts...)` | Replace file contents with ordered UTF-8 parts; report write/flush failure |
| `append(path, parts...)` | Append ordered UTF-8 parts; document creation and failure behavior |
| `download(url)` | Return bounded response bytes, with explicit ownership |
| `download(url, path)` | Stream to a temporary destination and publish a complete file only on success |

These are convenience forms of real typed library operations. Keep checked
`status`/`out` forms available for recovery, including EOF and provider errors.
Existing `system.io` and `system.file` checked operations remain valid. Exact
new checked export signatures and resource publication/movement must be
recorded alongside their implementations, not inferred from examples here.
No default-argument grammar is introduced; open forms may use overloads.
Explicit `scope file.close(handle)` remains the owned-file cleanup model.

Convenience failure promotes an operational failure into a declared script
checked-failure boundary. It is not a hidden exception, catchable control-flow
construct or ignored `status`. Run required no-fail cleanup in LIFO order,
publish no failed `out`/owner, report the operation and source, then terminate
the boundary nonzero. Core must explicitly opt in by importing the facade;
native scripts use the same boundary. Do not implement this with an intentional
bounds trap, invalid optional, longjmp over owners, or raw process exit.

### Everyday libraries

Provide bounded, documented text splitting/joining/replacement/search,
builders, useful concrete collections, integer/floating parsing and formatting,
paths, filesystem copy/traversal/temp/safe replacement, structured processes,
streaming/cancellation, clocks/deadlines, common encodings and checksums.
JSON parsing/writing must define UTF-8, surrogate handling, depth/size limits,
duplicate keys, number precision, finite values and ownership. General
generics are not a prerequisite; pure OpenC libraries are preferred where
they can share semantics across all execution contexts.

### Asynchronous networking

Provide a verified HTTPS client with certificate/hostname validation, bounded
redirects, deadline/cancellation and streaming. System networking/TLS providers
are permitted; a hidden downloaded runtime or sidecar is not.

Provide a bounded asynchronous HTTP/1.1 server with an independently driven
2,000-connection load qualification. Completion queues, buffer ownership,
operation identity, cancellation races, backpressure and shutdown are public
contracts. Distinguish scheduler work from CPU-heavy application work.
No general `async`/`await`, closures or public callback/function-pointer
language extension is required; typed completion records and explicit dispatch
are sufficient. Server TLS, HTTP/2 and WebSockets are not implied by HTTP/1.1.

### Live documents

Provide headless text/JSON documents with stable identity, revisions, checked
ranges/nodes, grouped edits, transactions, undo, snapshots, notifications,
explicit save and stale-revision/conflict rejection. Revision units must be
documented; edits must not split an encoded scalar. Failed transactions leave
the prior revision unchanged. Watchers use bounded/coalesced notification and
cancellation contracts. Never replay previous effects because source changed.

### Binary inspection and supervised execution

Provide bounded byte/endian access and safe PE/COFF inspection of headers,
sections, imports and exports. Reuse qualified parser interfaces where possible.
Malformed offsets/counts are data failures, not unchecked reads. Supervised
executable launch uses structured argv, explicit cwd/environment, separated
streams, deadlines, cancellation and descendant cleanup. Inspection never
loads a DLL or executes inspected input.

### Diagnostics

Unknown, private, ambiguous and unsupported calls are diagnosed before user
execution, with source span, explanation and safe help. Preserve stable
machine identities while keeping internal milestone/bridge implementation
labels out of the main user explanation. CLI/LSP/editor consumers share
diagnostic records; this milestone does not redesign the GUI. Runtime errors
name operation, source and useful call context. Warnings must be actionable,
not downgraded ownership/status violations.

## Rejected alternatives

- A second dynamically typed language or implicit variables/coercions.
- Adding text `+`, `join`, `concat` and several equivalent prelude aliases.
- Comma as a general concatenation operator.
- Importing every library export into every source file.
- New handwritten overloads for each possible multipart arity/type mixture.
- Magic runtime name fallback or silent unsupported-operation no-ops.
- General closures, rich Office engines, arbitrary machine-code execution or
  a new target bundled into this milestone.
- Calling a subset, stub implementation or 2,000 idle sockets completion.

## Evidence required

Seven maintained public-API acceptance programs, all applicable execution
contexts, positive and negative diagnostics, failure cleanup, incremental
session/no-replay and resource stability. Network capacity requires an
independent load source/config and active traffic, slow clients and disconnects.
Retain the complete SH-37 compiler/library matrix and pinned twenty-generation
fixed point on the identical frozen executable, at most 12 MiB. Current-source
compiler 256 MiB private/64 MiB working-set guards remain unchanged.

The [implementation plan](implementation_plan.md) and
[qualification manifest](qualification.json) enumerate required evidence.
Generated documentation must distinguish authored contracts from executed
qualification. A missing verifier or acceptance program is FAIL, never SKIP.
