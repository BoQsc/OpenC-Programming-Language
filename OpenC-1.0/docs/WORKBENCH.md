# OpenC workbench

For language/API lookup and the complete capability map, start with the
[developer reference](REFERENCE.md) and [capabilities](CAPABILITIES.md).
This page covers workbench operation and command workflows.

Published [1.2.0 workbench](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0) (SH-29 complete).
The desktop-first startup, automatic scratch saves and Windows integration
below are included. See the [exact qualification record](../VERIFICATION_STATUS.md);
later documentation edits do not inherit qualification. The qualified binary
still reports `OpenC 1.1.0` via `--version` and embeds the old 1.1.0 publication
snapshot deliberately; use the release SHA-256 for identity.

The Windows x64 workbench is one `openc.exe`. Copy it to any directory and run
it offline. Windows 10 version 1809 or later supplies the native window controls,
fonts and ConPTY program terminal. Built-in libraries, starter projects, help and
rule descriptions are embedded in the executable.

## Offline reference (SH-29)

In the published 1.2.0 binary, click **Reference (F1)** or press F1 to open
the full reference in a separate native window. It starts with capabilities
and precise rules, followed by library/tool contracts, recipes and learning.
The reader is read-only and opening it preserves your editor text. Type a
topic/API/diagnostic ID or search text, then press Enter or **Search / Go**.
Select a topic on the left or a related-topic link below the page. Back and
Forward retain navigation history; Ctrl+F focuses search; F1 returns to the
index. No browser, network connection or documentation installation is needed.

```powershell
openc docs --list
openc docs --search ownership
openc docs system.file.read_text
openc docs OPENC-TYPE-BOOL-001
openc docs --gui
openc docs --examples
openc docs --export-example report C:\Projects\my-report
openc docs --open-example hello
```

**Open example** creates a fresh project copy in
`%LOCALAPPDATA%\OpenC\Scratch\example-...` (with a temporary-directory fallback)
and opens its entry file in a separate editor. It never replaces existing
editor code or executes the example automatically. `--export-example` instead
writes to your chosen new directory; existing destinations are rejected.
Multi-module examples include their project manifest and additional sources.
Read the example's instructions for required arguments and input files.

In the terminal workbench, F1 opens a full-page reference view. Ctrl+O selects
a topic, Ctrl+F searches, and Ctrl+P accepts `:docs TOPIC`, `:search TEXT` or
`:example ID`. PgUp/PgDn and Up/Down scroll the complete page; Left/Right pan
long lines; Home/End reach the ends. Enter follows a topic/link on the first
visible content line. Escape returns to the unchanged source document.

The manual is generated from the same maintained reference, structured
metadata and sample sources as the repository documentation. Freshness checks
reject stale generated content. This SH-29 feature shipped in 1.2.0; the
immutable published v1.1.0 executable retains its original F1 workbench help.

## Start writing immediately

Double-click `openc.exe`, type the following in the editor, and click **Run**
(F5):

```openc
io.println("Hello, world!")
```

The graphical workbench opens directly. Run saves an unnamed document to a
unique `scratch-<random>.p` file in `%LOCALAPPDATA%\OpenC\Scratch` without a
filename prompt, then shows output or errors below the editor. Each Run starts
a fresh program. Repeated runs update the same scratch file; a new document
gets a new file. Scratch files remain after closing the workbench. **Save As**
(Ctrl+Shift+S) lets you choose a permanent location and name.

Short scripts can use top-level statements without an import, `main`, or a
semicolon on the final expression. This Run mode accepts up to 64 KiB of source.
A source file with a top-level `main`, or an opened project, uses the native
build-and-run path instead. The `script` CLI command keeps its usual syntax.

## Windows files and Explorer

**Show in Explorer** opens the containing folder with the current source file
selected. Clicking the displayed file location does the same. For an untitled
document, OpenC first creates its automatic recovery file without a filename
prompt. Revealing an existing file preserves any unsaved edits in the editor;
it does not write those edits over the disk file. **Copy Path** copies the full
location for use in other applications. The graphical shortcuts are
Ctrl+Shift+E for Show in Explorer and Ctrl+Shift+C for Copy Path.

Register OpenC for `.p` files using the editor's association controls or:

```powershell
openc associate
openc associate --default
```

Registration applies to the current Windows user and adds OpenC to **Open
with**. **Enable .p opening** registers OpenC directly, verifies Windows' active
handler, and confirms when `.p` files will open with this binary. It does not
open Settings. Enabling sets the ordinary per-user `.p` association directly,
including replacing an ordinary legacy default. Registration alone preserves
another default. A protected Windows UserChoice can still take precedence;
the editor reports that case accurately. **Default Apps** and the explicit
second command open Windows Settings for that separate choice. Keep the
binary at the registered location, and register it again after moving it.

The association button reflects Windows' current state: **Disable .p opening**
when OpenC is the active handler, and **Enable .p opening** otherwise. It checks
at startup, after each click, and while the editor is open. Disable restores the
ordinary association recorded before enabling, or removes only OpenC's own
default when no earlier association was recorded. It also removes OpenC's own
`.p` candidate entries so Windows does not select it automatically as the only
candidate. An unrelated application's default and entries are preserved.

Double-clicking a `.p` file associated with OpenC opens that file in a new
graphical editor, with its path visible and contents ready to edit. It does not
execute the source automatically. Each open creates a separate window, leaving
other editors and unsaved work intact. Explicit file opening also works without
registration:

```powershell
openc --open "C:\My project\hello.p"
openc "C:\My project\hello.p"
```

## Compile, run and create

```powershell
openc new hello --template=console
openc build hello/main.p --output=hello.exe
./hello.exe
openc run hello/main.p -- "an argument with spaces"
openc new window-app --template=window
openc new tasks --template=script
```

The console, window and script templates create editable source and an ordinary
project manifest. `new` refuses an existing destination. The window starter shows
a native message box. The script starter supplies `task.p` and a native `main.p`.

`build FILE.p` defaults to an `.exe` beside the source. `run` builds in an owned
temporary directory, connects the program's standard streams and returns its
exit code. Program arguments follow `--`. Produced executables run independently
of OpenC. Existing `--project=...` build, run, check, format and test commands are
available for projects with several source files.

## Evaluate and script

```powershell
openc eval "1 + 2"
openc script tasks/task.p -- first second
openc repl
```

Scripts execute top-level statements in order and can declare functions and
types. Call a declared function to execute it. A native program's `main` remains
the entry selected by `build` and `run`. Script arguments are exposed through
`system.process` after the `--` separator.

REPL cells retain variables and declarations. A trailing expression prints its
value. Earlier cells' output and other effects are not replayed. A compile error
preserves the prior session. A runtime fault invalidates the session; use
`:reset` before further evaluation. File writes and other external effects that
already happened remain observable.

| Prompt command | Action |
| --- | --- |
| `:help` | List session commands |
| `:type EXPRESSION` | Check and show a type without executing the expression |
| `:vars` | Show retained variables |
| `:load FILE` | Execute script source in the session |
| `:save FILE` or `:export FILE` | Save normalized source for the session |
| `:reset` | Finish deferred cleanup and create a fresh session |
| `:quit` | Finish deferred cleanup and exit |

Session exports contain source to execute later. Running an export performs its
statements again. Each cell has a 64 KiB source limit. Sessions have bounded
source, values, output and instruction counts; exceeding a limit gives a
diagnostic or stops the owned worker. The plain prompt accepts redirected input
without terminal control sequences.

## Both interfaces

```powershell
openc tui hello/main.p
openc gui hello/main.p
```

In 1.2.0, double-clicking opens the graphical workbench and
closes its newly created console. `openc` with no arguments in an existing
terminal opens the terminal workbench. With redirected input/output it prints
ordinary CLI help. Explicit `gui` and `tui` select either interface.

Both interfaces provide an editor, file browser, diagnostics, REPL and program
terminal. The graphical window adds native file dialogs, mouse selection and
clipboard support. Run and Build save the document automatically. The terminal pane accepts
input for the running program; its output can contain terminal control sequences.

| Key | Action |
| --- | --- |
| F1 | Offline help |
| F2 | Switch editor/program terminal |
| F3 or Ctrl+F | Find |
| F4 | Next diagnostic |
| F5 | Build and run |
| F6 | Evaluate editor source |
| F7 | Build |
| F8 | Cancel the owned build, program or evaluator |
| Ctrl+N / Ctrl+O / Ctrl+S | New / open / save |
| Ctrl+Shift+S | Save As (graphical window) |
| Ctrl+Z / Ctrl+Y | Undo / redo |
| Ctrl+R | Enter a REPL cell or workbench command |
| Ctrl+Q | Close, with an unsaved-changes check |
| Shift+PageUp / Shift+PageDown | Scroll the program terminal |

Workbench commands include `:open PATH`, `:write PATH`, `:find TEXT`,
`:browse DIRECTORY`, `:newproject DIRECTORY`, `:build`, `:run`, `:cancel`,
`:eof`, `:history` and the session commands above. `:eof` closes program input.
Paths may contain spaces. Cancellation ends only processes owned by the
workbench. A cancelled evaluator starts a fresh session for the next cell.

The editor accepts source up to 1 MiB and retains up to 256 undo edits within
4 MiB. The terminal model supports up to 240 columns, 100 rows and 512 scrollback
rows. Older output and diagnostics are discarded at their documented bounds.

Use `openc explain RULE-ID` for embedded rule descriptions and `openc help` for
the complete CLI command list.
