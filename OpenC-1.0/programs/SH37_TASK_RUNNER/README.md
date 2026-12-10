# Supervised task runner

Run an explicit executable with a working directory, timeout and up to four arguments. The public process.execute API supports up to 64 arguments. No implicit shell is used. A Windows Job limits child-tree private memory to 256 MiB and terminates descendants on completion/failure. Stdout and stderr are separately captured up to 1 MiB each.

## Build and run

Build with `openc build --project=openc.project.json --output=program.exe --no-cache`.
The project uses the compiler's embedded libraries, not a neighboring SDK.
When invoking the GUI-subsystem OpenC EXE from an interactive shell, wait for the
process (for example `start /wait openc.exe ...` in CMD). Generated programs use
the console subsystem and ordinary synchronous console invocation.

```text
task-runner.exe 5000 . child.exe "two words"
```

On completed supervision, returns the child's exit code. Wrapper failures: 2 usage; 3 launch/I/O; 4 timeout; 5 output limit. Captured bytes are forwarded only on success. A child may independently choose the same numeric exit code.

For CLI-script execution, append `process.exit(main());` to an isolated copy of
`main.p`, then use `openc script COPY.p -- ARGUMENTS`. Do not add a second main.
The shared acceptance harness supplies this adapter and tests both modes.

## Verification

`compiler/selfhost/verify_sh37_programs.py` builds all three maintained programs
and a public-library child fixture on one supplied compiler. It verifies exact
output/exit/side effects for success and failure cases. Only the complete
[SH-37 matrix](../../docs/SH37_QUALIFICATION.md) qualifies the milestone.
