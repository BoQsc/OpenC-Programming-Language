# `system.memory`

Owns dynamically allocated byte buffers and provides bounded byte operations.

[OpenC source](source/memory.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public resource

```c
export resource Bytes {
    own ptr byte data;
    usize length;
}
```

## Original Hosted functions (5)

SH-37 adds bounds-checked `byte_at` and `set_byte`; their contracts appear below.

Signatures below are the current source `export` declarations. Import with
`import system.memory;` and call through `memory.…`.

| Signature | Behavior |
| --- | --- |
| `export status allocate(usize size, out Bytes bytes)` | Publish an owned buffer of the requested byte length. |
| `export void bytes_destroy(own Bytes bytes)` | Consume and release the buffer; no-fail cleanup. |
| `export void copy(ref Bytes destination, ref const Bytes source, usize count)` | Copy count bytes between non-overlapping ranges. |
| `export void move(ref Bytes destination, ref const Bytes source, usize count)` | Move count bytes; overlapping ranges are permitted. |
| `export void clear(ref Bytes bytes)` | Zero every byte of the buffer. |

## Contracts and boundaries

`allocate` publishes a `Bytes` owner on success; a zero-size request has a valid
owner with length zero. The source wrapper returns success after the allocator
returns. Allocator exhaustion may instead raise a checked provider failure, so
the `status` return is not a promise of recoverable allocation failure.

`bytes_destroy` consumes the owner and is no-fail. It can be registered with
`scope` after checking allocation success. References to its storage must not
outlive the owner.

`copy` requires non-overlapping ranges; use `move` when ranges overlap. The
current source wrappers return without copying when `count` exceeds either
buffer length. They return `void`, so that condition has no separate error
status. `clear` zeros all `bytes.length` bytes. Do not assume newly allocated
storage is zero-filled; call `clear` when that is required.

Raw allocator and load/store intrinsics used by the compiler are not additional
`export` declarations in this module.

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

<a id="system.memory.allocate"></a>

## `system.memory.allocate`

```c
export status allocate(usize size, out Bytes bytes);
```

### Parameters

`size`: requested usable byte count, not element count. `bytes`: initially uninitialized output receiving one buffer owner of that length.

### Results and failures

Returns success after the allocator returns. Size zero yields a valid zero-length owner. Storage is not implicitly zero-initialized. The source wrapper has no recoverable allocation-error branch; exhaustion/budget failure can instead be a checked runtime or session failure.

### Ownership and encoding

Success creates one Bytes owner; destroy once. The request is for byte storage/alignment, not an arbitrary alignment suitable for typed-pointer reinterpretation. No encoding is implied.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
memory.Bytes bytes;
status allocated = memory.allocate(16, out bytes);
if !allocated.ok { return 1; }
scope memory.bytes_destroy(bytes);
memory.clear(bytes);
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.bytes-destroy"></a>

## `system.memory.bytes-destroy`

```c
export void bytes_destroy(own Bytes bytes);
```

### Parameters

`bytes`: the unique live buffer owner to consume.

### Results and failures

No-fail cleanup returning void, including for a zero-length owner. It does not erase contents before release. Repeated release or a manufactured second owner is invalid despite any internal null checks.

### Ownership and encoding

Consumes the owner and invalidates every view into its allocation. The base must belong to this provider allocator; do not adopt foreign heap storage without a matching ownership contract.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
memory.Bytes bytes;
status allocated = memory.allocate(0, out bytes);
if !allocated.ok { return 1; }
memory.bytes_destroy(bytes); // even empty owners require cleanup
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.copy"></a>

## `system.memory.copy`

```c
export void copy(ref Bytes destination, ref const Bytes source, usize count);
```

### Parameters

`destination`: mutable borrowed buffer. `source`: read-only borrowed buffer with initialized input bytes. `count`: byte count at most both lengths; the ranges must not overlap.

### Results and failures

Returns void. If count exceeds either length, the source wrapper returns without modifying the destination; this is a no-op, not an error status. Zero count is a no-op. Use move for overlap.

### Ownership and encoding

Both owners remain live and retain their lengths. Copies bytes, not text validation or typed-object construction; use valid resource extents and preserve safe borrowing rules.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
// a and b are distinct live Bytes buffers of length >= 4.
memory.clear(a);
memory.copy(b, a, 4);
// Check lengths first when count comes from external input.
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.move"></a>

## `system.memory.move`

```c
export void move(ref Bytes destination, ref const Bytes source, usize count);
```

### Parameters

`destination`: mutable borrowed buffer. `source`: read-only borrowed buffer with initialized bytes. `count`: byte count at most both lengths.

### Results and failures

Returns void. Overlapping or identical ranges are permitted. Oversized counts leave the destination unchanged; zero is a no-op. This operation is byte movement, not an ownership transfer or the language move operation.

### Ownership and encoding

Both owners remain live; no allocation or length change. Overlap support does not authorize creating duplicate owning resources or invalid safe aliases.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
// bytes is a live initialized buffer.
memory.move(bytes, bytes, bytes.length); // identical range is valid
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.clear"></a>

## `system.memory.clear`

```c
export void clear(ref Bytes bytes);
```

### Parameters

`bytes`: mutable borrowed buffer with a valid complete declared extent.

### Results and failures

Returns void after zeroing every byte through bytes.length. Empty buffers need no dereference. The function neither resizes nor releases storage.

### Ownership and encoding

Caller keeps ownership. All bytes become initialized zero bytes, but an arbitrary typed object is not constructed merely by zeroing storage.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
// bytes has been successfully allocated.
memory.clear(bytes);
if bytes.length > 0 {
    unsafe { io.print(cast(u8, *bytes.data)); } // prints 0
}
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.Bytes"></a>

## Resource `Bytes`

```c
export resource Bytes {
    own ptr byte data;
    usize length;
}
```

### Parameters

Resource type: fields below describe its representation, not constructor arguments. Use the documented acquisition operation and status proof.

### Results and failures

One unique owner of dynamically allocated bytes. Acquire through allocate/encode_utf8/read_bytes/join, borrow for operations, then consume once through bytes_destroy. A copied representation is not another owner. No resource constructor returns a recovery status for fabricated fields. Invalid lifetime/ownership use is a Core violation.

### Ownership and encoding

Exactly one consuming cleanup obligation follows acquisition. ref operations borrow; pointers/views cannot outlive their owner. Binary storage/opaque handles have no implicit text encoding.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
memory.Bytes bytes;
status allocated = memory.allocate(8, out bytes);
if !allocated.ok { return 1; }
scope memory.bytes_destroy(bytes);
memory.clear(bytes);
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.Bytes.data"></a>

## Field `Bytes.data`

```c
own ptr byte data;
```

### Parameters

Field of a live `Bytes` owner or valid borrow; it is not a standalone function parameter.

### Results and failures

Owning allocation base, not a C string. It has byte-storage alignment from allocate. Dereference only inside unsafe, while the allocation is live, within length and after initializing the byte. Derived/interior pointers cannot release storage. No status-returning field accessor makes use before acquisition or after consumption valid.

### Ownership and encoding

The field participates in the enclosing resource ownership contract. Do not forge or duplicate an owner by editing fields. Counts and opaque addresses are not Unicode text.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
unsafe { if bytes.length > 0 { *bytes.data = cast(byte, 65); } }
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.memory.Bytes.length"></a>

## Field `Bytes.length`

```c
usize length;
```

### Parameters

Field of a live `Bytes` owner or valid borrow; it is not a standalone function parameter.

### Results and failures

Usable byte count, excluding any hidden header or terminator. Zero is valid. It is not capacity that may be enlarged manually: changing a field cannot extend the allocation. Read it only on a live owner or borrow. No status-returning field accessor makes use before acquisition or after consumption valid.

### Ownership and encoding

The field participates in the enclosing resource ownership contract. Do not forge or duplicate an owner by editing fields. Counts and opaque addresses are not Unicode text.

### Target and execution modes

Windows x64 native and evaluator allocation budgets differ. The evaluator bounds a single allocation to 16 MiB and tracked session bytes to 32 MiB, with additional bookkeeping/count limits. The Hosted bridge supports these resource operations; neither mode promises unlimited allocation.

### Example

```c
io.print(bytes.length); io.println(" bytes");
```

[Module source](source/memory.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<!-- SH37-CONTRACTS -->

## SH-37 public APIs

Generated from `docs/sh37/library_contracts.json`. These contracts describe
source behavior; execution qualification is recorded separately.

<a id="system.memory.byte-at"></a>

## `system.memory.byte-at`

```openc
export status byte_at(ref const Bytes bytes, usize index, out u8 value);
```

### Parameters

`bytes` is a live byte owner, `index` a byte offset, and `value` an uninitialized output.

### Results and failures

Status 0 publishes the selected byte. Status 2 rejects index >= length without reading storage or publishing an output.

### Ownership and encoding

Borrows the owner read-only and performs no allocation or encoding conversion. No ownership transfers.

### Target and execution modes

Windows x64 native and script paths share the source bounds check and read. Session resource limits remain applicable.

### Example

```openc
u8 value; status found = memory.byte_at(buffer, 0, out value);
if found.ok { io.print(value); }
```

<a id="system.memory.set-byte"></a>

## `system.memory.set-byte`

```openc
export status set_byte(ref Bytes bytes, usize index, u8 value);
```

### Parameters

`bytes` is a live mutable byte owner, `index` a byte offset and `value` the replacement byte.

### Results and failures

Status 0 writes the byte. Status 2 rejects index >= length and performs no write. Buffer length is not changed.

### Ownership and encoding

Borrows the owner mutably without allocation, transfer or encoding conversion. Other aliases remain subject to ordinary borrow rules.

### Target and execution modes

Windows x64 native and script paths share the source operation. It is not an unchecked pointer API.

### Example

```openc
status changed = memory.set_byte(buffer, 0, 65);
if !changed.ok { io.error("Invalid byte offset\n"); }
```
