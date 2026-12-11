# OpenC Tooling and Diagnostics 1.0 — release-candidate baseline

Status: **OWNER-RATIFIED; WINDOWS X86-64 BUILD AND TEST PASS**

This component standardizes the interoperable surfaces of OpenC tools. It does not require one implementation architecture, but the first-party implementation reuses one compiler library across all tools.

## 1. Required commands

```text
openc check
openc build
openc fmt
openc info
openc explain
openc validate
openc lsp --stdio
```

Hosted-capable implementations may additionally provide:

```text
openc run
openc test
openc eval
openc live
```

## 2. Command syntax

Classical CLI syntax is primary:

```text
openc check source/main.p --profile=strict --diagnostics-format=jsonl
```

The OpenC-style alternative is also accepted:

```text
openc 'check(file="source/main.p", profile="strict", diagnostics_format="jsonl")'
```

Both normalize to one command-request record before dispatch. Ambiguous or conflicting values are rejected rather than resolved by last-wins guessing.

## 3. Diagnostics

A machine-readable diagnostic contains:

```text
severity
phase
stable rule ID
category
message
primary source span
related source spans
notes
safe help actions
source/expansion trace
active edition, profile, target, and extension context
```

Human wording may improve without changing rule identity. Tools must not require scraping terminal text.

## 4. Formatter

The canonical formatter is deterministic:

```text
four-space indentation
braces on the declaration/control line
semicolons retained
LF output
one final newline
100-column target width
comments preserved
no declaration, import, or field reordering
```

Formatting cannot change semantic meaning.

## 5. Language server

The language server uses JSON-RPC over standard input/output and supports, at minimum:

```text
text synchronization
rule-ID diagnostics
document symbols
hover
definition
references
completion
safe rename
formatting
```

It reuses the compiler's source manager, parser, name resolver, type checker, ownership model, and diagnostic engine.

## 6. Project context

The conventional project and lock files are:

```text
openc.project.json
openc.lock.json
```

They are tooling conventions, not source-language extensions. Project context maps logical modules to explicit source files, target context, profiles, generated source, dependencies, runtime providers, and output roots.

### 6.1 Official source-file convention

The canonical first-party and user-facing OpenC source-file extension is `.p`.
The letter is taken from the word "open" in OpenC. New source files, generated
source names, examples, templates, and default source discovery use `.p`.

The extension is a tooling and presentation convention, not a source-language
semantic. Commands accepting an explicit source path continue to accept the
path regardless of its extension, and logical module identity never derives
from the filename or extension. Tools shall preserve the supplied source path
in diagnostics and reproducibility records.

## 7. Conformance adapter

The adapter accepts structured fixture requests and reports:

```text
implementation identity
source and context hashes
fixture kind
phase reached
accept/reject/runtime outcome
diagnostics
stdout/stderr/exit status when executed
unsupported facilities
implementation limits
infrastructure failure
```

Rejecting everything, crashing, timing out, or claiming unsupported for a mandatory Core facility is not a pass.

## 8. Evidence states

Tooling records distinguish:

```text
AUTHORED
STRUCTURALLY_CHECKED
REVIEWED
EXECUTION_PENDING
EXECUTED
RELEASE_READY
RELEASED
```

A source package never upgrades itself to `EXECUTED` merely because build or test scripts are present.

## 9. First-party source

The current first-party source lives under `compiler/`, `tools/`, `scripts/`,
and `release/`. The required 1.0 command implementations build and pass their
Windows x86-64 test and conformance gates. Optional eval/live modes remain
experimental and outside the supported 1.0 claim.

## 10. SH-38 scripting execution

The current first-party development interface also defines:

```text
openc script FILE.p -- ARGS...
openc eval SOURCE
openc repl
openc build --script FILE.p --output=PROGRAM.exe
openc run --script FILE.p -- ARGS...
```

These are execution contexts for one typed language, not separate dynamic
grammars. Imports, declarations and ordered top-level statements use the shared
parser, lookup, type/ownership checks and typed representation. Native script
build creates a standalone program and performs no user I/O during compilation.
Program argv and cwd belong to the invocation, not the private build directory.
Source expansion retains original UTF-8 spans and a checked source map for
diagnostics; users must not be sent only to a temporary generated entry file.

Script prelude lookup follows ordinary declarations/imports and exposes no
private runtime aliases. Unknown, private, ambiguous or unavailable operations
are diagnosed before any user effect, with actionable explanation and source
context, rather than treated as requests for a missing runtime bridge.
Successful interactive cells retain state without replaying prior side effects.
Compile failure commits neither new bindings nor effects. Runtime checked
failure requires explicit reset before further session execution. Watch and
document changes never silently replay downloads, writes or process launches.

These contracts do not retroactively qualify historical releases. The complete
[SH-38 matrix](../../docs/SH38_QUALIFICATION.md) binds implementation support to
one source-frozen executable and keeps the full reference before the practical
guide. GUI polish and new publication are outside this milestone.
