# Ask the user for input

Open **Reference (F1)**, find **`example.input`**, and choose **Open example**.
Press **Run (F5)**, click inside the **Program** terminal, type your name, and
press **Enter**. The greeting appears there; after the program exits, OpenC
returns to **Output** with the retained result. Typing in the source editor or
the REPL field does not send input to the running program. **Stop (F8)** cancels
the program if you do not want to answer.

For example, enter `Ada 世界🙂`:

```text
What is your name? Ada 世界🙂
Hello, Ada 世界🙂!
```

The terminal echoes the characters you type; redirected input is not echoed.
An empty answer greets `stranger`. A redirected EOF before any characters
prints `No input received.`; a final line without a newline is accepted.

From a terminal, run `openc script task.p`. This is a Windows x64 **script**,
not a native `main` program: the bundled scalar FFI resolves the Windows calls.
The standard `system.io` module currently provides output, not `io.read_line`.
Script `io.print` output is collected until execution finishes, so the local
`write_prompt` helper writes directly to standard output before waiting.
The example's local `read_line` helper reads one line, accepts at most 1,024
UTF-8 bytes, and reports unavailable, invalid, or oversized input without using
an uninitialized name. Console input uses UTF-16 and converts to UTF-8; redirected
input must already be UTF-8. Console code pages are not changed. Buffers are
released with `scope` cleanup. The supplied stdin handle is borrowed, not closed.

The script reports input problems in its output and finishes normally; it does
not advertise native executable generation or a new standard-library API.
