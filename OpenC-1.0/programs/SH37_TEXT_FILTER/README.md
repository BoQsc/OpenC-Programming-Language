# Streaming text filter

Copy redirected stdin to stdout without changing bytes. `--upper` changes ASCII a-z only; UTF-8 multibyte sequences and line endings are preserved. The reusable buffer is 64 KiB, so file size does not determine buffer size.

## Build and run

Build with `openc build --project=openc.project.json --output=program.exe --no-cache`.
The project uses the compiler's embedded libraries, not a neighboring SDK.
When invoking the GUI-subsystem OpenC EXE from an interactive shell, wait for the
process (for example `start /wait openc.exe ...` in CMD). Generated programs use
the console subsystem and ordinary synchronous console invocation.

```text
text-filter.exe --upper < input.txt > output.txt
```

0 success; 2 usage; 3 input/output failure. Raw chunk I/O requires redirected handles, not a console.

For CLI-script execution, append `process.exit(main());` to an isolated copy of
`main.p`, then use `openc script COPY.p -- ARGUMENTS`. Do not add a second main.
The shared acceptance harness supplies this adapter and tests both modes.

## Verification

`compiler/selfhost/verify_sh37_programs.py` builds all three maintained programs
and a public-library child fixture on one supplied compiler. It verifies exact
output/exit/side effects for success and failure cases. Only the complete
[SH-37 matrix](../../docs/SH37_QUALIFICATION.md) qualifies the milestone.
