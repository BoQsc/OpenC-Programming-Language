# Practical OpenC scripting

Start with the [Full reference](../REFERENCE.md). For exact declarations and
ownership rules use the [SH-38 API reference](generated/API_REFERENCE.md), then
the linked library contracts. These are SH-38 development interfaces, not an
assertion that a released binary already supports every example.

## A small script

```c
text name = input("Your name: ");
write("greeting.txt", "Hello, ", name, "!\n");
println("Saved the greeting.");
```

Use `openc script greeting.p`. To build the same top-level source, use
`openc build --script greeting.p --output=greeting.exe` and explicitly wait for
the compiler when required by the shell. Compilation must not perform user I/O.
The working directory is the caller's, not the private compiler build directory.

`text("Count: ", count)` creates a stored text value. `print`/`println`/`write`/
`append` accept parts directly; commas still separate arguments, and no spaces
are inserted automatically. There is no text `+`, implicit number/string
coercion elsewhere, dynamic variable creation, or second language grammar.

Read the [script facade](../../standard_library/system.script/README.md) for
exact arity, conversion, 1 MiB text, 64 KiB input and failure-boundary limits.
Use checked `status`/`out` operations when the program needs to recover from
failure. Every acquired resource still needs one explicit consuming cleanup.

## Maintained complete programs

| Acceptance program | Purpose |
| --- | --- |
| [SH38_INPUT_FILE](../../programs/SH38_INPUT_FILE/README.md) | Input, text, file replacement/append/readback |
| [SH38_DATA_REPORT](../../programs/SH38_DATA_REPORT/README.md) | Directory metadata into owned JSON |
| [SH38_DOWNLOADER](../../programs/SH38_DOWNLOADER/README.md) | Explicit HTTP opt-in, HTTPS and safe publication |
| [SH38_TASK_PIPELINE](../../programs/SH38_TASK_PIPELINE/README.md) | Structured supervised child execution |
| [SH38_LIVE_DOCUMENT](../../programs/SH38_LIVE_DOCUMENT/README.md) | Revision-checked text edits and commit/save |
| [SH38_HTTP_SERVICE](../../programs/SH38_HTTP_SERVICE/README.md) | Bounded HTTP/1.1 event dispatch |
| [SH38_BINARY_TOOL](../../programs/SH38_BINARY_TOOL/README.md) | Inert metadata inspection and explicit launch |

Their authored expected behavior is not a component-pass substitute for the
complete matrix. The program verifier reports missing sources/ABIs as failures,
never skips them, and does not qualify every API merely because a sample ran.

## Choose the right layer

- `system.script` provides familiar short actions and primitive text conversion.
- `system.data` provides bounded builders, collections and revision-safe JSON.
- `system.numeric` provides finite binary64 round-trip conversion, not the display formatter.
- `system.utility` provides encodings, SHA-256, randomness and distinct clock types.
- `system.task` supplies bounded live child streams, cooperative polling and supervised pipelines.
- `system.document` provides headless text transactions, not Office/GUI automation.
- `system.http` and `system.net` have explicit blocking/event, ownership and protocol limits.
- `system.binary` inspects bounded metadata; it never promises disassembly or safe code execution.

Scripts and native programs share types, checking, ownership and operations.
Interactive execution retains state without replaying prior side effects;
watch/reload or document changes must not silently rerun downloads and processes.
