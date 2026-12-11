# SH-38 interactive input and files

[Full reference](../../docs/REFERENCE.md) ·
[Scripting contract](../../standard_library/system.script/README.md)

The maintained program uses friendly typed prelude bindings: `input`, `write`,
`append`, `read`, `println`, arguments and ordinary OpenC declarations. No private
FFI, shell process or GUI is involved. It prompts for a name, explicitly replaces
the requested UTF-8 destination with a greeting, appends a second line, reads it
back, and reports its UTF-8 byte count. Existing destinations are replaced by
design; do not supply a file you want to preserve.

Its source declares `main` for reuse by the acceptance harness. To run it as a
script, append `process.exit(main());` to a copy, then use:

```powershell
openc script task.p -- greeting.txt
openc build --script task.p --output=input-file.exe
```

The native executable must receive the same destination argument. Native script
builds require explicit shell waiting as described in the CLI reference. There
is no automatic execution while compiling. An EOF, invalid input or write
failure is a script failure, not a successful empty greeting. Wrong arguments
produce exit 2. Successful output starts with the prompt and reports byte count;
the file contains `Hello, NAME!\nSaved by OpenC.\n` without a BOM.

The same source and independent expected bytes are used in
[`verify_sh38_programs.py`](../../compiler/selfhost/verify_sh38_programs.py).
