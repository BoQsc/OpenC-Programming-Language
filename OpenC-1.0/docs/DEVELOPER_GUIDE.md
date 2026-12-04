# Build a useful OpenC program

For a precise rule or API contract, start with the [developer reference](REFERENCE.md),
[capability map](CAPABILITIES.md) and [public declaration catalog](reference/API_CATALOG.md).
This guide is a route through complete working programs. It does not replace
those references or expand the compiler's supported target and mode boundaries.

The outcome is a Windows x64 command-line tool that reads a UTF-8 file, analyzes
its lines and Unicode content, and writes a report. You will build it as two
logical modules, handle failures, and release file resources on every return.
Short scripts and a bounded Windows UI example follow the native project.

## 1. Choose how your code will run

| Goal | Command shape | Source shape | Result |
| --- | --- | --- | --- |
| Distribute a program | `openc build --project=PROJECT --output=APP.exe` | Functions including `i32 main()` | Independent Windows executable |
| Develop a native program | `openc run --project=PROJECT -- ARGS` | The same native project | Program output and exit code |
| Automate a short task | `openc script task.p -- ARGS` | Top-level statements and optional function declarations | Bounded evaluator execution |
| Calculate one expression | `openc eval '6 * 7'` | One expression passed as an argument | Printed value |
| Explore interactively | `openc repl` | Successive cells | A persistent evaluator session |

The supported target here is Windows x64. These lessons do not establish Linux,
ARM, freestanding, arbitrary native external linking, or unrestricted evaluator
support. General callbacks and first-class function values are outside Native
1.0. Consult the capability map before adopting an interface outside a lesson.

The examples use the eight library sources embedded in the current compiler
bundle. Native projects register them by `@openc/` paths, so the repository's
`standard_library` folder is not a runtime dependency. A declared library API
and a qualified execution path are different facts.

## 2. Run a complete first program

Use the [hello project](sh29_examples/hello/README.md). From a PowerShell prompt
in `docs/sh29_examples/hello`:

```powershell
openc build --project=openc.project.json --output=hello.exe
./hello.exe
$LASTEXITCODE
```

If the compiler is not on `PATH`, replace `openc` with, for example,
`& 'C:\tools\openc.exe'`. Successful compilation creates `hello.exe`; successful
execution prints `Hello, 世界🙂!` and exits 0. Keep compiler diagnostics separate
from program output: a missing executable after a failed build is not a program
runtime failure.

Open `main.p` beside its project. `import system.io;` brings in a logical module.
`i32 main()` is the native entry point and returns the program's exit code.
`io.println` writes text and a newline. Source and redirected text output are
UTF-8; a terminal's font can still affect appearance.

Use this complete file as a starting point instead of copying a fragment that
depends on an unstated function, module registration, or entry point. The
[example manifest](sh29_examples/manifest.json) records its exact expected
stdout, stderr and exit code.

## 3. Turn input mistakes into an explicit result

Build the [arguments project](sh29_examples/arguments/README.md) to `greet.exe`:

```powershell
./greet.exe 'Ada 世界🙂'
./greet.exe
$LASTEXITCODE
```

The first run succeeds; the second prints usage and returns 2. Inspect
`$LASTEXITCODE` immediately, before another native command changes it. Spaces
inside the quoted name stay in one argument. `process.argument_count()` excludes
the executable name, so `process.argument(0)` is the first user argument.
The program checks the count before accessing it.

When using `openc run`, put program arguments after `--`. Build options belong
before it. With a built executable, pass arguments directly. Do not copy the
compiler's separator into an executable command unless your own program
expects that literal argument.

The sample uses a distinct nonzero code for a usage mistake. Later examples
distinguish a missing input from an unwritable output. An expected failure case
in the test manifest proves the error path; it does not mean that the failed
operation succeeded.

## 4. Learn what a text index means

Run the [Unicode project](sh29_examples/unicode/README.md). `世界🙂` has three
Unicode scalars and ten UTF-8 bytes. `é` in the canonical source is U+0065 plus
U+0301: two scalars, three bytes, often displayed as one accented glyph.
`text.length` counts scalars; `text.byte_length` counts bytes. Neither is a
general grapheme count or a screen-column measurement. The sample does not
silently normalize text.

`text.scalar_at(value, index, out scalar)` returns a `status`. Read the output
only after `result.ok` is true. The sample deliberately requests index 3 from
a three-scalar value, handles the failed status and never reads the unavailable
`scalar`. A failure is an ordinary branch to handle, rather than a default
output value to guess.

Use the [status/out rules](../standard/core/OpenC_Core_Current.md#12-optional-values-status-and-recoverable-failure)
when designing your own recoverable operations. Declaring a variable for an
`out` does not mean every attempted call initializes it.

## 5. Build the report project from end to end

Open [report/main.p](sh29_examples/report/main.p),
[report/summary.p](sh29_examples/report/summary.p) and their
[project manifest](sh29_examples/report/openc.project.json).
From that example directory:

```powershell
openc build --project=openc.project.json --output=report.exe
./report.exe input.txt report.txt
Get-Content -Encoding utf8 report.txt
```

Expected program stdout:

```text
Report written
lines=3
scalars=9
bytes=16
```

The report contains `OpenC UTF-8 report`, LF, then the input text unchanged.
The bundled input is `Tea`, `世界`, and `🙂` on three LF-terminated lines.
Counts include line separators. An empty input has zero lines; a nonempty
unterminated final line still counts. CRLF contributes one line separator but
two scalars and two bytes.

`main.p` handles arguments, reading, writing and user messages. `summary.p`
exports a `Counts` struct and `analyze` function from logical module
`lesson.summary`. The caller writes `summary.analyze`. The module name comes
from the project mapping, not from an inferred package hierarchy. A source may
be in a different filename without changing that logical identity if the
project is updated consistently.

`analyze` uses explicitly typed counters, a `while` loop and a checked scalar
lookup. It produces `Counts` only after the traversal succeeds. Keeping this
calculation separate from filesystem effects lets you reason about its line
policy without opening files. Export only the declarations that callers need.

The writer opens the output, registers a scope close, writes the header and
body through separate `file.write_all` calls, and flushes before success.
This uses declared file operations without assuming a string-concatenation or
formatting API. Each status is checked before the next operation.

Now exercise real failure paths:

```powershell
./report.exe missing.txt unused.txt
$LASTEXITCODE
./report.exe input.txt missing-directory/report.txt
$LASTEXITCODE
./report.exe input.txt input.txt
$LASTEXITCODE
```

The results are 3 (read failure), 5 (write failure), and 6 (same-spelling path
guard). The missing-input case must not create output. The writer does not
create directories. Use a disposable working directory: the output is replaced,
not appended or transactionally committed. The same-path check compares argument
text; it does not identify aliases, hard links or differently spelled paths to
the same file. Choose a dedicated new output path and keep valuable input safe.

The manifest also checks empty and unterminated inputs, not just the happy
path. For a useful extension, define a different line policy, update the
analysis module, then add a small fixture and its exact expected counts. Keep
the I/O policy unchanged while testing that calculation.

## 6. Make cleanup follow ownership

Read and run the [cleanup project](sh29_examples/cleanup/README.md). It opens
a file resource and only then registers `scope file.close(output)`. The scope
action runs on the function's normal return and on its intentional early
cancellation return. Failed open does not register cleanup for an unavailable
resource.

The caller proves recovery by reopening the path after cancellation and writing
an exact known result. The success path writes and flushes normally. An invalid
mode returns before opening a file; an unavailable parent directory returns a
write failure. These are separate lessons from the report's arithmetic.

Treat the resource as owned. Do not add a competing manual close after handing
it to a scope action. Keep borrowed data within the owner's lifetime. `scope`
releases resources; it does not roll back file creation, truncation or bytes
already written. A transactional save would require a separately designed
temporary-file and commit policy.

## 7. Use scripts and eval for their intended jobs

Run [script/task.p](sh29_examples/script/task.p):

```powershell
openc script script/task.p -- 'from 世界🙂'
openc eval '6 * 7'
```

These commands assume your current directory is `docs/sh29_examples`.
The script prints a Unicode banner, calls a declared `twice` function and uses
the guarded argument API. The expression prints `42`. Neither command produces
a standalone executable. Each invocation begins fresh. `openc repl` instead
retains successful earlier cells; see the workbench guide for reset behavior
after a runtime fault.

The [eval fixture](sh29_examples/eval/expression.p) is stored as a `.p` resource
for extraction and testing. `eval` takes the contents as an expression argument,
not its filename. Top-level script statements are not an alternate spelling
of a native entry point: move them into `i32 main()` when building a native
application and decide how to map failures to program exit codes.

The local graphical workbench preview also runs short editor snippets and
automatically saves an unnamed document to a unique scratch path. That preview
convenience has its own bounds and does not change Core source rules. Use the
[workbench guide](WORKBENCH.md) for Run, projects, scratch persistence and the
published-versus-preview boundary.

## 8. Cross a small Windows boundary carefully

The [window script](sh29_examples/window/README.md) creates a real hidden native
window, changes its Unicode title, checks it, destroys it and verifies that the
handle is no longer valid. Its default mode needs no user interaction. Optional
`--show` displays the small window without activation for at most 1.2 seconds
while processing messages. It exits normally rather than relying on a test
harness to kill it.

This is explicitly a script-mode scalar/pointer FFI example. Current evaluator
FFI availability does not imply native-linker support for arbitrary Win32
externals. The native starter window template uses the separate public
`windows.window.message_box` wrapper; it is interactive and is not used as an
unattended example here.

The script uses the predefined Windows class, avoiding a custom callback.
Its raw declarations match the used Windows x64 signatures. Owned UTF-16
resources stay alive during calls; the message buffer and HWND are scoped.
The `unsafe` regions mark pointer and foreign-contract obligations explicitly.
A printed nonzero `window_result` is a failed example even when the script
command exits 0. See the example's API documentation links before modifying
the declarations or record storage.

## 9. Keep an example reproducible

[manifest.json](sh29_examples/manifest.json) lists all eight examples and their
20 cases. Each case declares arguments, exact stdout/stderr, exit code,
fixtures, output files and files that must remain absent. Runs use fresh
working directories, Unicode paths where relevant, hidden console processes,
and bounded timeouts. Compare bytes as well as messages: a program that prints
success but writes the wrong report has failed.

The canonical `.p` files are the maintained code. Documentation refers to them
and their projects rather than maintaining a second implementation in fenced
snippets. Embedded extraction must retain every declared source, project and
fixture; opening a multi-module example requires the whole exported project.

Development execution against the existing local preview is useful evidence,
but it does not establish that a later compiler has passed. Qualification must
rerun these same cases against the final copied compiler and compare extracted
source identities. Publication status belongs to release records. The
[beginner-guide status](BEGINNER_GUIDE_STATUS.md) separates this completed
learning material from the larger SH-29 reference and delivery gates.
