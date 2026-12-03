# OpenC workbench

SH-28 implementation guide. Final release qualification is still in progress.

The Windows x64 workbench is one `openc.exe`. Copy it to any directory and run
it offline. Windows 10 version 1809 or later supplies the native window controls,
fonts and ConPTY program terminal. Built-in libraries, starter projects, help and
rule descriptions are embedded in the executable.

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

`openc` with no arguments opens the terminal workbench when attached to a
terminal. With redirected input/output it prints ordinary CLI help.

Both interfaces provide an editor, file browser, diagnostics, REPL and program
terminal. The graphical window adds native file dialogs, mouse selection and
clipboard support. Save a document before building it. The terminal pane accepts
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
