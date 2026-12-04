# Hello: a complete native program

Read `main.p`: it imports `system.io`, defines the native entry `i32 main()`,
prints a UTF-8 greeting and returns success.

From this directory:

```powershell
openc build --project=openc.project.json --output=hello.exe
./hello.exe
```

Expected output: `Hello, 世界🙂!` followed by LF; exit 0. The resulting executable
runs without the compiler. A terminal font may render a scalar poorly even when
redirected UTF-8 bytes are correct. See [Unicode](../unicode/README.md) next.
