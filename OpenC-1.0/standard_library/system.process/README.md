# `system.process`

Provides arguments, process location queries, and synchronous child execution.

[OpenC source](source/process.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public functions (6)

Signatures below are the current source `export` declarations. Import with
`import system.process;` and call through `process.…`.

| Signature | Behavior |
| --- | --- |
| `export usize argument_count()` | Number of available user arguments. |
| `export text argument(usize index)` | Borrow an indexed argument; checked failure if out of bounds. |
| `export text current_directory()` | Query the process working directory as text. |
| `export text executable_directory()` | Query the directory containing the running executable. |
| `export text executable_path()` | Query the full path of the running executable. |
| `export status run(text command, out i32 exit_code, out text output)` | Launch and wait; publish exit code and captured output on success. |

## Contracts and boundaries

The Hosted minimum consists of `argument_count`, `argument`, and
`current_directory`. The executable location queries and `run` are additional
current source exports.

The current Windows provider counts arguments **after the executable name**;
`argument(0)` is the first supplied argument. Check the index against
`argument_count`: out-of-range access is a checked failure, not a returned
status or an empty-string sentinel. Arguments are immutable provider-lifetime
text. Directory/path queries return provider-managed immutable text, not
resource handles. The working directory and executable directory need not be
the same. These exports do not change the working directory.

`run` waits for a child and returns its exit code and captured output after a
successful status. A nonzero child exit code is distinct from failure to
launch or supervise the child: check `.ok`, then inspect `exit_code`. Do not
read either `out` value on failure.

The current native Windows provider takes a Windows command line, starts the
process without an implicit command shell, and combines stdout and stderr in
`output`. Quote executable paths and arguments according to the child process's
Windows argument rules; shell operators are not interpreted automatically.
It applies bounded supervision (currently a five-minute default timeout, 4 MiB
captured-output limit, 256 MiB Job memory limit, and 64 MiB working-set ceiling).
Those provider limits can cause a failed status. Private compiler variants with
extra limit/measurement parameters are not public `run` overloads.

This page describes the checked-in API and its contracts; it is not an
execution-verification claim for every call or provider.

<!-- SH29-HOSTED-CONTRACTS -->

## Direct API lookup

Examples below are **illustrative fragments**, not independent execution
qualification. Place one fragment inside `i32 main()` with imports for every
module it uses, then return `0`. Names such as `input`, `output`, `bytes`, `a`
and `b` denote live values acquired as described by the fragment. Pointer
operations require an `unsafe` block or function. Complete resource/error
recipes are in the [library index](../README.md#recipes).

<a id="system.process.argument-count"></a>

## `system.process.argument-count`

```c
export usize argument_count();
```

### Parameters

No parameters. Queries the current provider argument list.

### Results and failures

Returns the number of supplied arguments after the executable name in the current Windows provider; zero is valid. No status. Use it to prove an index before calling argument.

### Ownership and encoding

No owner is transferred. Count is a quantity of arguments, not command-line bytes or Unicode characters.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable.

### Example

```c
if process.argument_count() == 0 {
    io.error("Expected an input path\n"); return 1;
}
io.println(process.argument(0));
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.process.argument"></a>

## `system.process.argument`

```c
export text argument(usize index);
```

### Parameters

`index`: zero-based argument index, strictly less than argument_count().

### Results and failures

Returns the requested argument; index zero is the first user argument. Empty arguments are valid text values. Out-of-range access is a checked failure, not a failed status or empty-string sentinel.

### Ownership and encoding

Native arguments are immutable provider-lifetime text; evaluator copies live with the session. Do not mutate/free them. Windows arguments are decoded from Unicode; invocation quoting has already been processed.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable.

### Example

```c
usize count = process.argument_count();
if count < 1 { return 1; }
text first = process.argument(0);
io.println(first);
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.process.current-directory"></a>

## `system.process.current-directory`

```c
export text current_directory();
```

### Parameters

No parameters. Queries process working-directory state.

### Results and failures

Returns the working directory as text; it may differ from executable_directory. No status result for lookup errors; provider failure follows its runtime failure path. This operation does not change the working directory.

### Ownership and encoding

Provider-managed immutable UTF-8 text, not a directory handle or Bytes owner. Relative file paths use this directory context.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable.

### Example

```c
io.print("Working directory: ");
io.println(process.current_directory());
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.process.executable-directory"></a>

## `system.process.executable-directory`

```c
export text executable_directory();
```

### Parameters

No parameters. Queries the running executable location.

### Results and failures

Returns the containing directory without the executable filename. Does not test sibling-file existence. No returned status; lookup/conversion/allocation errors may be checked failures.

### Ownership and encoding

Provider-managed immutable UTF-8 text, not an owned directory handle. In evaluator modes this is the OpenC host executable directory, not the script source directory.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable.

### Example

```c
io.print("Executable directory: ");
io.println(process.executable_directory());
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.process.executable-path"></a>

## `system.process.executable-path`

```c
export text executable_path();
```

### Parameters

No parameters. Queries the running executable location.

### Results and failures

Returns its full path including filename. It is not necessarily the invocation spelling or a canonical symlink-free identity. Provider errors are runtime failures; there is no status result.

### Ownership and encoding

Provider-managed immutable UTF-8 text. A text copy is not a file owner. In evaluator modes this identifies the OpenC host executable, not the script source file.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable.

### Example

```c
io.print("Executable: ");
io.println(process.executable_path());
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.process.run"></a>

## `system.process.run`

```c
export status run(text command, out i32 exit_code, out text output);
```

### Parameters

`command`: Windows command line including executable and quoted arguments. `exit_code`: uninitialized i32 output for child termination status. `output`: uninitialized text output for combined captured stdout/stderr.

### Results and failures

Success means launch and supervision completed, not that child exit_code is zero. Startup, I/O or supervision limits can fail. The native provider defaults to five minutes, 4 MiB output, 256 MiB Job memory and a 64 MiB working-set ceiling. It terminates the supervised Job when supervision ends.

### Ownership and encoding

Borrows command; successful captured output is provider-managed text. No process handle escapes. No implicit shell or argument escaping. Captured bytes are not a locale-decoding service: choose a UTF-8-emitting child before treating its output as Unicode text.

### Target and execution modes

Current implementation: Windows x64 Hosted. Native programs query their own process. Evaluated scripts receive script arguments after `--`; location queries identify the hosting OpenC process, not a separately compiled script executable. Script/REPL calls perform real external execution, not a simulation, and still use the host supervision limits.

### Example

```c
i32 exit_code; text output;
status ran = process.run("\"C:/tools/worker.exe\" \"argument with spaces\"", out exit_code, out output);
if !ran.ok { io.error("Launch or supervision failed\n"); return 1; }
io.print(output);
if exit_code != 0 { io.error("Child reported failure\n"); return 2; }
```

[Module source](source/process.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)
