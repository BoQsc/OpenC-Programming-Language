# A script with a function and arguments

```powershell
openc script task.p -- 'from 世界🙂'
```

Expected output:

```text
Script 世界🙂
twice(21)=42
arguments=1
from 世界🙂
```

This file deliberately has top-level statements and no native `main`.
The declared function runs only when called. Run without arguments to exercise
the guarded branch; the output stops after `arguments=0`.

The script evaluator is bounded and returns no standalone executable. Each
command is a fresh evaluation; a REPL session instead retains earlier cells.
To make a native program, move the statements into `i32 main()`, return an
exit code, and build a project as in [arguments](../arguments/README.md).
