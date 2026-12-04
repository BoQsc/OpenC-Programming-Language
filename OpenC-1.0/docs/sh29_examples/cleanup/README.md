# Scope cleanup on success and early return

Build the project to `cleanup.exe`. Use a disposable working directory:

```powershell
./cleanup.exe result.txt commit
./cleanup.exe result.txt cancel
./cleanup.exe missing-directory/result.txt commit
```

`write_checked` registers `scope file.close(output)` only after a successful
open. It runs when returning normally, when returning a write failure, and when
returning the intentional cancellation status 7. After cancellation the caller
reopens the same path and writes `Recovered after cancellation` plus LF. The
manifest checks that exact file and the success message, not merely exit 0.

The missing-directory case exits 3 and creates no file. An unknown mode exits 2
before opening anything. Never use an existing valuable file: opening with
`truncate=true` already replaces its contents, including on the cancellation
path. Scope cleanup releases a handle; it does not roll back external effects.
Do not add another close after transferring the resource to its scope action.
