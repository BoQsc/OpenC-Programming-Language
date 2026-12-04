# `system.text`

Converts UTF-8 bytes and provides checked access and deterministic comparison.

[OpenC source](source/text.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public functions (8)

Signatures below are the current source `export` declarations. Import with
`import system.text;` and call through `text.…`.

| Signature | Behavior |
| --- | --- |
| `export status decode_utf8(ref const memory.Bytes bytes, out text value)` | Validate byte buffer as UTF-8 and publish text on success. |
| `export status encode_utf8(text value, out memory.Bytes bytes)` | Publish an independently owned UTF-8 byte buffer. |
| `export usize length(text value)` | Count Unicode scalar values. |
| `export status scalar_at(text value, usize index, out u32 scalar)` | Publish one checked Unicode scalar. |
| `export usize byte_length(text value)` | Count UTF-8 bytes. |
| `export status byte_at(text value, usize index, out u8 byte_value)` | Publish one checked UTF-8 byte. |
| `export bool equal(text left, text right)` | Test exact text equality. |
| `export i32 compare(text left, text right)` | Return negative / zero / positive lexical ordering. |

## Contracts and boundaries

`text` is immutable UTF-8. `length` counts Unicode scalar values, not bytes,
UTF-16 code units, or display grapheme clusters. `byte_length` counts UTF-8
bytes. Indices are zero-based. `scalar_at` and `byte_at` return failure without
publishing their `out` value when the index is outside the text.

`decode_utf8` validates the complete input and publishes text only on success;
invalid UTF-8 is a failure, not replacement-character decoding. It borrows the
`Bytes` argument, so the caller still owns that resource. The current native
Windows Hosted decoder copies validated bytes into result storage, allowing
the original buffer to be destroyed after successful decoding. Result text
storage follows the provider's text lifetime; it is not a `Bytes` owner to pass
to `bytes_destroy`.

`encode_utf8` returns an independent owned `memory.Bytes` buffer containing the
exact UTF-8 encoding; release it with `memory.bytes_destroy`. No implicit Unicode
normalization or locale-sensitive conversion is performed.

`equal` compares text values exactly. `compare` orders by Unicode scalar value
lexicographically and returns a negative, zero, or positive integer; callers
should test its sign rather than depend on a particular nonzero magnitude.
Case folding, locale collation, slicing, concatenation, and unchecked pointer
bridges are not additional exports in this source. In particular,
`from_utf8` and the unchecked copy declarations are provider/compiler bridges;
use the checked public conversion APIs here for the documented module boundary.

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

<a id="system.text.decode-utf8"></a>

## `system.text.decode-utf8`

```c
export status decode_utf8(ref const memory.Bytes bytes, out text value);
```

### Parameters

`bytes`: borrowed Bytes with a readable declared extent. `value`: uninitialized output receiving validated text.

### Results and failures

Validates the complete range. Invalid/overlong UTF-8, surrogate encodings or unsupported lengths fail without publishing text; empty bytes decode to empty text. Allocation/session limits may cause checked/session failure.

### Ownership and encoding

Caller keeps the Bytes owner. Current Windows native/evaluator decoding creates result text independent of the input buffer, permitting its later destruction. No implicit BOM removal, normalization or code-page decoding. Text result lifetime is provider/session-managed.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
// bytes is an owned buffer already read from a file.
text value;
status decoded = text.decode_utf8(bytes, out value);
if !decoded.ok { io.error("Input is not UTF-8\n"); return 1; }
io.println(value);
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.encode-utf8"></a>

## `system.text.encode-utf8`

```c
export status encode_utf8(text value, out memory.Bytes bytes);
```

### Parameters

`value`: valid immutable text. `bytes`: uninitialized output for an independently owned buffer.

### Results and failures

Returns exact UTF-8 bytes and length on success. Empty input creates a valid zero-length owner. Allocation/provider/session limits may be failure status or checked/session failure; prove .ok before output use.

### Ownership and encoding

Borrows input, allocates a separate Bytes owner. Destroy with bytes_destroy. A terminator is not part of the public byte length and no BOM is added.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
memory.Bytes bytes;
status encoded = text.encode_utf8("A🙂", out bytes);
if !encoded.ok { return 1; }
scope memory.bytes_destroy(bytes);
io.print(bytes.length); io.println(""); // 5
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.length"></a>

## `system.text.length`

```c
export usize length(text value);
```

### Parameters

`value`: valid immutable text.

### Results and failures

Returns Unicode scalar count as usize; empty text is zero. Not UTF-8 bytes, UTF-16 code units, grapheme count, or display width. No status; unsafe manufacture of invalid text violates the input contract.

### Ownership and encoding

Borrows text with no owner or normalization. Combining marks remain separate scalar values even when displayed as one character.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
io.print(text.length("A🙂")); io.println(""); // 2
io.print(text.length("e\u{301}")); io.println(""); // 2 scalars
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.scalar-at"></a>

## `system.text.scalar-at`

```c
export status scalar_at(text value, usize index, out u32 scalar);
```

### Parameters

`value`: valid immutable text. `index`: zero-based Unicode scalar index, not byte offset. `scalar`: uninitialized u32 output.

### Results and failures

Success publishes one scalar; out-of-range fails without output. Current provider also rejects malformed UTF-8 instead of returning an arbitrary scalar. Surrogate values are never valid scalars.

### Ownership and encoding

Borrows text; u32 output is an ordinary value, not an owner. No normalization or locale behavior.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
u32 scalar;
status found = text.scalar_at("A🙂", 1, out scalar);
if !found.ok { return 1; }
io.print(scalar); io.println(""); // 128578
u32 missing;
status outside = text.scalar_at("A", 1, out missing);
if outside.ok { return 2; } // do not read missing on failure
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.byte-length"></a>

## `system.text.byte-length`

```c
export usize byte_length(text value);
```

### Parameters

`value`: valid immutable UTF-8 text.

### Results and failures

Returns encoded byte count, zero for empty text. No status. A non-ASCII scalar can contribute several bytes; embedded U+0000 is counted rather than ending the string.

### Ownership and encoding

Borrows text; no allocation or encoding change. This count can size a byte buffer but cannot be used as a scalar index bound.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
io.print(text.byte_length("A🙂")); io.println(""); // 5
io.print(text.byte_length("A\u{0}B")); io.println(""); // 3
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.byte-at"></a>

## `system.text.byte-at`

```c
export status byte_at(text value, usize index, out u8 byte_value);
```

### Parameters

`value`: immutable text. `index`: zero-based UTF-8 byte index below byte_length(value). `byte_value`: uninitialized u8 output.

### Results and failures

Success returns one encoding byte, possibly a continuation byte. Out-of-range fails without output. No decoding or movement to a scalar boundary occurs.

### Ownership and encoding

Borrows text; output is an ordinary byte value. Reading a byte does not allow mutation of text, or make an extracted fragment valid UTF-8.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
u8 octet;
status found = text.byte_at("A🙂", 1, out octet);
if !found.ok { return 1; }
io.print(octet); io.println(""); // 240, first emoji encoding byte
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.equal"></a>

## `system.text.equal`

```c
export bool equal(text left, text right);
```

### Parameters

`left`: first valid text. `right`: second valid text.

### Results and failures

Returns true only for exact scalar-sequence equality; empty equals empty. No status. Visually identical but differently normalized sequences need not be equal.

### Ownership and encoding

Borrows both inputs. Case-sensitive and locale-independent, with no allocation or ownership transfer.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
io.print(text.equal("OpenC", "OpenC")); io.println(""); // true
io.print(text.equal("A", "a")); io.println(""); // false
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.text.compare"></a>

## `system.text.compare`

```c
export i32 compare(text left, text right);
```

### Parameters

`left`: first valid text. `right`: second valid text.

### Results and failures

Returns negative/zero/positive scalar-value lexicographic order. A proper prefix sorts before the longer string. Test the sign, not an assumed nonzero magnitude. No status or locale collation is supplied.

### Ownership and encoding

Borrows both texts. No case folding or Unicode normalization; ordering is deterministic for the same scalar sequences.

### Target and execution modes

Current Windows x64 native and evaluator providers implement these Hosted operations. Evaluator copies count against its session budget and end with session state. No locale conversion or implicit Unicode normalization is promised.

### Example

```c
i32 order = text.compare("alpha", "beta");
if order < 0 { io.println("alpha comes first"); }
if text.compare("a", "aa") >= 0 { return 1; }
```

[Module source](source/text.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)
