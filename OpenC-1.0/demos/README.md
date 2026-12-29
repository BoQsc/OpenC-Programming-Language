# OpenC Demo Programs

A collection of demo programs showcasing various features of the OpenC programming language.

## Demos

| Demo | Topic |
|------|-------|
| [hello](hello/) | Basic Hosted I/O — a classic "Hello, World!" |
| [calculator](calculator/) | Arithmetic operators — `+`, `-`, `*`, `/`, `%` |
| [types](types/) | Structs, enums, switch, nested types |
| [strings](strings/) | String and value printing with `io.print`/`io.println` |
| [ownership](ownership/) | Resources, `own`, `scope`, cleanup, `status`/`out` |
| [unsafe](unsafe/) | `storage`, `construct`/`destroy`, raw pointers, `unsafe` blocks |

## Building and running

Use the verified self-contained compiler to check and execute all six demos
with the original exact output contracts:

```
openc.exe tool demos . build-output/demo-check
```

Check or run one demo directly with the public native compiler:

```
openc.exe check --project=demos/hello/openc.project.json
openc.exe run --project=demos/hello/openc.project.json
```

`tool demos` runs both `openc check` and `openc run` for every demo, records
bounded measurements and compares exact output and exit codes. The output
directory must be fresh. Add `--check-only` to run the six check commands
without executing programs. No foreign interpreter or extracted tool is used.
The old Python/PowerShell/batch launchers are preserved historical interfaces,
not the maintained entry points.

## Structure

Each demo contains:
- `main.p` — the source file
- `openc.project.json` — project configuration
- `EXPECTED.md` — expected console output and exit code
