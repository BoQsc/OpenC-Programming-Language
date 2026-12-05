# OpenC workbench

For language/API lookup and the complete capability map, start with the
[developer reference](REFERENCE.md) and [capabilities](CAPABILITIES.md).
This page covers workbench operation and command workflows.

The [1.3.0-rc.1 prerelease](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.3.0-rc.1)
provides the modern editor/reader, SH-30 guides, document tabs and flash-free
desktop launch. It passed the local UI/CLI matrix, but strict bootstrap release
qualification remains open; it is not a fully qualified stable release. The stable
[1.2.0 workbench](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0)
is the earlier SH-29 baseline; the newer behavior below requires the prerelease
or a current development build.
See the [exact qualification record](../VERIFICATION_STATUS.md);
later source changes have their own qualification. The published binary
still reports `OpenC 1.1.0` via `--version` and embeds the old 1.1.0 publication
snapshot deliberately; use the release SHA-256 for identity.

The Windows x64 workbench is one `openc.exe`. Copy it to any directory and run
it offline. Windows 10 version 1809 or later supplies the native window controls,
fonts and ConPTY program terminal. Built-in libraries, starter projects, help and
rule descriptions are embedded in the executable.

Explorer double-click uses the GUI-subsystem executable: no console is allocated
and an existing editor receives files as tabs. CLI commands retain parent-console
or redirected streams. Interactive shells do not implicitly wait for this GUI
EXE: use CMD `start "" /wait openc.exe ...`, a CMD script, or PowerShell
`& .\openc.exe ... | Out-Host`. Wait before reading the exit code. See
[Windows shell waiting](reference/TOOL_REFERENCE.md#windows-shell-waiting).

## Offline reference (SH-29)

Click **Reference (F1)** or press F1 to open the full reference in a separate
native window. The current reader lists Full Reference first, Practical Guide
second, followed by capabilities, foundations and precise library/tool rules.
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
and opens its entry file as a tab in the existing editor, or starts an editor
when none is open. It preserves other tabs and never executes the example
automatically. `--export-example` instead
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

## Design v1 graphical workbench

The maintained graphical editor follows the light Design v1 layout. Its icons
are embedded in the single executable; no icon folder, WebView or UI runtime
needs to be installed. The historical Classic UI is preserved separately in
`history/classic-ui-v1/`, not maintained as a second editor implementation.

The primary toolbar provides one Run/Stop button, Save, Open, New, Build and Tools.
There is no whole-document Evaluate button. Tools opens the optional Interactive
Session; F6 or Ctrl+R opens it without executing the current document.
The Run button becomes Stop while a build, evaluator or program is active, then
returns to Run on completion or cancellation. F8 remains the Stop shortcut.
The window title explicitly identifies the application as OpenC Editor.
Hover over any button for an explanation and its available keyboard shortcuts.
Tooltips cover icon-only controls, pane dividers, tab closing and the separate
reference window. Run/Stop and .p-association hints follow the current action.
Settings > Night mode is a checked toggle for a dark editor, project tree,
tabs, toolbars, search, REPL input and status bar, with brighter syntax colors
and icons. It applies immediately without changing the source, selection or
pane sizes, and is remembered in the per-user `workbench-v1.ini` file.
Editor, output and Project scrollbars, their corner junctions, selected Project
rows and flat tab borders also use explicit dark colors, even when Windows is
in light mode. Scrollbars support thumb dragging, arrow/track clicks, held-arrow
repeat and arrow/Page/Home/End keys. Turn Night mode off to restore the native
light scrollbars. Console and Interactive Session retain their ANSI colors.
Native menus, file dialogs and the separate reference
reader use Windows' own appearance; a dark editor title bar is requested where
the Windows version and system theme support it. Long visible lines are colored
across the viewport; text outside the highlighted region remains readable.
The title bar shows the version and `build` followed by the first 12 hexadecimal
digits of the running executable's SHA-256. Settings > Copy build information
copies the complete hash and executable path for bug reports. `openc --version`
prints the same full identity. This identifies the actual binary, not just its
filename or a release number; older builds without this label are not this update.
Restart an already-open editor after replacing a downloaded executable.
The small arrows on Save/Open/New expose Save As, Open folder and starter-code
menus. Undo/Redo remain available with Ctrl+Z/Ctrl+Y. Find (Ctrl+F or F3) is an
inline field: activate Find or Ctrl+F, type a query and press Enter. Clicking
elsewhere or Escape hides the input and restores the Find button without losing
the query. The text input cannot receive clicks while inactive; activate Find
again to edit the retained query.
Right-click the source editor, press the Menu key or Shift+F10 for Undo/Redo,
Cut/Copy/Paste/Delete, Select All, Find, Run/Stop and Build. Unavailable editing
actions are disabled. Ctrl+Enter in the source editor also builds and runs;
Enter in Program remains program input, not a Run shortcut.

Project is an expandable directory tree. Drag its right-hand divider horizontally
to resize it; the pointer changes to a left/right resize cursor. The divider
extends alongside the Project header and tree, and its width persists on restart.
Selecting a source opens a tab, never
executes it. The Project menu opens a folder, refreshes the tree or moves to its
parent. The tree is bounded to 2,048 loaded entries per root. The current file's
full path remains available through the tab's right-click Copy Path action and
the location breadcrumb. Show in Explorer and Copy Path live in tab context
menus rather than the toolbar; right-clicking an inactive tab targets that file
without replacing the active editor contents.

The plain-text editor adds syntax colors and a line-number gutter. Saved files
remain UTF-8 source, never rich text. The status bar shows the current operation,
a separator and contextual guidance, plus line/column and UTF-8 indicators.
Tabs keep independent text, selection, scroll position and undo history.
Tab close glyphs are deliberately small, with larger unchanged click targets.
An inactive tab closes with one click on its X without first selecting it or
changing the current document. Releasing outside the X cancels the gesture.
Unsaved changes still require Save, Discard or Cancel; Cancel keeps the tab.
Precision touchpad deltas accumulate in both directions instead of being
dropped or treated as full pages. Editor coloring is cached ahead of the visible
region and deferred during scrolling/scrollbar capture so it does not fight navigation.

Console is the single default view for compiler diagnostics and program output.
While a program is running, type its answers in that same Console; after it exits,
the result stays there. Idle Console is read-only. F2 focuses Console or returns
to the source editor. There is no separate Output/Program tab choice.

Tools > Interactive Session (Ctrl+R or F6) opens an optional persistent evaluation
view with a field explicitly labelled OpenC code. Entering code here evaluates a
cell, not input to the running program. Right-click a source selection and choose
Evaluate selection in Interactive Session to evaluate only that selection.
Run always starts fresh and never borrows the session's variables.
Clear removes only the visible transcript; Reset Session discards variables and
declarations without changing Console or source. Close Session hides the optional
view, retaining its state until reset or a source/project context change.
Copy copies the visible view's text. A running program still belongs to the
source from which it began. Run/Stop cancels an active program or evaluation.

Drag either pane divider to resize. Focused dividers accept arrow keys. Settings
offers **Compact** (default) and **Comfortable** UI density, independent editor
font sizes (12, 14, 16, 18 or 20), and Reset pane sizes. Compact uses 13-unit UI
text, 16-unit icons, 40/30/30-unit toolbar/integration/tab rows, tighter tree rows
and a 22-unit status bar. New profiles use 14-unit editor text. Sizes are logical
units scaled by Windows DPI, not fixed physical pixels. Density does not change
editor text size or Windows display scaling; existing font choices are retained.
These preferences are stored in
`%LOCALAPPDATA%/OpenC/workbench-v1.ini`; they are not product dependencies.

Run updates the output and status without rebuilding the entire window layout.
Resize batches control placement before presenting a buffered descendant repaint;
the parent background does not erase the editor, toolbar or terminal surfaces.
Subtle pane borders and section dividers separate the work areas. Status text
and the success indicator share an optically aligned row in both densities.

The build recipe, icon provenance and local noninteractive-desktop verification
are documented in `docs/WORKBENCH_DESIGN_V1.md` and `icons/README.md`.

## Start writing immediately

Run `openc edit`, type the following in the editor, and click **Run**
(F5):

```openc
io.println("Hello, world!")
```

Each New document receives a stable `untitled-<tab number>-<integer>-<integer>.p`
name immediately. Run saves it in `%LOCALAPPDATA%\OpenC\Scratch` without a
filename prompt, then shows output or errors below the editor. Each Run starts
a fresh program. Repeated runs update the same untitled file; a new document
gets a new name. The tab name, on-disk basename and Copy Path result stay
consistent; obtaining a location does not rename it to `scratch-...`. The internal
Scratch recovery folder is retained for compatibility, and existing files are
not renamed. Untitled files remain after closing the workbench. **Save As**
(Ctrl+Shift+S) lets you choose a permanent location and name.

The bottom status bar shows the current operation on the left, followed by a
vertical separator and contextual guidance. The guidance updates for running,
building, stopped programs and errors without using a row above the editor.

Short scripts can use top-level statements without an import, `main`, or a
semicolon on the final expression. This Run mode accepts up to 64 KiB of source.
A source file with a top-level `main`, or an opened project, uses the native
build-and-run path instead. The `script` CLI command keeps its usual syntax.

## Windows files and Explorer

Right-click a file tab for **Show in Explorer** and **Copy Path**. These actions
apply to the clicked tab, including an inactive one, without activating it.
**Show in Explorer** opens the containing folder with that source file
selected. Clicking the displayed file location does the same. For an untitled
document, OpenC first creates its automatic recovery file without a filename
prompt, retaining the untitled basename already shown in the tab. Revealing an existing file preserves any unsaved edits in the editor;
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
the editor reports that case accurately. The explicit second command opens
Windows Settings for that separate choice; there is no Default Apps toolbar button. Keep the
binary at the registered location, and register it again after moving it.

The association button reflects Windows' current state: **Disable .p opening**
when OpenC is the active handler, and **Enable .p opening** otherwise. It checks
at startup, after each click, and while the editor is open. Disable restores the
ordinary association recorded before enabling, or removes only OpenC's own
default when no earlier association was recorded. It also removes OpenC's own
`.p` candidate entries so Windows does not select it automatically as the only
candidate. An unrelated application's default and entries are preserved.

Double-clicking a `.p` file associated with OpenC opens it as a horizontal tab
in the existing graphical editor. Its path is visible and its contents are
ready to edit. If no editor is running, OpenC starts one. Reopening the same
file selects its tab and preserves unsaved edits; case variants and hard-link
aliases of the same disk file also select the existing tab. Opening a file
never executes it. Explicit opening works without registration:

```powershell
openc --open "C:\My project\hello.p"
openc "C:\My project\hello.p"
openc gui --new-window "C:\My project\hello.p"
```

`--new-window` explicitly requests another editor window. Ordinary file opens
reuse a matching editor from the same executable and user profile. Concurrent
launches are serialized during startup so rapid file opens converge on one
editor. Different copied binaries and isolated profiles keep their own editors.

## Document tabs

**New** (Ctrl+N) creates an untitled tab. **Open** (Ctrl+O), file-browser source
selection, `:open PATH` and **Open example** add or select tabs. Click a tab or
use Ctrl+Tab / Ctrl+Shift+Tab to move between files. Each tab retains its text,
undo history, caret/selection and scroll position. An asterisk marks unsaved
changes. The title, location breadcrumb and Copy Path identify the selected file.

**Close tab** or Ctrl+W closes the selected tab. A dirty tab offers Save,
Discard or Cancel. Closing the window checks inactive dirty tabs too. Closing
the last tab leaves an empty untitled tab. Save and Save As apply to the active
tab; choosing a file already open in another tab is refused to protect that
document. A failed open leaves the existing tabs intact.

Console, the build/program controller and optional Interactive Session are shared
by the window. Run uses the selected document; selection evaluation uses only
the selected code. A running program continues when
you select another tab; its source stays identified above the shared output.
Stop ends that program from any tab. Opening or switching source/project
contexts can clear prior REPL bindings, with the existing context-change
notice; editor text and input history remain available.

There are at most 32 open tabs, with the existing 1 MiB source/undo bounds per
document. An over-limit native edit must be shortened before switching tabs;
its current text is kept. Closing it permits an explicit Discard. Untitled
tabs receive independent random recovery files on Run or Show in Explorer.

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
openc edit hello/main.p
openc edit --tui hello/main.p
```

Double-click `openc.exe` in Explorer to open the graphical editor, or reuse its
existing window without replacing unsaved code or running anything. A console
allocated just for that launch is detached; an existing terminal is never closed.
`openc` without arguments in an existing terminal or with redirected streams
prints the program header and help. `openc --help` always requests help.
Use `openc edit [FILE.p]` to request the GUI editor from any context or
`openc edit --tui [FILE.p]` for the terminal editor. `edit --gui` is explicit GUI
mode and `edit --new-window` bypasses existing-window reuse. Legacy `gui` and
`tui` commands remain explicit aliases. A bare source path does not open an editor.
Windows .p associations continue using the explicit `--open FILE.p` command.

Both interfaces provide an editor, file browser, diagnostics, REPL and program
terminal. The graphical window adds native file dialogs, mouse selection and
clipboard support. Run and Build save the document automatically. The terminal pane accepts
input for the running program; its output can contain terminal control sequences.

| Key | Action |
| --- | --- |
| F1 | Offline help |
| F2 | GUI: switch source editor/Console; TUI: switch editor/program terminal |
| F3 or Ctrl+F | Find |
| F4 | Next diagnostic |
| F5; Ctrl+Enter in GUI source editor | Build and run |
| F6 | GUI: open Interactive Session without executing source; TUI: evaluate source |
| F7 | Build |
| F8 | Cancel the owned build, program or evaluator |
| Ctrl+N / Ctrl+O / Ctrl+S | New / open / save |
| Ctrl+Shift+S | Save As (graphical window) |
| Ctrl+Z / Ctrl+Y | Undo / redo |
| Ctrl+R | GUI: open Interactive Session; TUI: enter a REPL cell or command |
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
