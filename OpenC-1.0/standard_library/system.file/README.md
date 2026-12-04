# `system.file`

Owns file handles and provides whole-file text and binary operations.

[OpenC source](source/file.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public resource

```c
export resource File {
    ptr byte handle;
    bool open;
}
```

## Public functions (11)

Signatures below are the current source `export` declarations. Import with
`import system.file;` and call through `file.…`.

| Signature | Behavior |
| --- | --- |
| `export status open_read(text path, out File file)` | Open an existing file for reading; publish one owner. |
| `export status open_write(text path, bool truncate, out File file)` | Open/create for writing: truncate when true; append when false in the current provider. |
| `export status read_all(ref File file, out memory.Bytes bytes)` | Read the whole file into an owned byte buffer. |
| `export status write_all(ref File file, text value)` | Write the complete UTF-8 text sequence to an open file. |
| `export status read_text(text path, out text value)` | Read a whole file and validate UTF-8; close internally. |
| `export status write_text(text path, text value)` | Truncate/write/flush a whole text file; close internally. |
| `export unsafe status write_bytes(text path, ptr const byte data, usize length)` | Truncate/write/flush raw bytes to a path; close internally. |
| `export status read_bytes(text path, out memory.Bytes bytes)` | Read a whole binary file into an owned byte buffer. |
| `export unsafe status read_bytes_raw(text path, out ptr byte data, out usize length)` | Read a whole binary file into caller-managed allocation outputs. |
| `export status flush(ref File file)` | Explicit fallible completion of buffered writes. |
| `export void close(own File file)` | Consume the file owner; no-fail cleanup. |

## Contracts and boundaries

Check `.ok` before accessing a newly opened `File` or any read result. Each
successful open creates one ownership obligation. `close` consumes that owner
and is no-fail; it may be registered with `scope`. The handle fields describe
provider state, not permission to copy a file owner or close its raw handle
through another API.

`read_all` and `read_bytes` return independently owned `memory.Bytes` buffers;
release them with `memory.bytes_destroy`. End of file is successful completion,
not an operational failure. The current providers implement `read_all` as a
whole-file read from the beginning of a seekable file, rather than a streaming
read of only the remaining bytes.

`read_text` opens and closes internally, validates UTF-8, and returns text only
on success. `write_text` truncates, writes, explicitly flushes, and closes
internally. Text storage follows the text provider's lifetime rules; it is not
a file handle or a `Bytes` owner. For encoding-independent data, use the byte
operations.

`write_all` borrows its text and attempts the complete write, but does not close
or flush. Call and check `flush` before `close` when persistence/completion is
required. A no-fail `close` is not a replacement for a checked `flush`.

The unsafe pointer operations require a valid readable range for nonzero
length. A successful `read_bytes_raw` transfers responsibility for the returned
allocation to the caller; release it exactly once using the matching allocator.
Prefer `read_bytes` when a typed `Bytes` owner is sufficient. Byte reads and
writes preserve data without UTF-8 validation.

The minimum Hosted contract covers the handle and text operations. The three
exported byte conveniences (`write_bytes`, `read_bytes`, `read_bytes_raw`) are
additional current source APIs. Paths and file sizes remain subject to provider
limits and ordinary I/O errors; no numeric status-code portability is implied.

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

<a id="system.file.open-read"></a>

## `system.file.open-read`

```c
export status open_read(text path, out File file);
```

### Parameters

`path`: existing file name as UTF-8; relative names use the working directory. `file`: uninitialized output receiving a readable File only on success.

### Results and failures

Missing paths, access denial, invalid path encoding/NUL and other I/O/provider errors return failure without publishing a File. Empty files can open successfully.

### Ownership and encoding

Borrows the path; success creates exactly one File owner. Register close after the success proof. Windows converts UTF-8 to Unicode rather than using a locale code page.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
file.File input;
status opened = file.open_read("input.txt", out input);
if !opened.ok { io.error("Cannot open input\n"); return 1; }
scope file.close(input);
// input can now be borrowed by read_all.
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.open-write"></a>

## `system.file.open-write`

```c
export status open_write(text path, bool truncate, out File file);
```

### Parameters

`path`: destination name; existing parent directories are required. `truncate`: true creates/replaces contents; false opens/creates and positions at the end in current providers. `file`: uninitialized owner output.

### Results and failures

Opening/truncating is itself a filesystem effect. Failure publishes no owner. Append positioning may fail. Success does not create directories, lock out all other writers, or guarantee atomic multi-writer append.

### Ownership and encoding

Borrows the UTF-8 path and creates one File owner. Check writes and flush, then consume once through close. Windows uses Unicode paths.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
file.File output;
status opened = file.open_write("events.txt", false, out output);
if !opened.ok { return 1; }
scope file.close(output);
status written = file.write_all(output, "event\n");
if !written.ok { return 2; }
status flushed = file.flush(output);
if !flushed.ok { return 3; }
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.read-all"></a>

## `system.file.read-all`

```c
export status read_all(ref File file, out memory.Bytes bytes);
```

### Parameters

`file`: live borrowed readable File supporting the provider size/seek operations. `bytes`: uninitialized output receiving exact read length and an independent allocation.

### Results and failures

Seeks to the beginning and reads the whole file, not just remaining bytes after the current cursor. EOF/empty input is success. Size, seek, read and allocation limits may fail; concurrent file changes need not form a consistent snapshot. Current native whole-file ceiling is 268,435,455 bytes; evaluator reads are limited to 16 MiB and its session budget.

### Ownership and encoding

Does not consume or close the File. The returned Bytes owner must be destroyed once. Contents are binary, with no UTF-8 or terminator guarantee.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// input is a live readable File, with scope close registered.
memory.Bytes bytes;
status read = file.read_all(input, out bytes);
if !read.ok { return 1; }
scope memory.bytes_destroy(bytes);
io.print(bytes.length); io.println(" bytes");
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.write-all"></a>

## `system.file.write-all`

```c
export status write_all(ref File file, text value);
```

### Parameters

`file`: live borrowed writable File; its current position is used. `value`: complete immutable UTF-8 contents to write.

### Results and failures

Attempts the complete write, looping over partial Windows writes. I/O error or lack of progress returns failure; a prefix may already be written. Empty text is valid. Success does not include flushing or closing.

### Ownership and encoding

Borrows both arguments. Writes exact UTF-8 without adding BOM, newline or terminator. Does not create another owner or free the text.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// output is a live File with scope close already registered.
status written = file.write_all(output, "name,score\nAda,42\n");
if !written.ok { io.error("File may be partial\n"); return 1; }
status flushed = file.flush(output);
if !flushed.ok { return 2; }
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.read-text"></a>

## `system.file.read-text`

```c
export status read_text(text path, out text value);
```

### Parameters

`path`: UTF-8 file name. `value`: uninitialized text output, readable only after successful status proof.

### Results and failures

Opens, reads, validates the entire UTF-8 input, and closes internally. Missing/unreadable files, invalid UTF-8 and provider limits fail without a text output. Empty file yields empty text. No separate BOM-stripping or newline-normalization feature is promised.

### Ownership and encoding

No File/Bytes owner escapes. Current Windows Hosted decode copies validated text into result storage, permitting internal temporary-buffer cleanup. Result text follows provider/session lifetime; do not free arbitrary text as a byte allocation.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
text contents;
status read = file.read_text("notes.txt", out contents);
if !read.ok { io.error("Cannot read valid UTF-8 notes\n"); return 1; }
io.print(contents);
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.write-text"></a>

## `system.file.write-text`

```c
export status write_text(text path, text value);
```

### Parameters

`path`: destination name; parent directories must exist. `value`: complete replacement contents as UTF-8 text.

### Results and failures

Creates/truncates, writes, flushes and closes internally. Open/write/flush errors return failure; previous contents may already be lost and a partial file may remain. This is not atomic replacement, automatic backup, or directory creation.

### Ownership and encoding

Borrows both texts. No caller-owned handle/result buffer. Writes exact bytes without implicit BOM or newline.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
status saved = file.write_text("report.txt", "total=42\n");
if !saved.ok { io.error("Report was not fully saved\n"); return 1; }
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.write-bytes"></a>

## `system.file.write-bytes`

```c
export unsafe status write_bytes(text path, ptr const byte data, usize length);
```

### Parameters

`path`: UTF-8 destination. `data`: pointer to at least length readable, initialized bytes; null only for an empty range. `length`: exact byte count; caller proves extent and lifetime.

### Results and failures

Creates/truncates, writes raw bytes, flushes and closes. Operational invalid-input/path/I/O failures return status; malformed pointers are unsafe precondition violations, not recoverable status promises. Failure may leave partial contents.

### Ownership and encoding

Borrows data without freeing/adopting it. Embedded zero and non-UTF-8 bytes are preserved. Call in unsafe context; the pointer remains valid until the call finishes.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
memory.Bytes bytes;
status allocated = memory.allocate(3, out bytes);
if !allocated.ok { return 1; }
scope memory.bytes_destroy(bytes);
memory.clear(bytes);
unsafe {
    *bytes.data = cast(byte, 65);
    status saved = file.write_bytes("bytes.bin", bytes.data, bytes.length);
    if !saved.ok { return 2; }
}
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.read-bytes"></a>

## `system.file.read-bytes`

```c
export status read_bytes(text path, out memory.Bytes bytes);
```

### Parameters

`path`: UTF-8 source name. `bytes`: uninitialized output receiving a whole-file buffer.

### Results and failures

Opens, reads and closes internally; publishes output only on success. Missing files, I/O errors and limits fail. Empty input is success. Arbitrary binary input is accepted without UTF-8 decoding.

### Ownership and encoding

Transfers one independent Bytes owner; destroy once. The public length counts data bytes and does not promise a terminator.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
memory.Bytes bytes;
status read = file.read_bytes("bytes.bin", out bytes);
if !read.ok { return 1; }
scope memory.bytes_destroy(bytes);
io.print(bytes.length); io.println("");
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.read-bytes-raw"></a>

## `system.file.read-bytes-raw`

```c
export unsafe status read_bytes_raw(text path, out ptr byte data, out usize length);
```

### Parameters

`path`: UTF-8 source name. `data`: uninitialized pointer output for allocated bytes. `length`: uninitialized byte-count output; both publish together on success.

### Results and failures

Whole-file binary read with internal file cleanup. Neither output is available on failure. Empty input can return a valid zero-length allocation; non-null alone does not permit dereferencing it. Read/allocation/session limits apply.

### Ownership and encoding

Unsafe allocation transfer: the returned owning base belongs to the provider allocator and must be released once with that family. The signature does not encode out own ptr; prefer read_bytes for typed ownership. Do not mix with C free, LocalFree, or another heap. See the raw-buffer recipe and the Native ownership rules in the library index.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// Current-provider extension, not another source export; see the raw recipe.
unsafe {
    ptr byte data; usize length;
    status read = file.read_bytes_raw("bytes.bin", out data, out length);
    if !read.ok { return 1; }
    scope memory.free(data); // matching OpenC native/VM allocator only
    io.print(length); io.println(" bytes");
}
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.flush"></a>

## `system.file.flush`

```c
export status flush(ref File file);
```

### Parameters

`file`: borrowed live writable File whose output should be completed.

### Results and failures

Returns success after the provider flush, failure on invalid handle or flush I/O error. Does not close, and cannot guarantee survival of all subsequent hardware/power failures.

### Ownership and encoding

No ownership transfer or text conversion. This operation is fallible: check it explicitly, then allow no-fail close cleanup.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// output already has scope close registered.
status flushed = file.flush(output);
if !flushed.ok { io.error("Flush failed\n"); return 1; }
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.close"></a>

## `system.file.close`

```c
export void close(own File file);
```

### Parameters

`file`: unique live File owner to consume; all safe borrows must have ended.

### Results and failures

Returns void. Completes the handle-cleanup obligation with no recoverable close status. Check flush first when write completion matters. Provider internal state checks do not authorize copied owners or a repeated consuming call.

### Ownership and encoding

Consumes File; never use it afterwards or register both manual and scope cleanup for the same owner. No encoding operation.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
file.File input;
status opened = file.open_read("input.txt", out input);
if !opened.ok { return 1; }
file.close(input); // input is consumed; no later use or second close
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.File"></a>

## Resource `File`

```c
export resource File {
    ptr byte handle;
    bool open;
}
```

### Parameters

Resource type: fields below describe its representation, not constructor arguments. Use the documented acquisition operation and status proof.

### Results and failures

One unique owner of a provider file handle. Acquire through open_read/open_write, borrow for operations, then consume once through close. An arbitrary pointer/open flag initializer is not validated acquisition. No resource constructor returns a recovery status for fabricated fields. Invalid lifetime/ownership use is a Core violation.

### Ownership and encoding

Exactly one consuming cleanup obligation follows acquisition. ref operations borrow; pointers/views cannot outlive their owner. Binary storage/opaque handles have no implicit text encoding.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
file.File input;
status opened = file.open_read("input.txt", out input);
if !opened.ok { return 1; }
scope file.close(input);
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.File.handle"></a>

## Field `File.handle`

```c
ptr byte handle;
```

### Parameters

Field of a live `File` owner or valid borrow; it is not a standalone function parameter.

### Results and failures

Opaque provider handle representation, not a pointer to file contents. Do not dereference, replace, manufacture or separately close it through another library. Copying this field cannot duplicate a File owner. Use file operations. No status-returning field accessor makes use before acquisition or after consumption valid.

### Ownership and encoding

The field participates in the enclosing resource ownership contract. Do not forge or duplicate an owner by editing fields. Counts and opaque addresses are not Unicode text.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// input is a live readable File, with scope close registered.
memory.Bytes bytes;
status read = file.read_all(input, out bytes);
if !read.ok { return 1; }
memory.bytes_destroy(bytes);
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.file.File.open"></a>

## Field `File.open`

```c
bool open;
```

### Parameters

Field of a live `File` owner or valid borrow; it is not a standalone function parameter.

### Results and failures

Provider state indicating an open handle. It does not prove a copied resource has a valid owner. Assigning false does not close the handle and may break cleanup. Inspect only after acquisition; consume with close. No status-returning field accessor makes use before acquisition or after consumption valid.

### Ownership and encoding

The field participates in the enclosing resource ownership contract. Do not forge or duplicate an owner by editing fields. Counts and opaque addresses are not Unicode text.

### Target and execution modes

Windows x64 native and evaluator providers perform real file I/O. Evaluator operations have session/handle limits, and external writes are not rolled back after a later evaluation fault. Relative paths use the host working directory; this module is not a filesystem sandbox.

### Example

```c
// input is live after successful open_read.
io.print(input.open); io.println(""); // true
```

[Module source](source/file.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)
