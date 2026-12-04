# Arguments and a useful usage failure

Build `openc.project.json` to `greet.exe`, then run:

```powershell
./greet.exe 'Ada 世界🙂'
./greet.exe
```

The first prints `Hello, Ada 世界🙂!` and exits 0. The second prints
`usage: greet NAME` and exits 2. Two arguments also produce usage. Observe
`$LASTEXITCODE` immediately after each command.

`process.argument_count()` counts program arguments, excluding the executable
name. Check the count before `process.argument(0)`. Quoting in PowerShell keeps
the name as one argument; quotes themselves are not part of that name. With
`openc run --project=openc.project.json -- 'Ada 世界🙂'`, the separator belongs
to the compiler command and the remaining argument goes to the program.
