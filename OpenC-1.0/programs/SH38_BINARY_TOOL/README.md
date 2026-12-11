# SH-38 binary metadata and supervised launcher

```powershell
openc build --project=programs/SH38_BINARY_TOOL/openc.project.json --output=binary-tool.exe
.\binary-tool.exe inspect sample.exe
.\binary-tool.exe inspect sample.obj
.\binary-tool.exe run trusted-program.exe "one argument"
```

Explicitly wait for compiler completion when using a GUI-subsystem OpenC from
an interactive shell. The inspector reports AMD64 PE32+/ordinary COFF format,
machine, section names and raw lengths, imported libraries and export-slot
count. It is not a disassembler or proof that a binary is safe to run.

`run` is separate and explicit; it launches an executable path with exactly one
structured argument, not shell text or in-process machine code. Only run code
you trust. Existing `process.execute` supervises it with a five-second deadline,
1 MiB per output stream and the existing 256 MiB Job bound. Captured bytes are
forwarded to stdout/stderr. Child exit codes are preserved; operating-system
process isolation is not a security sandbox.

Exit codes: 2 usage, 3 unsupported/malformed/unreadable metadata, 4 execution or
forwarding failure, otherwise the child exit code for `run`. No executable memory
is allocated. All owners are discharged through scope cleanup.

The maintained source is shared by native and CLI-script acceptance. The verifier
appends `process.exit(main());` only for script entry, not a separate program.

[Binary API](../../standard_library/system.binary/README.md) ·
[Native/script acceptance](../../compiler/selfhost/verify_sh38_binary.py)
