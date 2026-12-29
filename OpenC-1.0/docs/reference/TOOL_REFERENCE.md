# OpenC tool reference

## SH-38 native scripting

`openc script task.p -- ARGUMENTS` executes a fresh typed script. To create a
standalone executable from that same top-level source, use
`openc build --script task.p --output=task.exe`; `openc run --script task.p -- ARGUMENTS`
builds and runs it with the caller's working directory and arguments. Building
never runs user statements. Ordinary `build FILE.p` still requires a `main`
entry; the explicit `--script` switch does not redefine ordinary native code.

The public scripting prelude exposes short typed I/O actions and `text(...)`
provides explicit ordered text construction. Read the
[complete API reference](../sh38/generated/API_REFERENCE.md) before the
[practical scripting guide](../sh38/SCRIPTING.md). The checked libraries remain
available for recovery and resource cleanup stays explicit. A GUI-subsystem
compiler still requires explicit waiting where documented by the shell.

This is the practical reference for the checked-in Windows x86-64 compiler and
workbench. Core language authority remains 1.0; compiler/tool versions are
separate. [Publication status](../../release/PUBLICATION_STATUS.md) identifies
the released binary. [Workbench documentation](../WORKBENCH.md) describes the
released desktop startup and file associations. A command
documented from current source does not retroactively qualify an older release.

## Invocation, paths and results

Run `openc help` (aliases `--help`, `-h`) for the CLI overview, `openc version`
(alias `--version`) for the compiler version, and `openc target` for the target,
pointer width, profile and backend. The implemented native target is Windows
x86-64 Hosted; changing a JSON label does not enable another code generator.

The forms below use **`--name=VALUE` as one argument**. Quote the whole argument
if its value contains spaces, for example `"--project=C:\My app\openc.project.json"`.
Positional paths may likewise be quoted. The shell removes those outer quotes;
do not include quote characters in the filename. Program arguments follow a
separate `--` and preserve empty arguments, Unicode and Windows quoting.

The general space-separated option and parenthesized-call interfaces described
in [CLI normalization](../../tools/specs/CLI_NORMALIZATION.md) are design
contracts, not implemented aliases for all these commands. In particular,
`build --profile=strict`, `--diagnostics=json`, `--context-record=...`, general
`--target=...`, and `build(profile="strict")` are not current universal options.
Use only a command's listed options. Avoid repeated options: parsers differ,
and there is no universal duplicate-option override rule.

Relative command paths resolve from the working directory unless stated
otherwise. Project source paths resolve relative to the project file. Keep
outputs separate from authored inputs and make parent directories before using
commands that do not create them. A report path names a file, not a directory,
except the explicitly directory-valued `release --output` and artifact prefixes.

| Outcome | Process result |
| --- | --- |
| Successful command | Usually `0`; inspect the requested report as well. |
| Build, language, I/O or audit failure | Usually `1`; diagnostics explain the failing operation. |
| Invalid arguments | Most project/advanced commands use `64`; workbench/eval/script/file shortcuts use `2`. Do not assume one universal usage code. |
| `run` succeeds in building and launching | The program's signed `i32` exit status, represented by Windows as its process exit code. |
| `fmt --check` finds changes | `1`, even when the source is valid; the record says `WOULD_CHANGE`. |
| Unknown `explain` rule | `2`. |

Standard output contains requested values, summaries or program output; standard
error carries human errors. For automation, prefer the explicit JSON result
files and their schema/status fields. A timing record is not a build record,
and a report that was written successfully can still describe a failed build.
Never reuse an old output/report as evidence that the current invocation passed.

## Create, build, check and run

### Explicit editor startup

```text
openc
openc edit [--gui|--tui] [--new-window] [FILE.p]
openc gui [--new-window] [FILE.p]
openc tui [FILE.p]
```

With no arguments, an Explorer-style launch opens or reuses the GUI editor without
allocating a console. An existing terminal or redirected
input/output selects the versioned program header and help, not an editor.
`openc --help` always requests help regardless of launch context.
`edit` selects the GUI editor by default; `--tui` selects the terminal editor
and requires interactive input/output. `--gui` explicitly selects GUI mode.
`--new-window` is GUI-only. Repeated mode flags, unknown options and multiple
source paths are usage errors (`64`). Source paths containing spaces must be
quoted. Opening a file edits it without executing it. `gui` and `tui` remain
explicit compatibility commands; a bare source path no longer launches an editor.
Windows file associations use `openc --open FILE.p` and retain editor-tab reuse.
The GUI's title identifies OpenC Editor and the exact binary build ID.

### Windows shell waiting

The current single executable uses the Windows GUI subsystem to avoid automatic
console windows when opening the editor or a `.p` file. CLI commands attach to an
existing parent console when needed and preserve valid redirected handles; they
do not allocate a new console. Interactive CMD/PowerShell do not automatically
wait for GUI-subsystem applications. Do not rely on a bare interactive invocation
for sequencing or its immediately observed exit code.

In interactive CMD, wait explicitly:

```bat
start "" /wait "C:\Tools\openc.exe" eval "6 * 7"
echo %errorlevel%
```

CMD command scripts (`.cmd`/`.bat`) wait for GUI applications automatically.
In PowerShell, use a pipeline (also when inspecting `$LASTEXITCODE`):

```powershell
& .\openc.exe eval "6 * 7" | Out-Host
$LASTEXITCODE
$answer = & .\openc.exe eval "6 * 7" | Out-String
```

For Unicode native output in Windows PowerShell 5.1 pipelines, set
`[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)` before the
pipeline; its legacy default code page otherwise misdecodes UTF-8 bytes.

Automation should wait on the process and capture its standard streams, for
example Python `subprocess.run`. Unicode text, redirected input/output/error and
the process exit status remain available. Explicit `gui`/`edit --gui` commands
from an existing terminal retain that terminal; console-free launches stay
console-free. This Windows 10-compatible choice prioritizes flash-free single-EXE
desktop launch over implicit interactive-shell waiting.

Project manifests may specify top-level `"subsystem": "windows"` for graphical
executables or `"subsystem": "console"` (the default for ordinary projects).
The self-hosted workbench project selects `windows`; native cold and cached builds
honor this option. It selects a PE subsystem, not an event loop or GUI framework.

`openc build` also accepts an optional top-level `"windows_manifest": "app.manifest"`
path, resolved relative to the project file. The XML is embedded as PE
`RT_MANIFEST/1`; it is not shipped or extracted as a runtime sidecar. Duplicate,
empty or non-string values are rejected, and a missing manifest fails the build.
Manifest-bearing builds currently bypass the object cache so changes to the XML
cannot reuse a stale resource. The self-host project uses this field to declare
Windows compatibility needed by its retained transition surface. Explicit
`openc artifact` builds use their existing `--manifest=FILE` option instead.

### Create a project

```text
openc new DIRECTORY [--template=console|window|script]
```

`console` is the default. The command creates editable sources and
`openc.project.json`, then prints the project path. `window` creates a native
window example; `script` creates a script and a native entry example. An existing
destination is refused. Only one `--template` is accepted; unknown template names
and extra options are usage errors. Required starter content comes from the
embedded bundle, so copying the executable alone is sufficient.

### Build one source file

```text
openc build FILE.p [--output=PROGRAM.exe] [--timings=TIMINGS.json] [--no-cache]
openc run FILE.p [-- PROGRAM-ARGUMENTS...]
```

The lowercase `.p` suffix selects the single-file build/run shortcut. Build
defaults to an `.exe` beside the source. It creates a temporary project mapping
the source plus the embedded six Hosted modules and the bundled foundation/window
modules; it does not discover arbitrary neighbouring user modules. Use an
explicit project for those. This shortcut uses an uncached native build;
`--no-cache` is accepted but does not enable a different file mode.

`run` creates an owned temporary executable, launches only after successful
compilation, connects standard streams, waits, returns its exit code and removes
owned build outputs. It does not accept build's output/timing options. User
arguments must follow `--`; arguments before it are not silently forwarded.
The constructed program command has a 64 KiB buffer bound. Neither `run` nor
opening a source file substitutes for a declaration of an entry function.

### Build a declared project

```text
openc build --project=PROJECT --output=PROGRAM.exe [--timings=TIMINGS.json] [--no-cache]
openc build PROJECT PROGRAM.exe [--timings=TIMINGS.json] [--no-cache]
openc check --project=PROJECT [--output=CHECK.json]
openc run --project=PROJECT [-- PROGRAM-ARGUMENTS...]
```

`build` validates the project and emits native x64/PE32+ code. Both project and
output are required. The ordinary project build uses a best-effort object cache
at `PROGRAM.exe.openc-cache/objects`; `--no-cache` selects the direct path.
The cache is optional acceleration, not an authority for source validity.
Deleting cache files must not change program semantics. `run` uses an owned,
uncached temporary build rather than leaving this cache beside the project.

Build also writes `PROGRAM.exe.build.json`, currently schema
`openc-sh5-windows-build-v1`, with status, backend and toolchain-use facts.
This compact implementation record is not the complete generic
[build-record design](../../tools/specs/BUILD_RECORD_SPEC.md). `--timings`
writes a separate phase/counter record; phases may include overlapping work,
so do not add worker durations and interpret the sum as wall-clock time.
Failure to write a required build/timing record makes the command fail.

`check` performs project and native semantic validation without writing a
runnable program. Its optional `openc.check.v1` record preserves stage output
and outcome; human diagnostics retain source locations and rule identities.
The positional project form is also accepted for `check` and `run`. Native
`run` executes the project's selected `main`; script mode has different entry
semantics, described below.

### Project manifest and module lookup

An ordinary project explicitly maps logical modules to source files:

```json
{
  "name": "two-module-example",
  "edition": "OpenC 1.0",
  "profile": "standard",
  "target": "windows-x86_64",
  "modules": {
    "app": ["main.p"],
    "app.math": ["math.p"]
  }
}
```

This is a manifest fragment demonstrating module mapping; supply the matching
sources and any imported library mappings before building it. Several files
can contribute to one module. The project's logical module map, not the file
extension, determines module identity. Array entries are paths relative to the
manifest directory or explicit absolute paths. Use forward slashes in JSON
paths; a literal backslash requires JSON escaping.

The source loader's operative map is `modules`. Descriptive fields such as
`name`, `edition`, `profile`, `target` and `output_directory` are available to
context/report tooling; they are not a general dependency manager or a promise
that every field in the broader
[project design](../../tools/specs/PROJECT_AND_BUILD_CONTEXT_SPEC.md) drives
native compilation. In particular, arbitrary link-library lists and a target
label do not install a provider or enable cross compilation.

Explicit projects must include mappings for user modules and for authored library
bodies they depend on. The frontend recognizes a limited set of built-in
`system.*` and `windows.raw.*` module names; recognizing a name is not the same
as registering the full authored provider. A copied-alone compiler does not
search your disk for a missing user module. Template/file-shortcut
projects use allowlisted `@openc/...` virtual source paths for embedded
libraries. These are bundle identifiers, not writable filesystem paths. Start
from a generated template or the maintained
[library project](../../standard_library/openc.project.json) when adding modules.
Do not assume all authored Windows/raw modules are embedded in every mode.

## Formatting and context inspection

```text
openc fmt (--check|--write) (--project=PROJECT|SOURCE.p|--source=SOURCE.p) [--output=FORMAT.json]
openc info --project=PROJECT [--context|--sources|--modules|--limits|--dependencies|--target|--types] [--json] [--output=CONTEXT.json]
```

`fmt` requires exactly one mode and exactly one project/source selector.
`--check` does not write source and fails if formatting would change it.
`--write` rewrites formatted source; retain a version-control diff when applying
it to a project. Syntax errors are errors, not an invitation to repair source
silently. Canonical output is UTF-8, LF, four-space indentation; the preferred
width is 100 columns. The optional `openc.format.v1` report gives mode, input,
file/change/error counts and status (`PASS`, `WOULD_CHANGE`, or `ERROR`).
Project formatting skips read-only `@openc/...` resources rather than rewriting
embedded libraries; an unavailable referenced resource is still an error.
See the [formatter contract](../../tools/specs/FORMATTER_SPEC.md) for style.

`info` defaults to the `context` view. The other selectors choose source paths,
module mappings, limits, dependencies, target details or built-in types. Select
one view per invocation. `--json` sends `openc.tool_context.v1` to standard
output; without it the command prints a human summary. `--output` writes the
selected JSON record independently of the stdout choice. It reads/parses project
context rather than building or running the application. The current dependency
view is an empty array, not automatic package resolution. Reported target/type
facts describe this implementation; they are not a successful cross-target probe.

## Test programs and conformance

```text
openc test (--manifest=TESTS.json|--project=PROJECT) [--list] [--filter=TEXT] [--jobs=N] [--target=windows-x86_64-hosted] [--report=RESULT.json] [--no-run]
openc validate --manifest=MANIFEST --output=REPORT.json
```

`test` requires one manifest or one project. Direct-project mode treats that
project as one test with expected exit `0`. A manifest declares named projects
and their expected process results:

```json
{
  "schema": "openc.test_manifest.v1",
  "tests": [
    {"name": "normal", "project": "normal/openc.project.json", "expected_exit": 0},
    {"name": "reject-input", "project": "reject/openc.project.json", "expected_exit": 2}
  ]
}
```

Manifest project paths are relative to the manifest. Tests are name-sorted.
`--filter` selects names containing the supplied text; `--list` reports selected
names without execution. `--no-run` checks selected projects without running
their programs. `--jobs=N` requires a positive integer and records the request;
this implementation still executes sequentially. The only accepted test target
is `windows-x86_64-hosted`. No tests selected is `NO_TESTS` and a failing exit,
not an empty success.

The optional `openc.test_result.v1` record contains selected tests, commands,
source identity, outputs/diagnostics and summary counts. Results distinguish
`LANGUAGE_FAILURE`, `ASSERTION_FAILURE` (unexpected exit) and
`INFRASTRUCTURE_FAILURE` (launch/read/write failures). A listed test is not a
passed execution. Native test executables currently use names such as
`openc-test-0.exe` beside the compiler: that location must be writable and separate
test invocations sharing it should not run concurrently. See
[test schema](../../schemas/TEST_MANIFEST.schema.json)
and [test contract](../../tools/specs/TEST_TOOL_SPEC.md).

`validate` is the repository's authored conformance runner, not discovery of
arbitrary application tests. It consumes the declared manifest and writes its
report; the equivalent positional form is `validate MANIFEST REPORT.json`.
The repository manifest is `conformance/fixtures/MANIFEST.json`. Runtime fixtures
really build/run and require their declared inputs; a copied-alone binary does
not include the complete repository test corpus merely because it embeds help.

## Diagnostics, identities and hashes

```text
openc explain RULE-ID
openc hash FILE
openc interface-fingerprint --project=PROJECT --output=REPORT.json
```

`explain` looks up the embedded Core rule index and prints the rule's identity,
title, phase, chapter and status. Retained compatibility identities are identified
as historical rather than silently promoted to active rules. An unknown ID is an
error. The command is a lookup summary; the full normative text, related rules and
examples are in the [Core authority](../../standard/core/OpenC_Core_Current.md)
and [diagnostic catalog](../../standard/core/metadata/OpenC_Core_Diagnostic_Catalog.json).
The more extensive explanation fields in the tooling design are not all printed
by today's command.

`hash` prints a file's SHA-256 for integrity comparison. `interface-fingerprint`
validates/collects the project and writes the native interface fingerprint
report, without selecting a final executable output. It requires the exact
`--project=... --output=...` order. Interface identity is not interchangeable
with the complete source hash, compiler executable hash or a signature.

Compile diagnostics identify source spans and stable rule IDs where available.
Checked runtime failures such as overflow and bounds failures are process/runtime
outcomes, distinct from compile errors and returned `status` values in a program.
Inspect both exit status and the captured streams. No universal
`--diagnostics=json` flag is currently implemented; use `check --output`, test
reports or LSP diagnostics for their respective machine-readable surfaces.

## Evaluation, scripts and sessions

```text
openc eval EXPRESSION
openc script FILE.p [-- SCRIPT-ARGUMENTS...]
openc repl
```

Pass the expression as one shell argument, for example `openc eval "1 + 2"`.
`eval` creates one session, evaluates, performs cleanup and prints program output
and a trailing value when present. `script` reads a file and executes its top-level
statements in source order. Declaring a function does not call it; `main` is the
native build/run entry, not an implicit script call. Script arguments after `--`
are visible through the process module. Extra arguments without the separator
are rejected.

`repl` retains declarations and variables across cells. A trailing expression
prints its value. Compile rejection preserves prior committed state; a runtime
fault invalidates the session until reset. External effects already performed,
including file writes, are not rolled back. Deferred cleanup runs at reset/exit.
The prompt accepts redirected input and emits terminal prompts only when attached
to a terminal. Incomplete cells continue on subsequent lines; incomplete input
at EOF is an error. A cell and an input line are each bounded to 64 KiB.

| Session command | Result and constraint |
| --- | --- |
| `:help` | List the command spellings. |
| `:type EXPRESSION` | Compile for type lookup without executing the expression. |
| `:vars` | Show retained variables. |
| `:load FILE` | Read and execute source in the session; file effects are real. |
| `:save FILE`, `:export FILE` | Write normalized session source, not a frozen memory snapshot or an executable. Re-executing the export repeats its statements. |
| `:reset` | Finish cleanup and replace the session with a fresh one. |
| `:quit` | Finish cleanup and leave the prompt. |

Native and evaluator paths share language checking but have separate execution,
provider and resource limits. Read the [capability map](../CAPABILITIES.md) before
assuming a Windows/native API can execute in an evaluator. Worker cancellation
or a limit failure is not successful evaluation. See [workbench mode details](../WORKBENCH.md)
for the editor and terminal bounds.

## Offline reference and editable examples

The following SH-29 commands describe the current development implementation;
they are not present merely because a binary reports version 1.1.0. Use the
matching candidate's reference bundle and qualification evidence.

```text
openc docs [TOPIC]
openc docs --list
openc docs --search TEXT
openc docs --gui [TOPIC]
openc docs --examples
openc docs --open-example ID
openc docs --export-example ID DESTINATION
```

With no topic, `docs` lists the embedded reference; `--list` is explicit listing.
`TOPIC` selects an indexed topic identifier or its virtual resource path and
prints the page. An API or diagnostic alias selects its individual contract/rule
entry within a shared module/chapter page, with a reminder to consult that full
page for common target, mode and ownership notes. Actual qualified API spellings,
including source underscores, are lookup aliases; overload entries retain their
distinct identifiers. For example, `openc docs system.file.open_read` looks up
that API rather than executing it. Use the indexed identifiers from the actual
candidate rather than guessing filenames. `--search TEXT` matches canonical
topic IDs, titles and page content, plus matching alias identifiers, using ASCII
case-insensitive comparison; the query is a separate
argument, at most 1024 UTF-8 bytes, not `--search=...`. No match is an empty search
result, not proof the queried capability is implemented. An unknown direct topic
is an error. `--gui` opens the native reference window, optionally at a topic.
For an API/diagnostic alias, the GUI retains the full shared page and scrolls to
the indexed entry instead of hiding the surrounding contract.
These commands read embedded content and do not require a browser or network.

`--examples` prints the bundled example inventory. `--export-example` writes all
allowlisted files for that example, including its project and input assets, to a
**new** destination and prints the entry path. Existing destinations, even empty
directories, are refused. `--open-example` creates a fresh editable copy under
the user's OpenC scratch location (using the temporary-directory fallback if
needed), prints its entry path and opens a separate graphical editor. It does
not execute the source or modify the embedded original. Copies remain available
for editing; build/run is an explicit subsequent action. File/export failures
return `1`; invalid command shapes return `64`. There is no `docs --output` flag.

Within the workbench, reference routing uses `:docs TOPIC`, `:search TEXT` and
`:example ID`. Opening documentation is independent of the current application
session; opening an example must preserve the existing document and edits. The
same authored reference pages feed repository navigation and the embedded reader.
The complete copied-alone search/topic/example flow and the executable's size
must be tested on one exact candidate before claiming offline qualification.

In the graphical workbench, **F1** and the visible **Reference (F1)** button open
a separate native reader. Its page is read-only. Select a topic in the list or
enter a topic ID/search text in the search field and press Enter. **Ctrl+F** or
**Ctrl+L** focuses that field; **Alt+Left/Alt+Right** walks reader history;
**F1** returns to the index and **Esc** closes the reader. Select an example topic
before choosing **Open Example**; this opens its editable copy in another window,
leaving the original workbench's dirty document intact.

In TUI, F1 opens a full-screen reference view without replacing the editor's
document. The following bindings apply **while that reader is open**; outside it,
Ctrl+O and Ctrl+F retain the editor's file-open and find meanings.

| TUI reader key | Action |
| --- | --- |
| F1 | Show the reference index. |
| Ctrl+O | Enter a topic identifier. |
| Ctrl+F | Enter reference search text. |
| Ctrl+P | Enter a workbench command, such as `:docs TOPIC`, `:search TEXT`, or `:example ID`. |
| Up/Down, PageUp/PageDown | Scroll the reference vertically. |
| Left/Right | Pan horizontally across a wide page or source listing. |
| Home/End | Go to the beginning/end of the reference body; Home also resets horizontal pan. |
| Enter | Open the topic named by the first tab-separated field of the current indexed line, when that field is a valid topic ID. |
| Esc | Cancel the active reader prompt; with no prompt, return to the unchanged editor. |

The [SH-29 qualification contract](../SH29_QUALIFICATION.md) requires positive
GUI and TUI interaction evidence in addition to redirected CLI output. A
successful `docs --list` does not qualify keyboard navigation, example opening
or document preservation by itself.

## Graphical, terminal and Windows integration

```text
openc gui [FILE.p]
openc tui [FILE.p]
openc --open FILE.p
openc FILE.p
openc associate [--default]
```

`gui` and `tui` select the native graphical or terminal interface; the optional
source starts an editor document. Opening a `.p`/`.P` positional file or `--open`
is a graphical **open**, not source execution. These opening/association forms
are local-preview additions; consult the release boundary before relying on
them in the public 1.1.0 binary.

In the local preview, launching with no arguments from Explorer opens or reuses
the GUI; an existing terminal or redirected startup prints ordinary CLI help.
The released 1.1.0 startup is described separately in the workbench guide.
Opening another source creates a tab in the existing editor and preserves other
unsaved work. Use `edit --new-window FILE.p` to request a separate editor window.

`associate` registers the current executable for this user's `.p` files.
`--default` additionally opens Windows Default Apps; registration is not a claim
that a protected UserChoice was changed. The GUI's enable/disable controls have
their own state checks and restoration behavior. Registration refers to the
executable's path: after moving it, register the new location. None of these
operations makes double-click execute the source. Show in Explorer selects the
file in its containing folder; Copy Path supplies the full path. The exact
behavior and shortcuts are in [Windows integration](../WORKBENCH.md#windows-files-and-explorer).

The workbench's F1/help, file operations, F2 pane switch, F3 find, F4 diagnostic,
F5 run, F7 build and F8 cancel are interface actions, not additional
CLI flags. Workbench commands such as `:open`, `:write`, `:browse`, `:newproject`,
`:build`, `:run`, `:cancel`, `:eof` and `:history` operate on the owned interface
state. `:eof` closes program input; cancellation ends only owned processes.
Use the [complete interaction table](../WORKBENCH.md#both-interfaces) for bindings.
In the graphical editor, F6 or Ctrl+R opens the optional Interactive Session;
it does not evaluate the whole document. Tools and the source context menu
provide explicit selection evaluation and session reset. Console combines
compiler messages, program output and live program input, without a separate
Output/Program tab choice. The TUI retains its F6 source-evaluation action.

## Language server and editor deployment

```text
openc lsp --stdio
openc editor-package --root=ROOT [--compiler=OPENC.exe] --output=EXTENSION.vsix
```

LSP stdio is a protocol transport, not a REPL. Send JSON-RPC 2.0 messages with
`Content-Length` byte framing; do not insert shell prompts or logging on the
server's stdout. Initialize once, send `initialized`, synchronize open documents
with strictly increasing versions, request operations, then `shutdown` and
`exit`. Stale changes are ignored. File URIs, versions and source positions must
refer to the synchronized document; unopened-document operations may be rejected.

Implemented operations include document open/change/close, incremental changes,
diagnostic publication, formatting, document symbols, hover, definition,
references, completion, prepare-rename/rename and workspace-folder changes.
Rename returns validated edits; the client applies them. Cancellation accepts
`$/cancelRequest`; remembered cancelled numeric IDs return `-32800`.
Requests before initialization return `-32002`; unknown methods return `-32601`.
The server stores eight open documents, four MiB per source/frame and eight
remembered cancellation IDs. The first-party client additionally bounds pending
requests and restart attempts.

The extension methods listed in the
[language-server design](../../tools/specs/LANGUAGE_SERVER_SPEC.md), such as
`openc/ownershipState`, are not implemented merely by appearing there; the
current dispatcher returns method-not-implemented for unsupported requests.
Workspace configuration does not silently change Core validity or add a provider.

The first-party [VS Code client](../../editors/vscode/README.md) runs the native
server. `editor-package` creates the deterministic VSIX from repository inputs;
`--compiler` chooses the packaged compiler, defaulting to the current executable.
Packaging is separate from installing, activating and qualifying the extension
in a clean editor profile. Retain the requested VSIX and its hash; see the
editor/finalization audit commands below for evidence production.

## Native artifacts, ABI and saved-object linking

```text
openc artifact --project=PROJECT --kind=KIND --output=FILE-OR-PREFIX [OPTIONS]
```

| Kind | Result and required context |
| --- | --- |
| `exe` | Native PE32+ executable; console subsystem by default. |
| `cached-exe` | Console executable with authenticated partition/object reuse; requires `--cache-prefix`. |
| `coff-object` | A COFF object for the project, not a runnable image. |
| `module-coff-set` | Module COFF files and manifest under an output prefix; optionally link the complete set with `--linked-exe`. |
| `dll` | Native DLL with exported functions; requires `--dll-name=NAME`. |
| `static-library` | COFF archive; not itself an executable or a declaration of arbitrary external-library compatibility. |
| `import-library` | Import library for the declared DLL exports; requires `--dll-name=NAME`. |

Artifact options:

| Option | Meaning and combination rules |
| --- | --- |
| `--subsystem=console|windows` | Select console or graphical PE subsystem; console is default. Native `cached-exe` supports both; `module-coff-set` remains console-only. A graphical subsystem does not supply an application event loop. |
| `--manifest=FILE` | Embed the application manifest bytes as resource type 24, ID 1, language 1033, code page UTF-8; rejected for object/archive/module-set kinds. |
| `--resource=FILE` | Embed the file's raw bytes as RCDATA (type 10), ID 1, language 1033; this is not an `.rc` compiler or general `.res` importer. Rejected for object/archive/module-set kinds. |
| `--dll-name=NAME` | DLL identity for DLL/import-library generation. |
| `--report=REPORT.json` | Write `openc.windows_artifact.v1`: status, kind, output, subsystem, resource facts and source/output byte counts. |
| `--timings=TIMINGS.json` | Write native phases, counters and cache observations. |
| `--profile-type-queries` | Enable query profiling; requires `--timings`. |
| `--stable-coff-symbols` | Request stable symbol names; accepted only for `coff-object`. |
| `--module=LOGICAL.NAME` | Select one module in `module-coff-set`; nonempty, at most 1024 bytes; incompatible with `--linked-exe`, cache and source partitions. |
| `--linked-exe=FILE` | Link a module set into an executable; accepted only with `module-coff-set`. |
| `--cache-prefix=PREFIX` | Nonempty, at most 4096 bytes; `cached-exe`, or console `module-coff-set` with `--linked-exe`; not a module-only build. |
| `--source-partitions=2|4|8|16|32` | Partition cached EXE or linked module-set work; incompatible with module-only selection. |
| `--source-chunks=1|2|4|auto` | Source-worker policy for EXE/cached EXE. Other kinds default to one; a partitioned module set additionally permits explicit four. This is separate from cache partition count. |

`cached-exe` rejects manifest/resource inputs. EXE worker selection defaults to
automatic; other artifact kinds default to one worker. A requested configuration
can still fail a target/representation limit; valid CLI syntax is not evidence
that arbitrary foreign COFF or unsupported ABI values can be linked.
Each manifest/resource input is bounded to 16 MiB. The writer copies payloads;
it does not validate every application manifest policy or generate icon/version
resource trees from source directives.

Example native image commands (require a project with an appropriate entry or
exports; replace the paths with your own inputs):

```text
openc artifact --project=app/openc.project.json --kind=exe --output=app.exe --subsystem=windows --manifest=app.manifest --report=artifact.json
openc artifact --project=lib/openc.project.json --kind=dll --dll-name=sample.dll --output=sample.dll
openc artifact --project=lib/openc.project.json --kind=import-library --dll-name=sample.dll --output=sample.lib
openc artifact --project=app/openc.project.json --kind=cached-exe --output=app.exe --cache-prefix=cache/app --source-chunks=4 --source-partitions=32 --timings=cache.json
```

The native backend uses the Microsoft x64 ABI and Windows PE/COFF formats. C-shaped
syntax is not C source compatibility. Do not pass Core `text`, slices, resources
or safe references across an external binary boundary without the prescribed
adapter. Use the supported Windows module wrappers and explicit unsafe/raw
boundary contracts; verify scalar widths, signedness, layouts and ownership for
the actual API. General callbacks/first-class function values are outside the
separately authored Native 1.0 interface scope. See the
[Native boundary specification](../../standard/native/OpenC_Native_Current.md)
and [Windows module reference](../../standard_library/WINDOWS_MODULES.md).
DLL exports are named from the emitted source function identifiers, not a
universal overload-mangling scheme. Design a distinct, ABI-safe entry name for
each externally called operation and inspect the produced exports. An exported
function must have emitted code; a declaration alone is not a DLL implementation.

Saved-object relinking has a deliberately narrower interface:

```text
openc module-coff-link --entry=$openc$HASH --output=PROGRAM.exe --object=A.obj --sha256=HASH [--object=B.obj --sha256=HASH ...]
```

The order is fixed: entry, output, then adjacent object/hash pairs. Supply the
actual stable entry name and recorded **64 lowercase hexadecimal SHA-256 digits**
for each object; the two `HASH` placeholders above have different roles. In
PowerShell quote the entry argument with single quotes to preserve literal `$`.
Inputs are caller-ordered and authenticated before linking. Paths are bounded
to 4096 bytes, output must differ from each object, and the saved-object CLI
permits at most 64 objects. The restricted linker also bounds the combined set
to 4096 functions and rejects unsupported sections/relocations, duplicates and
undefined symbols. It emits a console PE; it is not a drop-in MSVC linker.

Deploy an EXE independently of the compiler; no OpenC runtime DLL, C compiler or
SDK is needed for ordinary generated programs. Windows system APIs still require
their supported OS. If an application explicitly uses another DLL or external
asset, deploy that dependency with its own integrity and licensing contract.
DLLs/libraries are artifacts consumed by a host/linker, not launched with `run`.
Do not equate packaging success with runtime compatibility or installation.

## Repository workflows, auditing and release preparation

These commands consume repository files or explicit evidence; they are not all
useful from a copied-alone EXE. `ROOT` means the `OpenC-1.0` tree containing
`VERSION`, compiler projects, plans and authored fixtures. Give writable, separate
output directories. They return nonzero when a required check or report fails.

| Invocation | Inputs and observable result |
| --- | --- |
| `audit --root=ROOT --output=REPORT.json` | Repository source/rule/fixture audit with coverage results. |
| `pe-audit --input=FILE --output=REPORT.json` | Inspect a PE image and write structural/import/runtime checks (`openc.native_pe_audit.v1`); does not execute arbitrary input as an application. |
| `lsp-audit --output=REPORT.json` | Run the compiler's declared language-server transcript checks. |
| `editor-audit --root=ROOT --output=REPORT.json` | Check first-party editor integration inputs/contracts. |
| `finalization-audit --root=ROOT --vsix-a=A.vsix --vsix-b=B.vsix --clean-profile=EVIDENCE.json --output=REPORT.json` | Compare independently prepared editor packages and consume clean-profile evidence; does not manufacture that interactive evidence. |
| `pe-coff-audit --root=ROOT --artifacts=DIR --output=REPORT.json` | Build and exercise the declared PE/COFF fixtures, retaining artifacts. |
| `com-winrt-audit --root=ROOT --artifacts=DIR --output=REPORT.json` | Exercise declared optional COM/WinRT wrappers and artifacts on Windows. |
| `contract-audit --root=ROOT --output=REPORT.json` | Check repository implementation/release contracts. |
| `process-guard --output=REPORT.json` | Run the owned process resource/timeout/output guard probes; failures remain failures. |
| `workflow --root=ROOT --output=REPORT.json [--mode=daily|full]` | Execute the native repository workflow; default mode is `daily`. `full` requests fresh complete work rather than treating unchanged evidence as newly executed tests. |
| `benchmark --project=PROJECT --output=REPORT.json [--runs=1..20]` | Native chained compiler build/validation benchmark; default is 20. Retains samples, executable identity, closure and guard observations in `openc.native_benchmark.v1`. |
| `release --root=ROOT --output=DIR` | Prepare/compare deterministic standalone and source archives, relocated rebuilds and native checks; writes its release-workflow evidence. Does not commit, tag, upload or publish. |

`benchmark` is a compiler self-build/closure gate, not a generic microbenchmark
runner for any application. Although `--runs=1..20` is accepted, the current
overall PASS requires **20 exact chained outputs**, required records, the
five-sample summary thresholds and the memory guards. A short exploratory run
does not satisfy that contract. These native benchmark limits are distinct from
SH-28/SH-29 independent comparator and complete final-matrix qualification.

Native release preparation reads the version and release plan, hashes inputs,
creates repeated archives, verifies members/manifests and performs relocated
checks. It requires the full declared source tree and relevant build records.
Owner authorization, immutable release identity and download-back verification
are separate publication acts. See the [release runbook](../../release/LOCAL_BUILD_TEST_RELEASE_RUNBOOK.md)
and [current qualification contract](../SH28_QUALIFICATION.md).

## Internal and historical compiler entry points

The dispatcher retains these for fixture observation, bootstrap recovery and
owned workers. They are separate from the application command interface above;
do not expose their untrusted inputs as a public service or use trusted builds
to claim normal validation passed.

| Entry | Arguments and purpose |
| --- | --- |
| `--parse SOURCE.p` | Lexer/parser observation stream. |
| `--project PROJECT` | Project/module observation and validation. |
| `--semantic-decl PROJECT`, `--semantic-resolve PROJECT`, `--semantic-flow-safety PROJECT`, `--semantic-ir PROJECT`, `--semantic-ir-native PROJECT` | Stage-specific semantic/IR observations for regression tools. |
| `--native-check PROJECT` | Internal validating native semantic path used by `check`. |
| `--native-build PROJECT OUTPUT.exe [TIMINGS.json]` | Internal validating native build. |
| `--native-build-trusted PROJECT OUTPUT.exe [TIMINGS.json]` | Bootstrap/performance-only path that omits normal validation; not a replacement for `build`. |
| `--native-audit PROJECT REPORT.json` | Internal native audit emission/timing path. |
| `--windows-x64-substrate REPORT.json` | Emit the x64 substrate audit record. |
| `--windows-pe32-runtime SOURCE.p OUTPUT.exe console|windows REPORT.json` | Explicit PE/runtime proof fixture. |
| `--windows-winmd-project INPUT.winmd OUTPUT-DIR MANIFEST.json` | Project raw Win32 metadata into generated modules and an inventory; not automatic qualification of every generated API. |
| `--emit-d PROJECT OUTPUT-DIR`, `--bootstrap-emit-d PROJECT OUTPUT-DIR` | Retained generated-D bootstrap/observation paths. |
| `--emit-c PROJECT OUTPUT`, `--bootstrap-emit-c PROJECT OUTPUT` | Retained generated-C bootstrap/observation paths. |
| `--bootstrap-build PROJECT OUTPUT GENERATED-DIR RUNTIME-DIR LIBRARY-DIR RECORD D-COMPILER` | Historical D-backed bootstrap requiring its explicitly named external toolchain. |
| `--windows-build PROJECT OUTPUT GENERATED-C RUNTIME-ROOT NATIVE-RUNTIME-DIR RECORD TCC-EXE` | Historical TinyCC-backed bootstrap; not today's normal native build. |
| `--lsp-audit-batch INPUT` | Internal framed-transcript batch helper. |
| `--process-guard-output-probe`, `--process-guard-memory-probe`, `--process-guard-working-set-probe`, `--process-guard-timeout-probe` | Owned guard-test children, intentionally exercising failure/resource behavior. |
| `--sh28-session-worker [--project=PROJECT] [--source=SOURCE]` | Private framed worker protocol owned by the workbench; not terminal input. Unknown/duplicate context options fail the protocol. |
| `--sh28-run-snippet FILE [-- ARGS...]` | Private workbench snippet route; use `script`/`eval` for the public CLI. |

Normal use does not require D, Python, TinyCC, an assembler or an external linker.
Their presence in explicitly selected historical bootstrap commands does not
make them dependencies of native `build`.

## Source authority and reference validation

Actual dispatch is in [main_driver.p](../../compiler/selfhost/source/main_driver.p).
Command implementations live in `cli*.p`, `sh28_driver.p`, `sh28_eval.p`,
`sh28_script.p`, `sh28_templates.p` and `backend_coff_link.p` under that source
directory. The [tool design specs](../../tools/specs/TOOLCHAIN_CONTRACT.md)
remain useful contracts; an unimplemented interface must stay explicitly marked
rather than be presented as a working invocation.

The [SH-29 plan](../DEVELOPER_REFERENCE_PLAN.md) requires generated command/UI
descriptors and read-only drift validation in addition to this authored prose.
Validation must compare dispatch aliases, parser options, argument order/arity,
constraints and session/UI bindings; reject duplicate, omitted, orphaned or
unknown entries; and preserve public/internal/historical classifications.
Presence in a table alone does not demonstrate execution or explanation coverage.

Generator acceptance requires declared inputs/outputs and schema versions,
deterministic UTF-8/LF output with stable IDs/order, and a `--check` that never
rewrites stale files. In an owned temporary copy, independently change an exported
declaration, command, diagnostic, executable example and bundled page: each
corresponding check must fail before regeneration, then pass after regeneration
and restoration. Preserve failure reasons and before/after hashes. Repeated
generation must produce identical bytes without timestamps or machine paths.
The independent completion audit additionally checks every public declaration's
explanatory contract, all 21 language chapters, candidate-executed examples,
working copied-alone offline search/topic/example navigation, and the complete
12 MiB binary ceiling. No documentation-only check substitutes for those gates.

### Required generator and completion evidence

The following is a validation specification, not a statement that these checks
have passed. Each result must identify the tested inputs, generator version and
outputs; runtime results also identify the exact compiler executable SHA-256.

| Check | Required acceptance condition and negative control |
| --- | --- |
| Public declaration coverage | Join all 191 current public declarations by module, declaration kind and full signature/overload identity. Include the 54 public fields/variants and preserve parameter modes. Reject missing, duplicate and orphaned IDs; removing one overload must fail even when another overload has the same name. Counts are this snapshot's baseline, not a substitute for deriving the source set. |
| Explanatory API contracts | Each supported declaration resolves to authored parameter/result, failure, encoding, lifetime/ownership and target/mode explanations. A resource's public layout and cleanup obligation remain discoverable. Raw projections explicitly identify unsafe/binary boundaries and unavailable modes. A declaration-only catalog entry cannot satisfy explanation coverage; delete an explanation association and require failure. |
| Language chapters | All 21 Core chapters resolve to complete canonical chapter content, rule/diagnostic identities and stable navigation. No chapter may be represented only by a title or a generic summary. Remove one chapter/topic mapping and require failure. |
| Command and interaction surface | Inventory dispatcher aliases plus command-specific parsers, argument order/arity and combination rules, session commands and UI bindings. Reference every public surface and classify internal/historical routes. Mutate a dispatched spelling or parser flag and require a stale/coverage failure without editing the expected descriptor by hand. |
| Diagnostic identities | Derive IDs from current rule/diagnostic metadata and resolve each to the appropriate canonical content. Check active and explicitly retained identities without inventing aliases. Change an ID or its chapter relation and require failure. |
| Capability claims | Join target, execution mode, bundle membership and exact-revision qualification independently. Missing execution evidence remains unqualified even when a declaration exists. Reject dangling references and a qualified claim whose evidence identifies a different candidate. |
| Example completeness | Every manifest entry includes its entry source, complete module/project inputs, fixture assets and expected results, including error cases. Reject missing files, duplicate IDs, unsafe relative paths and orphan assets. A multi-module sample must fail validation if only its first source is packaged. |
| Example execution | Build/run all declared cases on the documented candidate; compare exit, stdout, stderr, expected file bytes and required file absence in fresh owned working directories. An expected nonzero program exit is distinct from a failed compiler invocation. Change sample source or expected output and require freshness/execution failure. |
| Link and topic integrity | Resolve local paths, heading/explicit anchors, source lines, topic IDs and API/diagnostic aliases. Validate alias UTF-8 byte-offset/length ranges against their shared canonical resource and require direct lookup to return the intended entry, not an unrelated prefix. GUI positioning converts that byte offset to UTF-16 correctly. Listing omits alias duplicates; search can expose distinct matching alias entries. Reject dangling, duplicate and unknown rows; do not silently omit them. |
| Resource integrity and bounds | Every embedded page/example has an allowlisted origin, virtual path, byte length and content hash. Enforce index row, individual decoded page, packed bundle and total decoded bounds before runtime use. Mutation of a bundled page must make the reference and content-bundle drift checks fail. |
| Determinism and read-only checks | Two independent generations from the same inputs are byte-identical. `--check` returns nonzero for stale output and leaves every input/output byte unchanged. No timestamps, absolute host paths or network reads enter generated resources. Removing an output must fail rather than be skipped. |
| CI enforcement | The committed workflow invokes freshness, identity, link and coverage checks on relevant input/generator changes and manual dispatch. CI checks committed bytes and cannot repair stale outputs before checking them. Retain the five input-class mutation failures and the restored clean results. |
| Copied-alone integration | Starting with only the exact candidate EXE, positively test listing, search, direct topic/API/diagnostic lookup, GUI navigation and example export/open. Preserve dirty editor state; do not execute an example merely by opening it. Verify exported complete projects build/run with expected results. Assert offline isolation and cleanup when qualifying offline behavior; enforce the 12,582,912-byte complete EXE limit. |

Archive the observed failures as well as clean results. A generated coverage
number establishes inventory membership, not the quality of an explanation, a
passing runtime, independent review or publication. Those remain separate
review and qualification decisions.
# Embedded automation

`openc tool help` lists native first-party tools. Implementations run inside the
single executable; repository sources and manifests are inputs, not an external
Python/PowerShell/batch tool payload.

- `tool refresh --root=ROOT --output=FRESH-DIRECTORY`: run the ordered native
  registration, command/reference/resource generation and all three freshness
  checks in fresh, guarded processes from this same executable. Each stage has
  a separate bounded receipt; `refresh.json` binds all eleven stages to the image.
  This intentionally updates source resources; rebuild afterwards. It does not
  qualify the compiler or replace the 87-gate matrix.
- `tool reference --root=ROOT --check`: full generated reference freshness.
- `tool resources|assets|register --root=ROOT --check`: bundle, icons and source
  registration freshness. Omit `--check` only for intentional regeneration.
- `tool bootstrap|qualify|workflow`: guarded native bootstrap and qualification;
  a component result never substitutes for the full same-binary matrix.
- `tool release --root=ROOT --request=JSON --output=FRESH_DIRECTORY`: local
  `verify-evidence`, `verify-set` or `verify-local` requests. This does not publish or authorize a
  release. See [native release automation](../sh39/release-automation.md).
- `tool benchmark-revision-ci REQUEST.json`: strict paired-revision CI request
  transport to the embedded controller. See [paired benchmark](../sh39/benchmark-revision.md)
  for required fields, independent Git dependency and original benchmark limits.
- `tool benchmark-portfolio-ci REQUEST.json`: strict native cold-cache portfolio
  transport with unchanged source-cut, baseline, pair counts and guarded budgets.
- `tool partition-pairs-ci REQUEST.json`: native pinned-revision bootstrap and
  source-COFF identity comparison. See [partition CI](../sh39/partition-benchmark.md).
- `tool qualification-controller-check`: JSON/profile and owned-receipt rejection
  contracts only; this command does not claim full qualification.

