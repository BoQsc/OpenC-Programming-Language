# SH-28: single-binary OpenC workbench

Status: **FINAL QUALIFICATION IS RECORDED PER REVISION**.
Scope recorded: 2026-12-03. The owner selected both a terminal text interface
and a native graphical window, a 10 MiB executable target and a hard 12 MiB
ceiling. This is the next milestone after completed SH-27. The earlier Linux
target suggestion is not the selected SH-28 scope.

This document records the design and acceptance criteria. Completion is not
inferred from its status text: the `OpenC SH-28 complete final-source matrix`
workflow must pass both independent complete matrices and their identity
comparison on the same revision. Its `independent-pair.json` records
`code_qualification_complete` and `milestone_complete`. Selected local gates,
private candidates and a successful push cannot establish completion.
Publishing a new release remains a separate owner-authorized action, recorded
as `publication_verified`.

## 1. Finished product

One Windows x86-64 `openc.exe` supplies compilation, script execution,
expression evaluation, a persistent REPL, program/project creation, an editor,
diagnostics, and an integrated program terminal in both interfaces.

Copy that executable alone to a clean directory, disconnect the network, and
use every advertised built-in feature. Required library content, templates,
help, rule/diagnostic data, terminal support and evaluation runtime are embedded.
Project source, saved settings and generated programs are ordinary user files.
The operating system supplies its documented APIs and fonts. The product needs
no installed compiler, SDK, OpenC runtime DLL, WebView, browser runtime, package
download or companion resource directory. Release orchestration and independent
comparison tools remain external evidence machinery, as in SH-27.

The graphical host uses Win32 window/text services. Its interactive program
terminal uses ConPTY; the initial supported workbench baseline is Windows 10
1809 or later and Windows 11. The console interface uses virtual-terminal
input/output. Both views share the same documents, commands and session model.
This baseline is a planning choice; target/support records must be integrated
before it becomes a release claim.

## 2. Proposed user commands

These commands define the interface under implementation; final qualification
is still required before they become release claims:

```text
openc                                      terminal workbench
openc tui                                  explicit terminal workbench
openc gui                                  native graphical workbench
openc repl                                 plain persistent prompt
openc eval "1 + 2"                          evaluate once and print the value
openc script task.p -- arg1 arg2            execute a script
openc run hello.p -- arg1 arg2              build and run a complete source file
openc build hello.p --output=hello.exe      create an independent executable
openc new hello --template=console          create a project
openc new hello --template=window           create a graphical starter project
openc new hello --template=script           create a script
```

Existing project-based build/run/check/fmt/test/info/LSP commands retain their
behavior. Native programs produced by `build` execute without `openc.exe` or
an OpenC runtime DLL. No-argument interaction requires a terminal; redirected
input/output uses a documented plain CLI path without screen-control escapes.
CLI build commands remain synchronous with stable exit codes and stream
redirection. GUI launch must preserve that contract for the other commands.

Both workbenches provide a file/project browser, editable source with undo/redo,
search, diagnostics with source navigation, build/run/cancel actions, persistent
REPL, program terminal, and offline help. Keyboard operation is complete in
both; the native window adds mouse/clipboard, resizing and DPI handling.

## 3. Shared implementation

```text
CLI / terminal UI / native graphical UI
                    |
       shared workbench and command model
                    |
        source/module/content provider
                    |
   existing lexer, parser, type/ownership checks
                    |
               typed Core IR
                 /       \
      native backend     compact evaluation executor
           |                       |
 independent EXE          persistent session worker
```

The application remains authored in OpenC. There is one parser, semantic
checker, diagnostic system, module resolver and set of Core safety rules.
The existing native backend remains the executable producer and differential
oracle. The preferred evaluator is a small executor for typed IR, optionally
encoded as compact internal bytecode; it does not introduce a second language
or independently implement name/type/ownership checking.

An early vertical prototype must prove the executor's coverage and size before
the complete UI is built. Native-call/ABI support must be inventoried explicitly:
each advertised script capability requires a shared runtime operation or a
first-party ABI bridge, with differential tests. A required feature cannot be
silently left as an unsupported VM opcode. Core and all six Hosted system
modules are mandatory evaluation coverage; the claimed Native/Windows import
surface must be listed and implemented before scope freeze.

Evaluation and program execution use child roles of the same executable.
One distributable file can launch multiple owned processes. The UI keeps its
event loop independent of user code. A framed, versioned protocol carries
requests, diagnostics, typed results, output and cancellation; protocol data
is bounded. Native program terminals use a shared terminal-grid/scrollback
model, with a renderer for each UI. Console output is parsed incrementally
across arbitrary UTF-8/escape-sequence read boundaries.

## 4. Script and REPL contract

Script mode accepts imports/declarations and ordered top-level statements;
evaluation additionally accepts an expression and displays its typed result.
Both use an explicit script entry grammar and source maps, rather than a
heuristic that guesses declarations from the beginning of a text line.
These entry forms are a separate tooling/script proposal and do not silently
change the Core module grammar. The proposal must define diagnostics,
compatibility, fixtures and the complete lowering before integration.

The persistent REPL contract is:

- Successful cells retain bindings, definitions and values for later cells.
- Entering a new cell does not automatically re-execute previous cells.
- A parse/type/ownership failure executes nothing and commits no new bindings.
- Resources and borrowed values have explicit session/cell lifetimes. Reset,
  scope exit and normal shutdown discharge each owned resource exactly once.
- Duplicate declarations follow a documented rule; the initial recommendation
  is existing duplicate-name diagnostics and an explicit reset, with ordinary
  assignment to mutable bindings supported. Function hot replacement is not
  implicitly promised.
- Runtime faults stop the current execution and invalidate/stop the affected
  session as necessary. External I/O and mutations already performed are not
  promised transactional rollback. A terminated worker starts a fresh session;
  the UI preserves the user's source and history and reports lost session state.
- `:help`, `:type`, `:vars`, `:reset`, `:load`, `:save` and `:quit` have stable
  meanings. Script export is explicit and reproducible from the recorded cells.

Persistent ownership, runtime-fault recovery and native-call behavior are major
design work, not a wrapper around repeatedly compiling accumulated source.
Process separation protects UI responsiveness; it is not an untrusted-code
security sandbox. User programs retain their normal OS permissions.

## 5. Embedded content and size

The current qualified compiler is 8,189,952 bytes (about 7.81 MiB). This leaves
about 2.19 MiB net growth for the target and 4.19 MiB for the hard ceiling.
Those are capacity limits, not estimates of completed new features.

Mandatory limits:

| Measure | Contract |
| --- | --- |
| Complete shipped executable target | 10,485,760 bytes (10 MiB) |
| Complete shipped executable hard ceiling | 12,582,912 bytes (12 MiB) |
| Features included in that count | Compiler, evaluator, both UIs, terminal, required content |
| Measurement | Actual complete executable file, not its compressed download |
| Existing native compiler resource gates | Preserve SH-27 gates and measurement definitions |

Size work begins with PE section/function/data accounting and an inventory of
the content each command reads. Required assets get deterministic IDs,
manifest hashes and a read-only embedded provider. Decode bounded content on
demand; do not extract a second toolchain at first launch. Optional writable
caches cannot be prerequisites for built-in offline use.

Reduce growth through shared UI/services, bounded compressed text resources,
constant-data deduplication and measured reachability-based code removal where
needed. Exported functions, callbacks, runtime entry points and address-taken
functions must be explicit roots for any code removal. Preserve unwind and
relocation correctness. Include the same complete feature set in every size
comparison. Generated-program sizes are separately measured on fixed console,
script-export and graphical fixtures; their budgets freeze at the prototype
checkpoint, with comparisons against the current backend.

## 6. Implementation sequence and parallel work

| Phase | Deliverable | Exit condition |
| --- | --- | --- |
| P0: contract and inventory | Command behavior, script/session proposal, host/API/import matrix, content reads, size accounting, fixed test scenarios | Required features and release gates are explicit; proposed latency/RAM budgets are calibrated once and frozen before full implementation |
| P1: complete vertical slice | A copied-alone executable evaluates one expression, runs a script, builds a native program and opens both minimal views | All operations work offline from a foreign directory; size is reported and below 12 MiB |
| P2: evaluation and resources | Complete typed execution, persistent cells, Hosted modules, native bridges, fault/cancel/reset behavior | Differential Core/Hosted tests and cross-cell lifetime tests pass; earlier side effects are never replayed implicitly |
| P3: usable workbenches | Shared editor/browser/diagnostics/commands, terminal model, console renderer, native window renderer | The same create-edit-evaluate-build-run scenario passes in both interfaces, including real interactive input |
| P4: full standalone product | Complete embedded content, templates, help, module resolution, dependency and size checks | Clean offline copy-only-binary gate passes with no product-side resource directory; all promised content is available |
| P5: qualification | Native/evaluation equivalence, UI/terminal robustness, long-session budgets, self-hosting and Windows regressions | Two independent clean jobs on frozen final source pass every mandatory gate; all raw observations and failures are retained |
| P6: release | Versioned artifacts, docs, compatibility records, hashes, owner authorization and remote verification | Published downloads match the authorized artifacts; milestone record is complete |

After P0 establishes interfaces, run three coordinated implementation streams:
(A) evaluator/session/runtime bridges; (B) embedded content, native backend and
size accounting; (C) shared editor/terminal plus both presentation layers.
Tests, CI and release assembly advance alongside all three. Integrate the P1
vertical slice early. Compare substantial execution/content/renderer candidates
in declared batches; select on complete behavior, size, latency and RAM rather
than isolated microbenchmarks.

Initial resource hypotheses for P0/P1 are: at most 5% regression against SH-27
on protected native workloads; 64 MiB private memory for an idle workbench,
128 MiB private memory for the standard evaluation-worker suite and 512 MiB
private memory across the tooling process tree; p95 UI input response within
50 ms; p95 cancellation acknowledgement within 250 ms; and
warm small-expression evaluation within 100 ms. These are proposed values,
not certified results. P0/P1 must publish exact hardware, workloads, process-tree
accounting, session/code/output limits and final numerical budgets. Freeze them
before optimization and qualification; later adjustment requires a documented
scope/budget decision rather than discarding an unfavorable observation.

## 7. Mandatory completion evidence

1. Both terminal and graphical interfaces are in the same shipping executable.
2. The complete file is at most 12,582,912 bytes, with measured progress toward
   10,485,760 bytes and component/section accounting.
3. Only that executable is copied to an offline, clean test environment. Build,
   script, eval, persistent REPL, new project, help and both UIs work from a
   foreign path; required external dependencies and companion files are absent.
4. Native compilation passes all 278 existing conformance fixtures and the
   SH-27 correctness, ABI, cache, throughput and resource regression gates.
   Evaluation has a complete coverage matrix for Core and Hosted operations,
   comparing values, output, faults, cleanup and diagnostics against native
   execution. Unsupported required operations fail milestone completion.
5. Session tests cover cross-cell values and borrows, moves, cleanup, duplicate
   definitions, failed declarations, faults, reset, interrupted input and worker
   restart. A side-effect counter proves old cells are not replayed.
6. Every UI passes create/open/edit/undo/search/diagnostic navigation/evaluate/
   build/run/cancel/save/close scenarios. GUI tests include mouse, clipboard and
   DPI; both include Unicode, resize, pipes, EOF and keyboard-only operation.
7. Terminal tests cover cursor movement, colors, scrolling, alternate screen,
   split escape/UTF-8 reads, interactive programs, bounded scrollback and clean
   shutdown/restoration. Every declared supported VT feature has a fixture.
8. Repeated sessions, open/close/reset loops, cancellation, large output and
   malformed input stay inside frozen parent/worker/process-tree budgets.
9. Generated console and graphical applications run after the tool is removed
   from the test machine. Script export matches the original fresh execution.
10. The new executable rebuilds the compiler from the separately supplied source,
    reaches exact Stage 2/3 closure and passes the strict 20-generation chain.
11. Two independent clean final-source jobs pass the complete matrix. Fast checks
    run on relevant commits; full headless/interactive qualification and artifact
    jobs also support manual GitHub workflow dispatch. Every report identifies
    source, compiler, asset bundle, target and budgets.
12. Deterministic packages are built twice, all required sources/manifests are
    included, and no open P0/P1 finding remains. No independent review is claimed
    without an actual review.

Release publication follows code qualification when separately authorized by
the owner. It requires publishing the exact qualified assets and downloading
them back with exact hashes. Older releases stay immutable. A passing code
qualification report does not certify publication or download-back verification.

## 8. Scope and decision record

Accepted product constraints: Windows x86-64 foundation; one executable; native
compilation and independent applications; scripts, evaluation and persistent
sessions; both UIs; 10 MiB target / 12 MiB ceiling; complete offline use.

Proposed engineering choices: typed-IR executor; shared workbench/terminal model;
Win32 GUI plus ConPTY; Windows 10 1809 minimum for the complete workbench;
OpenC-owned compressed embedded content. P0/P1 must test these choices before
they become implementation/release claims.

Language/script syntax and session rules are non-normative proposals until
integrated through the existing proposal/accepted-change process. Product
version and compatibility classification are decided with that integration.
Linux, new CPU targets, a package registry and hot replacement of running
functions remain separate possible milestones. SH-27 stays complete.

## References

- Existing CLI: `OpenC-1.0/compiler/selfhost/source/cli.p` and `main_driver.p`.
- Existing architecture permits an interpreter or target backend after typed IR:
  `OpenC-1.0/compiler/design/COMPILER_ARCHITECTURE.md`.
- Historical `tools/source/openc/tools/live.d` accumulates/checks source; it is
  not the required native evaluator or persistent executing session.
- [Windows virtual-terminal sequences](https://learn.microsoft.com/en-us/windows/console/console-virtual-terminal-sequences).
- [Win32 CreateWindowExW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-createwindowexw).
- [ConPTY / CreatePseudoConsole](https://learn.microsoft.com/en-us/windows/console/createpseudoconsole), including Windows 10 1809 minimum.
- `OpenC-1.0/maintenance/PROPOSAL_PROCESS.md` and `ACCEPTED_CHANGE_PROCESS.md`.
