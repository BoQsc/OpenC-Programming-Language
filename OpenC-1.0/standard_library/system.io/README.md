# `system.io`

Writes immutable text and primitive values to the standard output or diagnostic stream.

[OpenC source](source/io.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public functions (14)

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

## Contracts and boundaries

`print(text)` emits UTF-8 bytes without a newline. Integer overloads use
canonical decimal formatting; booleans print `true` or `false`. `println` has
only a `text` overload and appends the provider's console line ending. `error`
does not append a newline.

These functions borrow their arguments and return no status. Output order is
preserved within a thread. Provider failures follow the Hosted failure contract;
they are not reported as a successful `status` result. There are no exported
input, formatted-print, floating-point-print, or primitive `println` overloads in
this source.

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
