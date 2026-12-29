# `system.text`

Converts UTF-8 bytes and provides checked access and deterministic comparison.

SH-39 adds `starts_with`, `ends_with`, `strip_prefix`, `strip_suffix`, checked
`slice_bytes`, and bounded `replace_all`. See the [foundation contracts and
native test evidence](../../docs/sh39/filesystem.md#generator-text-and-path-primitives).

[OpenC source](source/text.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Original Hosted functions (8)

SH-37 adds eleven source exports for slicing/concatenation/trimming, byte search,
integer parsing, numeric display and UTF-16 conversion. Their full contracts
appear below; display formatting is not a round-trip serialization guarantee.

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

<!-- SH37-CONTRACTS -->

## SH-37 public APIs

Generated from `docs/sh37/library_contracts.json`. These contracts describe
source behavior; execution qualification is recorded separately.

<a id="system.text.encode-utf16"></a>

## `system.text.encode-utf16`

```openc
export status encode_utf16(text value, bool terminated, out memory.Bytes result);
```

### Parameters

`value` is UTF-8 text; `terminated` requests a trailing UTF-16 zero unit; `result` is uninitialized.

### Results and failures

Success publishes UTF-16LE bytes. Status 2 rejects input beyond 16 MiB and status 3 reports invalid encoding/conversion. Empty input succeeds. Embedded NUL is encoded normally; path/FFI callers must enforce their own NUL policy.

### Ownership and encoding

Borrows input and publishes one byte owner requiring bytes_destroy. Length is bytes, includes an optional two-byte terminator, and is not a character count. Temporary UTF-8 storage is released.

### Target and execution modes

Windows x64 native and script use strict Windows UTF conversion. Session allocation limits can reject a request before the larger native bound.

### Example

```openc
Bytes wide; status encoded = text.encode_utf16("世界🙂", true, out wide);
if encoded.ok { scope memory.bytes_destroy(wide); }
```

<a id="system.text.decode-utf16"></a>

## `system.text.decode-utf16`

```openc
export status decode_utf16(ref const memory.Bytes bytes, bool terminated, out text result);
```

### Parameters

`bytes` is a live UTF-16LE buffer. `terminated` requires and removes one final zero unit. `result` must be uninitialized.

### Results and failures

Success publishes UTF-8 text. Status 2 rejects odd lengths, missing required terminator, or lengths beyond 16 MiB. Status 3 rejects malformed surrogate sequences/conversion failure. Empty unterminated input succeeds.

### Ownership and encoding

Borrows the owner read-only and does not consume it. The resulting immutable UTF-8 text follows the Hosted producer lifetime independently of the temporary encoding buffer. Internal NUL units are preserved.

### Target and execution modes

Windows x64 native and script use strict UTF conversion and the same source wrapper. Session limits remain distinct from the native input bound.

### Example

```openc
text value; status decoded = text.decode_utf16(wide, true, out value);
if decoded.ok { io.println(value); }
```

<a id="system.text.trim"></a>

## `system.text.trim`

```openc
export text trim(text value);
```

### Parameters

`value` is immutable UTF-8 text.

### Results and failures

Returns the existing compiler text-trimming operation as an explicit source API. Allocation failures follow the Hosted text contract. This is not a Unicode normalization operation.

### Ownership and encoding

Borrows the input. Returned text uses the Hosted producer lifetime; callers must not pass its storage to bytes_destroy. Trimming follows the existing runtime whitespace policy.

### Target and execution modes

Windows x64 native and script paths use their shared runtime bridge. No OS GUI or external tool is needed.

### Example

```openc
io.println(text.trim("  sample  "));
```

<a id="system.text.concat"></a>

## `system.text.concat`

```openc
export text concat(text left, text right);
```

### Parameters

`left` and `right` are immutable text values in their intended order.

### Results and failures

Returns left followed by right without separators or normalization. Allocation or evaluator-capacity failure follows the Hosted checked/session failure contract.

### Ownership and encoding

Borrows both inputs and returns independent immutable UTF-8 text under the producer lifetime contract. No resource owner is transferred.

### Target and execution modes

Windows x64 native and bounded script paths share the operation. Native and session allocation limits remain distinct.

### Example

```openc
io.println(text.concat("Hello, ", "world!"));
```

<a id="system.text.slice"></a>

## `system.text.slice`

```openc
export status slice(text value, usize start, usize end, out text result);
```

### Parameters

`start` and `end` are Unicode scalar offsets delimiting a half-open range. `result` must be uninitialized.

### Results and failures

Success publishes the selected range. Invalid/reversed/out-of-bounds ranges fail and do not publish output. Empty ranges are permitted.

### Ownership and encoding

Borrows immutable UTF-8 input; the result follows Hosted text lifetime. Scalar offsets are not UTF-8 byte offsets or grapheme indexes.

### Target and execution modes

Windows x64 native and script paths share the scalar-range operation. Resource/session exhaustion is not a successful empty slice.

### Example

```openc
text part; status selected = text.slice("A🙂B", 1, 2, out part);
if selected.ok { io.println(part); }
```

<a id="system.text.find"></a>

## `system.text.find`

```openc
export status find(text value, text needle, usize start, out usize byte_index);
```

### Parameters

`value` is the haystack, `needle` the exact UTF-8 byte sequence, and `start` a byte offset. `byte_index` must be uninitialized.

### Results and failures

Status 0 publishes the first byte offset at or after start. Status 1 means absent; 2 means invalid starting bounds. An empty needle matches start, including end of input.

### Ownership and encoding

Borrows both texts. Search is case-sensitive and byte-exact, with no normalization or allocation. The output is a byte offset, unlike scalar-based slice indexes.

### Target and execution modes

Windows x64 native and script paths execute the same checked source implementation. Session instruction limits can reject long searches.

### Example

```openc
usize offset; status found = text.find("abc", "b", 0, out offset);
if found.ok { io.print(offset); }
```

<a id="system.text.parse-u64"></a>

## `system.text.parse-u64`

```openc
export status parse_u64(text value, out u64 result);
```

### Parameters

`value` contains only ASCII decimal digits; `result` is uninitialized.

### Results and failures

Status 0 publishes the integer. Status 1 rejects empty or nondecimal input; 2 rejects overflow beyond u64. No whitespace, sign, separators or base prefixes are accepted.

### Ownership and encoding

Borrows UTF-8 input without allocation. No output is published on failure; parsing never wraps or saturates.

### Target and execution modes

Windows x64 native and script use the same overflow-before-multiply source algorithm. Per-session instruction limits remain applicable.

### Example

```openc
u64 count; status parsed = text.parse_u64("42", out count);
if parsed.ok { io.print(count); }
```

<a id="system.text.parse-i64"></a>

## `system.text.parse-i64`

```openc
export status parse_i64(text value, out i64 result);
```

### Parameters

`value` is an ASCII decimal integer with an optional leading minus. `result` must be uninitialized.

### Results and failures

Status 0 publishes the integer, including the minimum i64. Status 1 rejects syntax; 2 rejects range overflow. A leading plus, whitespace and separators are not accepted.

### Ownership and encoding

Borrows text and preserves the status/out contract. A failed parse publishes no guessed fallback. A negative magnitude may allocate a temporary text value under the Hosted lifetime contract.

### Target and execution modes

Windows x64 native and script paths share the source operation. Checked arithmetic is not used to accidentally negate the minimum signed integer.

### Example

```openc
i64 count; status parsed = text.parse_i64("-42", out count);
if parsed.ok { io.print(count); }
```

<a id="system.text.format-u64"></a>

## `system.text.format-u64`

```openc
export status format_u64(u64 value, out text result);
```

### Parameters

`value` is any u64; `result` is uninitialized text output.

### Results and failures

Success publishes canonical decimal digits without grouping or leading zeros, except zero itself. Allocation/conversion failure publishes no output.

### Ownership and encoding

Borrows the integer, allocates a bounded 32-byte scratch owner, and releases it after publishing independent immutable ASCII text under the Hosted producer lifetime.

### Target and execution modes

Windows x64 native and script paths share the source implementation and locale-independent spelling.

### Example

```openc
text digits; status formatted = text.format_u64(42, out digits);
if formatted.ok { io.println(digits); }
```

<a id="system.text.format-i64"></a>

## `system.text.format-i64`

```openc
export status format_i64(i64 value, out text result);
```

### Parameters

`value` is any i64, including its minimum. `result` must be uninitialized.

### Results and failures

Success publishes canonical decimal digits and a minus for negative values. Allocation/conversion failure publishes no output. The minimum integer does not overflow during magnitude calculation.

### Ownership and encoding

Borrows the integer. Returned ASCII text follows the Hosted producer lifetime and is not a Bytes resource.

### Target and execution modes

Windows x64 native and script paths share the same source implementation with no locale or external process dependency.

### Example

```openc
text digits; status formatted = text.format_i64(-42, out digits);
if formatted.ok { io.println(digits); }
```

<a id="system.text.format-f64"></a>

## `system.text.format-f64`

```openc
export status format_f64(f64 value, out text result);
```

### Parameters

`value` is any binary64 value and `result` is uninitialized text output.

### Results and failures

Success publishes a display-oriented decimal mantissa of at most 17 significant digits and a decimal exponent when needed. Zero is 0.0, negative zero is -0.0; special values use nan, inf and -inf. Allocation/conversion failure publishes no output. This does not promise shortest spelling or correctly rounded round-trip serialization.

### Ownership and encoding

Borrows the number and returns independent immutable ASCII text under the Hosted producer lifetime. Temporary byte owners are released. No locale separators are used.

### Target and execution modes

Windows x64 native and script use the same source arithmetic and formatting path. Subnormal values require bounded normalization steps; evaluator limits still apply.

### Example

```openc
text digits; status formatted = text.format_f64(1.25, out digits);
if formatted.ok { io.println(digits); }
```
