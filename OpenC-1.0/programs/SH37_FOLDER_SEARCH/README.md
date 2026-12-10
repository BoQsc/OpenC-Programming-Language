# Recursive folder search

Search UTF-8 file contents recursively and print matching paths. Empty files are accepted. Invalid UTF-8, unavailable entries and bounded size/depth failures are explicit errors. Enumeration order is unspecified. Reparse points are skipped to avoid cycles.

## Build and run

Build with `openc build --project=openc.project.json --output=program.exe --no-cache`.
The project uses the compiler's embedded libraries, not a neighboring SDK.
When invoking the GUI-subsystem OpenC EXE from an interactive shell, wait for the
process (for example `start /wait openc.exe ...` in CMD). Generated programs use
the console subsystem and ordinary synchronous console invocation.

```text
folder-search.exe data needle
```

0 completed (including no matches); 2 usage; 3 filesystem/encoding failure; 4 file size above 8 MiB or depth above 32. Results observed before a later error may already be printed.

For CLI-script execution, append `process.exit(main());` to an isolated copy of
`main.p`, then use `openc script COPY.p -- ARGUMENTS`. Do not add a second main.
The shared acceptance harness supplies this adapter and tests both modes.

## Verification

`compiler/selfhost/verify_sh37_programs.py` builds all three maintained programs
and a public-library child fixture on one supplied compiler. It verifies exact
output/exit/side effects for success and failure cases. Only the complete
[SH-37 matrix](../../docs/SH37_QUALIFICATION.md) qualifies the milestone.
