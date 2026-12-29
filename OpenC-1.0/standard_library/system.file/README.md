# `system.file`

Owns file handles and provides whole-file text and binary operations.

SH-39 adds bounded chunk read/write and seek, incremental UTF-8 `Lines`,
recursive non-link-following `Walk`/glob, explicit-parent temporary directories,
and guarded tree creation/removal. See the [foundation contracts and native
test evidence](../../docs/sh39/filesystem.md); this is not SH-39 completion.

The legacy [`source/file.p`](source/file.p) retains its original APIs and exact
baseline bytes. The SH-39 APIs additionally require
[`source/stream_fs.p`](source/stream_fs.p),
[`source/tree_fs.p`](source/tree_fs.p), and
[`source/walk_fs.p`](source/walk_fs.p) in the same `system.file` module.
Explicit projects using those additions must list all four sources; the SDK
project and embedded-resource registration are parent-owned integration work.

[OpenC source](source/file.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public resource

```c
export resource File {
    ptr byte handle;
    bool open;
}
```

## Original Hosted functions (11)

SH-37 adds seven functions, the `Directory` owner and `DirectoryEntry` metadata.
Their complete source-derived contracts are in the SH-37 section below.
SH-38 adds checked `temporary` and streaming `copy`; their authored contracts
are in `docs/sh37/library_contracts.json` alongside the existing module APIs.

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

## Exclusive temporary files and bounded copies

```openc
export status temporary(text directory, out File result, out text path);
export status copy(text source, text destination, bool replace, usize byte_limit);
```

`temporary` creates and opens a new readable/writable file in an existing
directory. It uses `CREATE_NEW`, never a check-then-create or reopen sequence,
and retries at most 32 colliding names. The `.openc-temp-` name contains a
process ID, tick value and attempt number; it is unique on acquisition, not a
secret or cryptographically random token. While the owner is open, Windows
sharing is disabled. Success publishes one `File` owner and independent UTF-8
path text. Close the owner exactly once with `file.close`; closing does not
remove the file. Check `file.flush` before closing when write completion matters,
then explicitly `file.remove(path)` when the file is no longer needed.

```openc
File output; text path;
status created = file.temporary(".", out output, out path);
if !created.ok { return 1; }
status written = file.write_all(output, "temporary contents");
status completed = file.flush(output);
file.close(output);
status removed = file.remove(path);
if !written.ok || !completed.ok || !removed.ok { return 1; }
```

`copy` streams bytes through one 32 KiB data buffer into a new exclusive
`.openc-copy-` staging file beside the destination. It handles partial writes,
checks flush and close, then publishes with a same-directory atomic rename.
`replace == false` never overwrites an existing destination; it relies on the
rename operation, not a prior existence check. `replace == true` permits
replacement. Before creating a stage, it opens any existing destination for
attributes and compares its volume serial and file index with the source.
The same file, including an existing hard-link alias, is rejected with status 2.
Only missing-destination errors permit the copy to continue; other destination
open or identity-query errors fail. The source remains open without write/delete
sharing through publication. This copies contents, not source metadata.

The limit counts bytes, not characters: an empty source succeeds with limit 0;
a source exceeding the limit fails without publishing the staged content.
There is no whole-file allocation, shell, external copy program or cross-volume
fallback. Ordinary failure paths close handles and remove the unpublished
stage; cleanup cannot promise deletion if the OS subsequently denies it.
Process termination, power loss and hostile concurrent directory changes are
not rollback or durability guarantees. The identity check is an observation,
not a lock against another process replacing the destination afterward; callers
must enforce their own concurrent-replacement policy.

```openc
status copied = file.copy("input.bin", "output.bin", false, 1048576);
if !copied.ok { return 1; }
```

Both functions return status 0 on success. Status 2 rejects invalid/bounded
paths or a copy exceeding `byte_limit`; allocation and encoding failures
propagate their own statuses. OS errors use `1000 + Windows error`, with 1001
as the bounded fallback. Exhausting temporary-name retries reports a collision
failure. Failed temporary acquisition publishes neither output; callers must
check `.ok` before reading either one.

Paths use UTF-8 converted strictly to terminated UTF-16. Empty paths, embedded
NUL, wildcard/invalid filename characters, drive-relative paths and alternate
data-stream colons are rejected. Each input and generated path is limited to
16,000 UTF-8 bytes; Windows may impose a lower effective limit. The directory
and destination parent must already exist. Native and script modes access the
real Windows filesystem, with relative paths resolved against the process
working directory and ordinary reparse-point resolution. These APIs are not a
sandbox or a canonical-path security check. Script reset does not undo external
filesystem effects. Execution qualification is recorded separately from these
source contracts.

<!-- SH37-CONTRACTS -->

## SH-37 public APIs

Generated from `docs/sh37/library_contracts.json`. These contracts describe
source behavior; execution qualification is recorded separately.

<a id="system.file.temporary"></a>

## `system.file.temporary`

```openc
export status temporary(text directory, out File result, out text path);
```

### Parameters

`directory` names an existing directory. `result` and `path` must be uninitialized outputs. Input and generated paths are each bounded to 16,000 UTF-8 bytes; empty/NUL/wildcard/invalid-character paths, drive-relative paths and alternate-stream colons are rejected.

### Results and failures

Status 0 atomically creates a new readable/writable file with CREATE_NEW and publishes both outputs. At most 32 colliding names are tried; there is no existence check or reopen. Status 2 rejects path bounds/syntax. OS errors use 1000 + Windows error with 1001 bounded fallback; allocation/encoding failures propagate. Failure publishes no owner or path. The directory is not created.

### Ownership and encoding

Success transfers one File owner requiring close exactly once; close does not delete the file. Check flush before close for write completion, then remove the path explicitly when finished. Windows sharing is disabled while open. The independent UTF-8 path contains process/tick/attempt components, not a cryptographically secret name; strict UTF-16 conversion storage is released internally.

### Target and execution modes

Windows x64 native and script modes share source acquisition and ordinary File operations. Relative directories use the process working directory, reparse points follow Windows resolution, and session limits still apply. This is not a sandbox or crash rollback guarantee; script reset does not undo file creation.

### Example

```openc
File output; text path;
status created = file.temporary(".", out output, out path);
if !created.ok { return 1; }
status written = file.write_all(output, "temporary contents");
status completed = file.flush(output);
file.close(output);
status removed = file.remove(path);
if !written.ok || !completed.ok || !removed.ok { return 1; }
```

<a id="system.file.copy"></a>

## `system.file.copy`

```openc
export status copy(text source, text destination, bool replace, usize byte_limit);
```

### Parameters

`source` names an existing readable file, `destination` names the output in an existing parent directory, `replace` permits atomic replacement, and `byte_limit` bounds source content bytes. Input/generated paths are bounded to 16,000 UTF-8 bytes with the same syntax restrictions as temporary.

### Results and failures

Status 0 publishes the copied contents through an exclusive sibling stage, checked flush/close and atomic rename. With replace false an existing destination is never overwritten. Status 2 rejects path syntax/bounds, content beyond byte_limit, or an existing destination with the same volume serial and file index as the source, including hard-link aliases; limit 0 accepts only an empty source. Identity is checked before staging. Missing-destination errors 2/3 permit continuation; other destination-open or identity-query errors fail. OS errors use 1000 + Windows error with 1001 bounded fallback, and allocation/encoding failures propagate. The source remains open without write/delete sharing. Pre-publication failure leaves the destination unmodified by this operation.

### Ownership and encoding

Borrows paths and publishes no owner. Uses one 32 KiB data buffer and 104 bytes of aligned identity metadata, handles partial writes and closes internal handles on ordinary failure/success. Unpublished stages are deleted on cleanup unless Windows denies deletion. UTF-8 paths are strictly converted to UTF-16; bytes are copied without decoding or source-metadata preservation. No whole-file allocation, shell or external runtime is used.

### Target and execution modes

Windows x64 native and script modes perform real filesystem I/O. Relative paths use the process working directory and reparse points follow Windows resolution. Identity observation does not lock the destination against subsequent replacement by another process; callers must enforce their concurrent-replacement policy. The sibling stage avoids cross-volume publication; there is no cross-volume fallback, security sandbox, crash rollback or power-loss durability guarantee. Session resource limits remain unchanged.

### Example

```openc
status copied = file.copy("input.bin", "output.bin", false, 1048576);
if !copied.ok { return 1; }
```

<a id="system.file.Directory"></a>

## `system.file.Directory`

```openc
export resource Directory { own ptr byte data; usize handle; bool first; }
```

### Parameters

This resource represents a live Windows directory enumeration acquired by open_directory.

### Results and failures

Successful acquisition publishes one owner. Close it once with close_directory. A failed acquisition publishes no owner. Do not copy, construct or mutate its provider state.

### Ownership and encoding

The resource owns a native enumeration handle and an allocated metadata buffer. Entry names are copied into immutable UTF-8 text independently of this buffer. Cleanup is non-failing for valid acquired owners.

### Target and execution modes

Windows x64 native and script modes access the real filesystem. Session reset closes normal scope owners; it does not roll back external changes.

### Example

```openc
Directory directory; status opened = file.open_directory(".", out directory);
if opened.ok { scope file.close_directory(directory); }
```

<a id="system.file.Directory.data"></a>

## `system.file.Directory.data`

```openc
own ptr byte data;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

Owned provider metadata storage; not a user-accessible variable-length byte buffer.

### Ownership and encoding

The resource owns a native enumeration handle and an allocated metadata buffer. Entry names are copied into immutable UTF-8 text independently of this buffer. Cleanup is non-failing for valid acquired owners.

### Target and execution modes

Windows x64 native and script modes access the real filesystem. Session reset closes normal scope owners; it does not roll back external changes.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.Directory.handle"></a>

## `system.file.Directory.handle`

```openc
usize handle;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

Native enumeration identity. It is not a generally usable Windows handle and must not be changed.

### Ownership and encoding

The resource owns a native enumeration handle and an allocated metadata buffer. Entry names are copied into immutable UTF-8 text independently of this buffer. Cleanup is non-failing for valid acquired owners.

### Target and execution modes

Windows x64 native and script modes access the real filesystem. Session reset closes normal scope owners; it does not roll back external changes.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.Directory.first"></a>

## `system.file.Directory.first`

```openc
bool first;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

Internal pending-first-entry state. next_entry maintains it; callers must not modify it.

### Ownership and encoding

The resource owns a native enumeration handle and an allocated metadata buffer. Entry names are copied into immutable UTF-8 text independently of this buffer. Cleanup is non-failing for valid acquired owners.

### Target and execution modes

Windows x64 native and script modes access the real filesystem. Session reset closes normal scope owners; it does not roll back external changes.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.DirectoryEntry"></a>

## `system.file.DirectoryEntry`

```openc
export struct DirectoryEntry { text name; bool is_directory; bool is_symlink; u64 size; }
```

### Parameters

A copyable metadata result published by next_entry or info.

### Results and failures

Contains a leaf name, directory/reparse-point classification and the unsigned file size. Directory sizes are not recursively computed. Metadata can become stale immediately after observation.

### Ownership and encoding

The name is independent immutable UTF-8 text under the Hosted producer lifetime. Copying an entry does not duplicate a native directory handle. is_symlink covers Windows reparse points, not only symbolic links.

### Target and execution modes

Windows x64 native and script use real filesystem metadata. Directory enumeration order is unspecified and reparse points are not automatically traversed.

### Example

```openc
DirectoryEntry entry; status next = file.next_entry(directory, out entry);
if next.ok { io.println(entry.name); }
```

<a id="system.file.DirectoryEntry.name"></a>

## `system.file.DirectoryEntry.name`

```openc
text name;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

UTF-8 leaf name without a parent directory prefix.

### Ownership and encoding

The name is independent immutable UTF-8 text under the Hosted producer lifetime. Copying an entry does not duplicate a native directory handle. is_symlink covers Windows reparse points, not only symbolic links.

### Target and execution modes

Windows x64 native and script use real filesystem metadata. Directory enumeration order is unspecified and reparse points are not automatically traversed.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.DirectoryEntry.is_directory"></a>

## `system.file.DirectoryEntry.is_directory`

```openc
bool is_directory;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

True when the Windows directory attribute is set.

### Ownership and encoding

The name is independent immutable UTF-8 text under the Hosted producer lifetime. Copying an entry does not duplicate a native directory handle. is_symlink covers Windows reparse points, not only symbolic links.

### Target and execution modes

Windows x64 native and script use real filesystem metadata. Directory enumeration order is unspecified and reparse points are not automatically traversed.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.DirectoryEntry.is_symlink"></a>

## `system.file.DirectoryEntry.is_symlink`

```openc
bool is_symlink;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

True for any reparse point; callers can skip these to avoid traversal cycles.

### Ownership and encoding

The name is independent immutable UTF-8 text under the Hosted producer lifetime. Copying an entry does not duplicate a native directory handle. is_symlink covers Windows reparse points, not only symbolic links.

### Target and execution modes

Windows x64 native and script use real filesystem metadata. Directory enumeration order is unspecified and reparse points are not automatically traversed.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.DirectoryEntry.size"></a>

## `system.file.DirectoryEntry.size`

```openc
u64 size;
```

### Parameters

This is a stored field, not a callable operation.

### Results and failures

Unsigned byte size from the observed metadata, not a recursive directory total.

### Ownership and encoding

The name is independent immutable UTF-8 text under the Hosted producer lifetime. Copying an entry does not duplicate a native directory handle. is_symlink covers Windows reparse points, not only symbolic links.

### Target and execution modes

Windows x64 native and script use real filesystem metadata. Directory enumeration order is unspecified and reparse points are not automatically traversed.

### Example

Use the public operations for this type; its fields are not an invitation to forge or mutate provider state.

<a id="system.file.open-directory"></a>

## `system.file.open-directory`

```openc
export status open_directory(text path, out Directory result);
```

### Parameters

`path` names the directory; `result` must be uninitialized.

### Results and failures

Success acquires one enumeration owner. Empty, NUL-containing or wildcard paths fail with status 2. Verbatim/device prefixes containing a question mark are not accepted. Filesystem failures use 1000 + Windows error code, with 1001 as the bounded fallback. Acquisition does not create missing directories.

### Ownership and encoding

Borrows the UTF-8 path and strictly converts it to terminated UTF-16. Successful ownership requires close_directory exactly once. Failure publishes no owner.

### Target and execution modes

Windows x64 native and script modes access the actual filesystem and follow Windows path resolution. No sandbox or filesystem canonicalization guarantee is implied.

### Example

```openc
Directory directory; status opened = file.open_directory("data", out directory);
if opened.ok { scope file.close_directory(directory); }
```

<a id="system.file.next-entry"></a>

## `system.file.next-entry`

```openc
export status next_entry(ref Directory directory, out DirectoryEntry result);
```

### Parameters

`directory` is a live enumeration owner. `result` must be uninitialized.

### Results and failures

Status 0 publishes the next entry, skipping dot and dot-dot. Status 1 means end of enumeration. Other failures publish no entry and may advance the cursor. Ordering is unspecified.

### Ownership and encoding

Borrows and advances the owner. Result names are independent UTF-8 text and remain valid when the metadata buffer is reused. No handle ownership is transferred.

### Target and execution modes

Windows x64 native and script paths share the cursor implementation. Concurrent filesystem changes are not a snapshot transaction.

### Example

```openc
DirectoryEntry entry; status next = file.next_entry(directory, out entry);
if next.ok { io.println(entry.name); }
```

<a id="system.file.close-directory"></a>

## `system.file.close-directory`

```openc
export void close_directory(own Directory directory);
```

### Parameters

`directory` is the live enumeration owner to consume.

### Results and failures

Closes the enumeration and releases metadata storage. It returns no status and is cleanup-eligible for a valid acquired owner. It must not be called twice.

### Ownership and encoding

Consumes the resource and its owned storage. Previously copied entry-name text remains independent. No filesystem data is modified.

### Target and execution modes

Windows x64 native and script paths use the same domain cleanup contract; no GUI or external tool is involved.

### Example

```openc
scope file.close_directory(directory);
```

<a id="system.file.info"></a>

## `system.file.info`

```openc
export status info(text path, out DirectoryEntry result);
```

### Parameters

`path` identifies an existing filesystem entry. `result` is uninitialized.

### Results and failures

Success publishes observed metadata. Empty/NUL/wildcard paths fail with status 2; no glob expansion is performed. Missing/inaccessible entries fail using the directory error domain (1000 + Windows error; 1001 bounded fallback). No file contents are opened for reading and no output is published on failure.

### Ownership and encoding

Borrows UTF-8 input, uses bounded temporary metadata/encoding storage, and returns independent UTF-8 name text. The observation does not pin the entry against later replacement.

### Target and execution modes

Windows x64 native and script use real Windows metadata. Reparse-point flags report an observation, not a security or canonical-path proof.

### Example

```openc
DirectoryEntry entry; status found = file.info("input.txt", out entry);
if found.ok { io.print(entry.size); }
```

<a id="system.file.create-directory"></a>

## `system.file.create-directory`

```openc
export status create_directory(text path);
```

### Parameters

`path` names one directory to create; parents must already exist.

### Results and failures

Success creates the directory. Existing, missing-parent, denied and invalid paths fail with no recursive creation. Filesystem failures use the directory error domain (1000 + Windows error; 1001 bounded fallback).

### Ownership and encoding

Borrows the UTF-8 path and releases temporary UTF-16 storage. It publishes no resource owner. External effects are not rolled back by script reset.

### Target and execution modes

Windows x64 native and script paths operate on the actual filesystem. This API is not recursive mkdir or an ACL/security-policy service.

### Example

```openc
status created = file.create_directory("output");
if !created.ok { io.error("Could not create directory\n"); }
```

<a id="system.file.remove"></a>

## `system.file.remove`

```openc
export status remove(text path);
```

### Parameters

`path` names a file or empty directory to remove.

### Results and failures

Success deletes the entry. Nonempty directories, missing entries, denied access and invalid paths fail. No recursive deletion is performed. Metadata observation and removal are not a race-free transaction.

### Ownership and encoding

Borrows UTF-8 path text and releases temporary encoding storage. No owner escapes and deletion cannot be undone by resetting a session.

### Target and execution modes

Windows x64 native and script paths perform real deletion with the caller's permissions. Callers must validate the intended target and handle races appropriate to their application.

### Example

```openc
status removed = file.remove("temporary.txt");
if !removed.ok { io.error("Could not remove file\n"); }
```

<a id="system.file.rename"></a>

## `system.file.rename`

```openc
export status rename(text source, text destination, bool replace);
```

### Parameters

`source` is the current path, `destination` the new path, and `replace` allows replacement when Windows supports it.

### Results and failures

Success performs the Windows rename operation. Missing/denied entries, incompatible destinations and unsupported moves fail. No copy fallback or cross-volume transaction is promised; replacement is destructive when requested.

### Ownership and encoding

Borrows both UTF-8 paths, strictly encodes them, and releases temporaries. It publishes no handle owner and does not roll back on script reset.

### Target and execution modes

Windows x64 native and script paths use MoveFileExW without invoking a shell or constructing a command line.

### Example

```openc
status renamed = file.rename("draft.txt", "final.txt", false);
if !renamed.ok { io.error("Could not rename file\n"); }
```
