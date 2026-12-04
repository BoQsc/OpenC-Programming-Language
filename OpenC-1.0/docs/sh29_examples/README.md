# Runnable OpenC examples

Start with the [developer reference](../REFERENCE.md) for precise rules and the
[capability map](../CAPABILITIES.md) for target and execution-mode limits. The
[developer guide](../DEVELOPER_GUIDE.md) builds these examples into a learning
path. These are complete source files, rather than fragments requiring an
unmentioned surrounding function.

| Example | Mode | What to try |
| --- | --- | --- |
| [hello](hello/README.md) | Native | Build an independent executable with Unicode output. |
| [input](input/README.md) | Windows script evaluator | Ask for a name in Program, press Enter, and receive a greeting. |
| [arguments](arguments/README.md) | Native | Quote an argument with spaces; observe usage exit 2. |
| [unicode](unicode/README.md) | Native | Compare scalar and byte lengths; handle a failed `out`. |
| [report](report/README.md) | Native, two modules | Read UTF-8, count lines, write a report, handle I/O failures. |
| [cleanup](cleanup/README.md) | Native | Close a resource on success and an early return. |
| [script](script/README.md) | Script evaluator | Execute top-level statements and pass arguments. |
| [eval](eval/README.md) | Expression evaluator | Evaluate arithmetic without producing an executable. |
| [window](window/README.md) | Windows script evaluator | Open a visible window until you close it; use explicit hidden mode for tests. |

Commands below assume a PowerShell prompt in this directory and `openc.exe` on
`PATH`. If it is elsewhere, use `& 'C:\tools\openc.exe'` in its place.

```powershell
openc build --project=hello/openc.project.json --output=hello.exe
./hello.exe
openc script script/task.p -- 'from 世界🙂'
openc eval '6 * 7'
```

All native projects name the libraries embedded in `openc.exe` using `@openc/`
paths. They need no external C compiler, runtime installation, or repository
standard-library directory. Keep every file listed for a project together:
`report/main.p` alone does not include its `lesson.summary` module.

## Repeatable checks

[manifest.json](manifest.json) is the authoritative example inventory. Each
entry gives its source, project (or `null`), execution mode, Windows x64 target,
resource files and exact output cases. Top-level expected values describe the
first case; `cases` contains the complete qualification set, including expected
nonzero program exits. All source and text fixtures are UTF-8 without a BOM,
with LF newlines. Expected stdout and file text are compared as UTF-8 bytes.

Paths in `resource_files`, `source`, `project` and fixture `source` are relative
to that entry's `directory`. Case file paths and arguments refer to a **fresh
working directory for each case**. Copy its fixtures there before execution.
Do not run the file-writing cases in a folder containing valuable data. The
report and cleanup programs replace their explicit output file.

For native entries, build the project once to a test-owned `.exe`, then execute
that binary for each case. For script entries use `openc script SOURCE -- ARGS`.
For `eval`, pass the UTF-8 contents of `source` as one expression argument; do
not pass its filename as the expression. Capture both streams, check the exact
exit code, inspect `expected_files`, and require `absent_files` to stay absent.
When a case specifies `stdin`, supply those exact UTF-8 bytes and then EOF.
An empty `stdin` means immediate EOF, not an interactive Enter key.
Native case exit 3 or 5 can be a successful *test of error handling*; it is not
a successful program operation.

Use hidden Windows processes (`CREATE_NO_WINDOW`) for noninteractive checks.
The window test passes `--hidden` explicitly, destroys its own HWND, prints its
checked result and exits normally within the five-second deadline. Terminating it
at the deadline is a failure, not a substitute for its cleanup assertions.
Running that example normally opens a visible window until it is closed.

The native/script labels are deliberate: a supported evaluator FFI call does
not establish that the native linker can emit the same arbitrary external
symbol. These examples do not claim other operating systems, every native ABI,
or every declaration in the reference catalog is evaluator-supported.
