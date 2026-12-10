# Ask the user for input

Open **Reference (F1)**, find **`example.input`**, and choose **Open example**.
Press **Run (F5)**, click inside **Console**, type your name, and
press **Enter**. The greeting and completion message stay in that same Console.
Typing in the source editor or the optional Interactive Session field
does not send input to the running program. **Stop (F8)** cancels
the program if you do not want to answer.

For example, enter `Ada 世界🙂`:

```text
What is your name? Ada 世界🙂
Hello, Ada 世界🙂!
```

The terminal echoes the characters you type; redirected input is not echoed.
An empty answer greets `stranger`. A redirected EOF before any characters
prints `No input received.`; a final line without a newline is accepted.

From a terminal, run `openc script task.p`. The script uses public
`io.print` and `io.read_line`; it contains no FFI or private input helper.
CLI script output is written before reading, so the prompt is visible while
waiting. The same calls work inside a native `i32 main()` program.

The lesson accepts at most 1,024 UTF-8 bytes for a name. The library itself
accepts lines up to 64 KiB, trims LF and one preceding CR, and reports EOF,
invalid encoding, I/O errors and limits without publishing an invalid output.
Console input is UTF-16; redirected input must be UTF-8. No console code-page
change or stdin-handle ownership transfer is performed. See the
[public input contract](../../../standard_library/system.io/README.md#system.io.read-line).
