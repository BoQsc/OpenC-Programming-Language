# `system.io`

Reads bounded lines or redirected byte chunks and writes text, numbers and bytes.

[OpenC source](source/io.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public functions (19)

Signatures below are the current source `export` declarations. Import with
`import system.io;` and call through `io.…`.

| Signature | Behavior |
| --- | --- |
| `export void print(text value)` | Write to stdout without a line ending. |
| `export void println(text value)` | Write text to stdout, then a line ending. |
| `export void print(i8 value)` | Write to stdout without a line ending. |
| `export void print(i16 value)` | Write to stdout without a line ending. |
| `export void print(i32 value)` | Write to stdout without a line ending. |
| `export void print(i64 value)` | Write to stdout without a line ending. |
| `export void print(u8 value)` | Write to stdout without a line ending. |
| `export void print(u16 value)` | Write to stdout without a line ending. |
| `export void print(u32 value)` | Write to stdout without a line ending. |
| `export void print(u64 value)` | Write to stdout without a line ending. |
| `export void print(isize value)` | Write to stdout without a line ending. |
| `export void print(usize value)` | Write to stdout without a line ending. |
| `export void print(bool value)` | Write to stdout without a line ending. |
| `export void error(text value)` | Write text to stderr without a line ending. |
| `export void print(f32 value)` | Display a floating-point number. |
| `export void print(f64 value)` | Display a floating-point number. |
| `export status read_line(out text value)` | Read a bounded UTF-8/console line. |
| `export status read_chunk(ref memory.Bytes buffer, out usize count)` | Read redirected bytes. |
| `export status write_chunk(ref const memory.Bytes buffer, usize count, bool diagnostic)` | Write redirected bytes. |

## Contracts and boundaries

`print(text)` emits UTF-8 bytes without a newline. Integer overloads use
canonical decimal formatting; booleans print `true` or `false`. `println` has
only a `text` overload and appends the provider's console line ending. `error`
does not append a newline.

These functions borrow their arguments and return no status. Output order is
preserved within a thread. Provider failures follow the Hosted failure contract;
they are not reported as a successful `status` result. Floating-point display
is not a shortest-round-trip serialization contract. There is no format-string
API or primitive `println` overload. The input/chunk APIs return checked status
and have the explicit limits documented below.

This page describes the checked-in API and its contracts; it is not an
execution-verification claim for every call or provider.

<!-- SH29-HOSTED-CONTRACTS -->

## Direct API lookup

Examples below are **illustrative fragments**, not independent execution
qualification. Place one fragment inside `i32 main()` with imports for every
module it uses, then return `0`. Names such as `input`, `output`, `bytes`, `a`
and `b` denote live values acquired as described by the fragment. Pointer
operations require an `unsafe` block or function. Complete resource/error
recipes are in the [library index](../README.md#recipes).

<a id="system.io.print-text"></a>

## `system.io.print-text`

```c
export void print(text value);
```

### Parameters

`value`: immutable UTF-8 text.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Text is length-delimited UTF-8, not a NUL-terminated C string; no normalization is requested.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print("Hello, 世界"); // Hello, 世界, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-i8"></a>

## `system.io.print-i8`

```c
export void print(i8 value);
```

### Parameters

`value`: a signed 8-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(i8, -7)); // -7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-i16"></a>

## `system.io.print-i16`

```c
export void print(i16 value);
```

### Parameters

`value`: a signed 16-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(i16, -7)); // -7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-i32"></a>

## `system.io.print-i32`

```c
export void print(i32 value);
```

### Parameters

`value`: a signed 32-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(i32, -7)); // -7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-i64"></a>

## `system.io.print-i64`

```c
export void print(i64 value);
```

### Parameters

`value`: a signed 64-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(i64, -7)); // -7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-u8"></a>

## `system.io.print-u8`

```c
export void print(u8 value);
```

### Parameters

`value`: a unsigned 8-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(u8, 7)); // 7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-u16"></a>

## `system.io.print-u16`

```c
export void print(u16 value);
```

### Parameters

`value`: a unsigned 16-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(u16, 7)); // 7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-u32"></a>

## `system.io.print-u32`

```c
export void print(u32 value);
```

### Parameters

`value`: a unsigned 32-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(u32, 7)); // 7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-u64"></a>

## `system.io.print-u64`

```c
export void print(u64 value);
```

### Parameters

`value`: a unsigned 64-bit integer on Windows x64, printed as a decimal number rather than a character code.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(u64, 7)); // 7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-isize"></a>

## `system.io.print-isize`

```c
export void print(isize value);
```

### Parameters

`value`: a signed 64-bit integer on Windows x64, printed as a decimal number rather than a character code. Its width is target-dependent outside this target.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(isize, -7)); // -7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-usize"></a>

## `system.io.print-usize`

```c
export void print(usize value);
```

### Parameters

`value`: a unsigned 64-bit integer on Windows x64, printed as a decimal number rather than a character code. Its width is target-dependent outside this target.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(cast(usize, 7)); // 7, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.print-bool"></a>

## `system.io.print-bool`

```c
export void print(bool value);
```

### Parameters

`value`: boolean to format as lowercase `true` or `false`.

### Results and failures

Returns void after writing to stdout. Adds no newline, separator, BOM or terminator. There is no failure status to inspect: provider output failure follows the Hosted failure path. This is not a disk-flush guarantee.

### Ownership and encoding

Borrows the value during the call; no resource owner is created. Formatting emits ASCII digits/sign or boolean letters without locale grouping or floating-point formatting.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.print(true); // true, no newline
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.println"></a>

## `system.io.println`

```c
export void println(text value);
```

### Parameters

`value`: immutable UTF-8 text to write before the line ending.

### Results and failures

Returns void after stdout output plus the target line ending; current native/evaluator code appends LF. Provider output failure is not a returned status. There is no primitive println overload in this source.

### Ownership and encoding

Borrows text only; creates no resource. Empty text writes just a line ending. Existing newlines in value are retained rather than replaced.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.println("Hello, 世界");
io.println(""); // a blank line
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.io.error"></a>

## `system.io.error`

```c
export void error(text value);
```

### Parameters

`value`: immutable UTF-8 diagnostic text.

### Results and failures

Returns void after writing to stderr without a newline. Provider failure follows its runtime failure path, not a fallible status result. Writing a diagnostic does not change the process exit code.

### Ownership and encoding

Borrows text only. The evaluator captures diagnostics separately from ordinary output; no stream/file owner is transferred.

### Target and execution modes

Windows x64 Hosted native output goes to process streams; script/eval/REPL output is captured by the session/workbench and is bounded. Ordering within a thread is preserved; these calls do not establish cross-thread ordering.

### Example

```c
io.error("Could not read the input\n");
return 1; // application chooses failure exit status
```

[Module source](source/io.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<!-- SH37-CONTRACTS -->

## SH-37 public APIs

Generated from `docs/sh37/library_contracts.json`. These contracts describe
source behavior; execution qualification is recorded separately.

<a id="system.io.read-line"></a>

## `system.io.read-line`

```openc
export status read_line(out text value);
```

### Parameters

`value` is an uninitialized output for one line from standard input.

### Results and failures

Status 0 publishes the line; 1 means EOF before any input; 2 means the 64 KiB UTF-8/65,536 UTF-16-unit limit was exceeded; 3 means I/O or invalid encoding. Empty lines succeed. A final unterminated line succeeds. A failure can consume input and does not publish an output. After an overlong line, the stream may be positioned inside that line.

### Ownership and encoding

The operation borrows standard input without closing it. The returned immutable text follows the Hosted text lifetime. Windows consoles are read as UTF-16 and converted strictly to UTF-8; files and pipes must contain UTF-8. LF and one preceding CR are removed; other CR bytes are preserved.

### Target and execution modes

Windows x64 native and script modes perform real blocking input on their inherited stream. Script resource and instruction limits still apply. Use read_chunk for efficient bulk pipelines; read_line intentionally does not read ahead and cannot discard a following line.

### Example

```openc
text line; status read = io.read_line(out line);
if read.ok { io.println(line); }
```

<a id="system.io.read-chunk"></a>

## `system.io.read-chunk`

```openc
export status read_chunk(ref memory.Bytes buffer, out usize received);
```

### Parameters

`buffer` is a live owned byte buffer of length 1 through 1,048,576. `received` is an uninitialized count output.

### Results and failures

Status 0 publishes a count, including zero at EOF. Status 2 rejects buffer size; 3 reports I/O failure; 4 rejects console input. Only the received prefix is initialized by this call; a short read is not necessarily EOF.

### Ownership and encoding

Borrows the buffer and standard input; closes neither. Data is raw bytes without decoding or line conversion. UTF-8 sequences may cross chunk boundaries. Console users should choose read_line.

### Target and execution modes

Windows x64 native and script execution use inherited input. Reads block until data or EOF. Buffer and session limits apply independently.

### Example

```openc
usize received; status read = io.read_chunk(buffer, out received);
if read.ok { io.print(received); }
```

<a id="system.io.write-chunk"></a>

## `system.io.write-chunk`

```openc
export status write_chunk(ref const memory.Bytes buffer, usize count, bool diagnostic);
```

### Parameters

`buffer` is a live byte owner. `count` is the prefix length, at most buffer.length and 1,048,576. `diagnostic` selects stderr instead of stdout.

### Results and failures

Status 0 means the prefix was written, including handling short writes. Status 2 rejects bounds, 3 reports I/O failure, and 4 rejects a console destination. Failure may leave a partially written prefix; it is not transactional or a disk-flush guarantee.

### Ownership and encoding

Borrows buffer and process stream handles without closing either. Bytes are unchanged, with no newline or encoding conversion. Use print/println for console text.

### Target and execution modes

Windows x64 native and script modes write directly to inherited redirected streams. No shell is created. Output ordering follows call order; evaluator capture and supervision can impose additional limits.

### Example

```openc
status written = io.write_chunk(buffer, received, false);
if !written.ok { io.error("Write failed\n"); }
```

<a id="system.io.print-f64"></a>

## `system.io.print-f64`

```openc
export void print(f64 value);
```

### Parameters

`value` is a binary64 number to display without a newline.

### Results and failures

Uses text.format_f64 display spelling, including nan/inf. This overload returns no status. A formatting allocation failure writes a diagnostic instead of publishing a numeric value; stream failure follows the Hosted output contract.

### Ownership and encoding

Borrows its numeric argument. Output is locale-independent UTF-8/ASCII with no separator. Formatting is display-oriented, not a correctly rounded shortest round-trip serialization guarantee.

### Target and execution modes

Windows x64 native and script modes use the same source wrapper and public formatter. Captured evaluator output remains bounded.

### Example

```openc
io.print(1.25); // 1.25
```

<a id="system.io.print-f32"></a>

## `system.io.print-f32`

```openc
export void print(f32 value);
```

### Parameters

`value` is a binary32 number to display without a newline.

### Results and failures

Widening to f64 preserves the binary32 value and uses the f64 display operation. Formatting failure is reported on stderr; output failure follows the Hosted output contract.

### Ownership and encoding

The numeric value is borrowed. Output is locale-independent ASCII without a newline; it does not promise shortest round-trip spelling.

### Target and execution modes

Windows x64 native and script paths share the source implementation. Script output limits remain applicable.

### Example

```openc
io.print(cast(f32, 1.25));
```
