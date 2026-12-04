# One expression

```powershell
openc eval '6 * 7'
```

Expected stdout is `42` plus LF, exit 0. `expression.p` stores the same canonical
expression for documentation extraction and automated checks. `eval` accepts
an expression argument, not a filename: the runner reads this file and passes
its contents as one argument. To execute a statement file, use `script` instead.
To distribute an executable, use a native project.
