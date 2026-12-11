# `system.data` — bounded text and JSON data

Source-authored SH-38 library; not a new parser, intrinsic, or dynamic language.
The complete candidate embeds the SDK: import `system.data` without a separate
library installation. Register [source/data.p](source/data.p) explicitly only for
development against an unreleased module change. SDK inclusion is not a claim of
release qualification. Dependencies are only the public `system.memory` and
`system.text` modules. **No new OS import or private runtime bridge is requested.**

## Safety and failure contract

All sizes count UTF-8 bytes unless explicitly described otherwise. Fallible
functions return `status`; their `out` values publish only on success. A failed
edit leaves visible document contents, node count, revision, and existing handles
unchanged. Values and resources must be valid objects acquired through these
APIs; their ownership-bearing fields are not a supported mutation interface.

| Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Object member not found |
| `2` | Size, item/node/depth, work, revision, or duration limit |
| `3` | Invalid JSON, UTF-8, JSON number lexeme, or empty split delimiter |
| `4` | Wrong JSON node kind/context |
| `5` | Wrong document, stale revision, or invalid node index |
| `6` | Text-list or JSON child index out of bounds |
| `7` | Duplicate object key |

Allocator exhaustion can still raise the existing checked provider/session
failure. `status` does not promise recoverable allocation exhaustion. No function
silently truncates, replacement-decodes UTF-8, publishes an invalid owner, or
returns a dummy success value after a failure.

Resources own `memory.Bytes` buffers, not individual text values or arbitrary
typed-pointer arenas. Internal metadata uses byte loads/stores; no alignment
stronger than the public allocator's byte-buffer guarantee is assumed. The
three consuming destroy functions below are no-fail cleanup for valid owners.
Register each exactly once after checking successful acquisition:

```c
data.TextBuilder output;
status created = data.builder(4096, out output);
if !created.ok { return 1; }
scope data.builder_destroy(output);
status written = data.append(output, "Hello, 世界!");
if !written.ok { return 2; }
text snapshot;
status finished = data.finish(output, out snapshot);
if !finished.ok { return 3; }
```

Snapshots are independent immutable text, following the existing text provider's
lifetime. Destroying a builder/list/document does not invalidate a successfully
returned text snapshot. Repeated snapshots may allocate provider-managed text;
the owning byte resources are not a garbage collector for those snapshots.

## TextBuilder

```c
export status builder(usize byte_limit, out TextBuilder result);
export status append(ref TextBuilder target, text value);
export status finish(ref const TextBuilder value, out text result);
export void builder_destroy(own TextBuilder value);
```

`builder` allocates exactly the requested capacity, from zero through 1 MiB.
`append` preserves bytes/order without adding spaces or separators; a capacity
failure leaves length/content unchanged. Appending empty text is valid, including
to a zero-capacity builder. `finish` returns a snapshot without consuming or
resetting the builder. No implicit growth or repeated concat allocation occurs.

## TextList

```c
export status text_list(usize item_limit, usize byte_limit, out TextList result);
export status list_append(ref TextList target, text value);
export usize list_count(ref const TextList value);
export status list_at(ref const TextList value, usize index, out text result);
export status list_finish(ref const TextList value, text separator, usize byte_limit, out text result);
export status list_split(text source, text delimiter, usize item_limit, usize byte_limit, out TextList result);
export void list_destroy(own TextList value);
```

Limits: zero through 4,096 items, zero through 1 MiB of stored UTF-8 payload,
plus 16 bytes of index storage per configured item. Empty entries count as items.
Indices are zero-based. `list_at` returns an independent snapshot. `list_finish`
inserts the explicitly supplied separator only between items, bounds the complete
result to at most 1 MiB, and handles an empty list as empty text. It is not a new
prelude alias for the SH-38 `text(...)` constructor. No sorting is implicit.

### Bounded splitting

`list_split` matches a nonempty delimiter literally and case-sensitively as UTF-8,
with no Unicode normalization or regular-expression interpretation. Matches are
left-to-right and nonoverlapping. Leading, adjacent and trailing delimiters
produce empty items. Empty input produces one empty item, so a zero item limit
always fails. For example, splitting `",a,,b,"` by `","` yields five items:
`""`, `"a"`, `""`, `"b"`, `""`. Splitting `"ababa"` by `"aba"` yields `""`, `"ba"`.

`item_limit` must be 1 through 4,096. `byte_limit` is 0 through 1 MiB and counts
only retained item payload, excluding delimiter bytes and the 16-byte-per-item
index. Thus splitting `",,"` with three items and a zero-byte payload cap succeeds.
Source and delimiter are each capped at 1 MiB of UTF-8. These checks occur before
allocation. Empty delimiter returns code `3`; a hard size/item cap, or insufficient
item/payload capacity, returns code `2`. No truncation or partial list is published.

The result owns its storage and is independent of both input texts. Check success
before accessing or destroying it; on failure there is no acquired output owner.
Temporary byte buffers use scope cleanup, and a partially populated list is
destroyed on failure. Matching is linear in source plus delimiter bytes, using a
bounded prefix table of eight bytes per delimiter byte. No new OS import or
runtime bridge is needed. Native and CLI-script modes use the same public API.

At maximum dimensions, owned matching buffers use 8 MiB for the prefix table,
1 MiB each for input and delimiter copies, and at most 1 MiB plus 64 KiB for the
result list. Input text, temporary snapshots and provider-managed result text
also count toward the evaluator's unchanged 32 MiB live-allocation cap. Linear
complexity does not guarantee completion under the separate VM instruction
budget: a one-MiB delimiter requires substantial prefix construction. Dimension
limits are ceilings, not a promise that all maximum-size combinations complete
in script mode. Provider allocation or VM instruction exhaustion is a checked
session failure, not a successful partial split or a recoverable `status` result.

```c
data.TextList fields;
status split = data.list_split("first::世界::", "::", 8, 128, out fields);
if !split.ok { return 1; }
scope data.list_destroy(fields);
text joined;
status combined = data.list_finish(fields, " | ", 128, out joined);
if !combined.ok { return 2; }
io.println(joined);
```

The example prints `first | 世界 | `, including the final empty field.

## Strict owned JSON

```c
export status json_parse(text source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
export status json_parse_bytes(ref const memory.Bytes source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
export void json_destroy(own JsonDocument document);
export JsonNode json_root(ref const JsonDocument document);
export u64 json_revision(ref const JsonDocument document);
export status json_kind(ref const JsonDocument document, JsonNode node, out usize result);
export status json_count(ref const JsonDocument document, JsonNode node, out usize result);
export status json_at(ref const JsonDocument document, JsonNode node, usize index, out JsonNode result);
export status json_key(ref const JsonDocument document, JsonNode node, out text result);
export status json_member(ref const JsonDocument document, JsonNode node, text key, out JsonNode result);
export status json_string(ref const JsonDocument document, JsonNode node, out text result);
export status json_number(ref const JsonDocument document, JsonNode node, out text result);
export status json_boolean(ref const JsonDocument document, JsonNode node, out bool result);
export status json_serialize(ref const JsonDocument document, usize byte_limit, out text result);
```

Kind values: `1` null, `2` boolean, `3` number, `4` string, `5` array, `6` object.
`json_count`/`json_at` accept arrays and ordered object members. `json_key` accepts
an object member only, not a root or array element. Missing member is code `1`,
not null; an empty key is a valid key. Object order is insertion/source order.

The document owns one buffer: `byte_limit` bytes of decoded strings and exact
number lexemes, followed by `node_limit * 72` bytes of metadata. A single
allocation avoids an unprotected owner between two fallible acquisitions. The encoded source is
not borrowed after parse success. Source length must not exceed `byte_limit`.
Limits are at most 1 MiB, 1–4,096 nodes, and depth 0–64. The root is depth zero;
an empty root container is valid at depth zero, its children require depth one.
All values, including the root and scalar children, count as nodes; keys do not.

Only JSON whitespace (space, tab, LF, CR) is accepted. Reject comments, BOM,
trailing data/commas, leading-zero numbers, missing fraction/exponent digits,
NaN/Infinity, malformed escapes, raw controls, and lone/mismatched surrogates.
`json_parse_bytes` validates UTF-8 before parsing, including overlong sequences,
surrogate encodings, truncated input, and code points beyond U+10FFFF. Validation
uses a bounded byte scanner without allocating an unused provider-managed text
copy. Valid surrogate pairs decode to UTF-8.

**Duplicate decoded keys are rejected**, including `"a"` versus `"\u0061"`.
No Unicode normalization or case folding is applied. Key comparisons have a
finite work budget: parsing charges decoded key length plus one per comparison,
at most 1,048,576 units per parse. One object-add operation has the same budget.
A work-budget failure returns code `2`; maximum dimensions are ceilings, not a
promise that every adversarial combination fits the work budget.

**Numbers retain their exact lexemes.** No f64 conversion occurs, so `-0`,
`1.2300E+04`, integers beyond u64, and `1e9999` can round-trip unchanged without
loss or overflow. This is not a floating-point parser or a shortest-round-trip
formatter. Call `system.text.parse_i64`/`parse_u64` explicitly when that bounded
numeric interpretation is desired and handle its failure.

Serialization produces compact strict JSON, retains object order and number
lexemes, emits valid non-ASCII UTF-8, escapes quote/backslash, and writes controls
as lowercase `\u00xx`. Slash is not escaped. Whitespace, original string escape
spellings, and indentation are not preserved. The output cap is independent of
the stored payload cap: escaping can expand strings, and an excessive result
fails without publishing output. Serialization permits at most 1 MiB.

### Revision-safe typed edits

```c
export status json_set_string(ref JsonDocument document, JsonNode node, text value);
export status json_set_number(ref JsonDocument document, JsonNode node, text lexeme);
export status json_set_boolean(ref JsonDocument document, JsonNode node, bool value);
export status json_set_null(ref JsonDocument document, JsonNode node);
export status json_array_append_string(ref JsonDocument document, JsonNode node, text value);
export status json_array_append_number(ref JsonDocument document, JsonNode node, text lexeme);
export status json_array_append_boolean(ref JsonDocument document, JsonNode node, bool value);
export status json_array_append_null(ref JsonDocument document, JsonNode node);
export status json_object_add_string(ref JsonDocument document, JsonNode node, text key, text value);
export status json_object_add_number(ref JsonDocument document, JsonNode node, text key, text lexeme);
export status json_object_add_boolean(ref JsonDocument document, JsonNode node, text key, bool value);
export status json_object_add_null(ref JsonDocument document, JsonNode node, text key);
```

A node records the owning document allocation, revision, and index. Every access
checks all three. Every successful edit increments the revision and invalidates
**all** earlier handles, even if an unchanged node still has the same index.
Reacquire the root/member after each edit. Revisions never wrap. A failed edit
does not invalidate handles. Cross-document handles are rejected while both
documents are live. Handles must not outlive their owner and are not persistent
document identifiers: destroyed allocation addresses can later be reused. No
raw pointer in a supplied handle is dereferenced.

Setters replace scalar nodes only; replacing containers is rejected rather than
leaving dangling/orphaned child nodes. Array append and object add create scalar
children. Object add rejects an existing key instead of silently replacing it;
find the existing node and use a setter for replacement. No removal, subtree
grafting, transactions, undo, or watcher is implied; the document track owns
those higher-level operations.

Payload storage is append-only and bounded for the document lifetime. Replacing
a scalar does not reclaim its old payload. Capacity exhaustion requires explicit
serialize/reparse into a new owned document; there is no hidden compaction that
changes handles. Array append maintains a tail link and does not rescan all
existing elements. Object lookup/duplicate detection is bounded linear scanning.

## Pure duration values

```c
export struct Duration { u64 nanoseconds; }
export status duration_milliseconds(u64 value, out Duration result);
export status duration_seconds(u64 value, out Duration result);
export status duration_add(Duration left, Duration right, out Duration result);
```

Durations are unsigned, exact nanoseconds. Conversion/addition rejects overflow
with code `2`, without publishing a result. There is deliberately **no OS clock,
sleep, wall-time, timezone, or deadline provider** in this pure module; those
capabilities are separate from `Duration`.

## Executable evidence and integration blockers

```powershell
python compiler/selfhost/verify_sh38_data.py --executable PATH/TO/openc.exe --output FRESH_DIRECTORY --runtime-project PATH/TO/FROZEN/input/openc.project.json
```

Qualification uses the executable's embedded SDK in explicit project manifests,
native programs and real CLI scripts. `--disk-libraries` is a partial diagnostic
mode, not embedded qualification. Tests include Unicode, independently expected JSON,
invalid syntax/UTF-8/surrogates, decoded duplicate keys, exact number lexemes,
stale/cross-document handles, typed edits, atomic limit failure, durations and
owned-resource cleanup. Every runtime has unchanged 64 MiB private and working
set guards. All subprocesses are hidden. The maintained example is
[SH38_DATA_REPORT](../../programs/SH38_DATA_REPORT/README.md).

Regression coverage retains the failures exposed by the SH-37 baseline:

- Native and evaluator loop scopes allocate and destroy 100 one-MiB buffers
  under unchanged runtime memory guards. Sentinel resources check block exit,
  iteration exit, continue, break, return, reverse cleanup order and caller unwind.
- The mandatory internal allocator probe compiles against the frozen runtime
  project identified by `--runtime-project`, with project and source hashes in
  its report. It checks 12,000 allocate/release cycles, aligned-address release
  and live-slot compaction, and the unchanged 16 MiB per-allocation, 32 MiB live
  allocation and 8,192 live-slot limits. This probe is not optional, including
  when a public data case fails.
- Six mandatory internal cache probes bind to that same compiler and frozen
  runtime project: producer-map preservation and reuse, the 16 MiB cache cap
  without eviction, failed-cell rollback, generation invalidation and retained
  values, recursive fresh frames, and cache release with retained cleanup.
  Missing observations or different compiler/project/source bindings fail the
  data group; public functional cases alone cannot substitute for these probes.
- A persistent worker checks nested cleanup and a retained owner across source
  changes and reset. The separate retained-worker resource suite checks long
  sessions, rollback, reset and output/source bounds.

Every data case, the allocator probe and all six cache probes must pass on the same executable before
the data group qualifies. Passing this group alone is not full SH-38
qualification. Paths/files, live process streams, actual clocks/deadlines,
encoding/checksums and general float round-trip APIs have separate groups;
this pure data module does not claim their coverage.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.data.TextBuilder"></a>

### `system.data.TextBuilder`

```openc
export resource TextBuilder {
    memory.Bytes buffer;
    usize used;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.TextBuilder.buffer"></a>

### `system.data.TextBuilder.buffer`

```openc
memory.Bytes buffer;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextBuilder.used"></a>

### `system.data.TextBuilder.used`

```openc
usize used;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextList"></a>

### `system.data.TextList`

```openc
export resource TextList {
    memory.Bytes buffer;
    usize count;
    usize used;
    usize item_limit;
    usize byte_limit;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.TextList.buffer"></a>

### `system.data.TextList.buffer`

```openc
memory.Bytes buffer;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextList.count"></a>

### `system.data.TextList.count`

```openc
usize count;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextList.used"></a>

### `system.data.TextList.used`

```openc
usize used;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextList.item_limit"></a>

### `system.data.TextList.item_limit`

```openc
usize item_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.TextList.byte_limit"></a>

### `system.data.TextList.byte_limit`

```openc
usize byte_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument"></a>

### `system.data.JsonDocument`

```openc
export resource JsonDocument {
    memory.Bytes buffer;
    usize value_limit;
    usize used;
    usize count;
    usize node_limit;
    usize depth_limit;
    u64 revision;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.JsonDocument.buffer"></a>

### `system.data.JsonDocument.buffer`

```openc
memory.Bytes buffer;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.value_limit"></a>

### `system.data.JsonDocument.value_limit`

```openc
usize value_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.used"></a>

### `system.data.JsonDocument.used`

```openc
usize used;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.count"></a>

### `system.data.JsonDocument.count`

```openc
usize count;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.node_limit"></a>

### `system.data.JsonDocument.node_limit`

```openc
usize node_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.depth_limit"></a>

### `system.data.JsonDocument.depth_limit`

```openc
usize depth_limit;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonDocument.revision"></a>

### `system.data.JsonDocument.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonNode"></a>

### `system.data.JsonNode`

```openc
export struct JsonNode {
    ptr const byte owner;
    u64 revision;
    usize index;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.JsonNode.owner"></a>

### `system.data.JsonNode.owner`

```openc
ptr const byte owner;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonNode.revision"></a>

### `system.data.JsonNode.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.JsonNode.index"></a>

### `system.data.JsonNode.index`

```openc
usize index;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.builder"></a>

### `system.data.builder`

```openc
export status builder(usize byte_limit, out TextBuilder result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.builder-destroy"></a>

### `system.data.builder-destroy`

```openc
export void builder_destroy(own TextBuilder value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.append"></a>

### `system.data.append`

```openc
export status append(ref TextBuilder target, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.finish"></a>

### `system.data.finish`

```openc
export status finish(ref const TextBuilder value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.text-list"></a>

### `system.data.text-list`

```openc
export status text_list(usize item_limit, usize byte_limit, out TextList result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-destroy"></a>

### `system.data.list-destroy`

```openc
export void list_destroy(own TextList value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-append"></a>

### `system.data.list-append`

```openc
export status list_append(ref TextList target, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-count"></a>

### `system.data.list-count`

```openc
export usize list_count(ref const TextList value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-at"></a>

### `system.data.list-at`

```openc
export status list_at(ref const TextList value, usize index, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-finish"></a>

### `system.data.list-finish`

```openc
export status list_finish(ref const TextList value, text separator, usize byte_limit, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.list-split"></a>

### `system.data.list-split`

```openc
export status list_split(text source, text delimiter, usize item_limit, usize byte_limit, out TextList result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-destroy"></a>

### `system.data.json-destroy`

```openc
export void json_destroy(own JsonDocument document);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-parse"></a>

### `system.data.json-parse`

```openc
export status json_parse(text source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-parse-bytes"></a>

### `system.data.json-parse-bytes`

```openc
export status json_parse_bytes(ref const memory.Bytes source, usize byte_limit, usize node_limit, usize depth_limit, out JsonDocument result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-root"></a>

### `system.data.json-root`

```openc
export JsonNode json_root(ref const JsonDocument document);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-revision"></a>

### `system.data.json-revision`

```openc
export u64 json_revision(ref const JsonDocument document);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-kind"></a>

### `system.data.json-kind`

```openc
export status json_kind(ref const JsonDocument document, JsonNode node, out usize result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-count"></a>

### `system.data.json-count`

```openc
export status json_count(ref const JsonDocument document, JsonNode node, out usize result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-at"></a>

### `system.data.json-at`

```openc
export status json_at(ref const JsonDocument document, JsonNode node, usize index, out JsonNode result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-key"></a>

### `system.data.json-key`

```openc
export status json_key(ref const JsonDocument document, JsonNode node, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-member"></a>

### `system.data.json-member`

```openc
export status json_member(ref const JsonDocument document, JsonNode node, text key, out JsonNode result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-string"></a>

### `system.data.json-string`

```openc
export status json_string(ref const JsonDocument document, JsonNode node, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-number"></a>

### `system.data.json-number`

```openc
export status json_number(ref const JsonDocument document, JsonNode node, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-boolean"></a>

### `system.data.json-boolean`

```openc
export status json_boolean(ref const JsonDocument document, JsonNode node, out bool result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-set-string"></a>

### `system.data.json-set-string`

```openc
export status json_set_string(ref JsonDocument document, JsonNode node, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-set-number"></a>

### `system.data.json-set-number`

```openc
export status json_set_number(ref JsonDocument document, JsonNode node, text lexeme);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-set-boolean"></a>

### `system.data.json-set-boolean`

```openc
export status json_set_boolean(ref JsonDocument document, JsonNode node, bool value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-set-null"></a>

### `system.data.json-set-null`

```openc
export status json_set_null(ref JsonDocument document, JsonNode node);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-array-append-string"></a>

### `system.data.json-array-append-string`

```openc
export status json_array_append_string(ref JsonDocument document, JsonNode node, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-array-append-number"></a>

### `system.data.json-array-append-number`

```openc
export status json_array_append_number(ref JsonDocument document, JsonNode node, text lexeme);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-array-append-boolean"></a>

### `system.data.json-array-append-boolean`

```openc
export status json_array_append_boolean(ref JsonDocument document, JsonNode node, bool value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-array-append-null"></a>

### `system.data.json-array-append-null`

```openc
export status json_array_append_null(ref JsonDocument document, JsonNode node);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-object-add-string"></a>

### `system.data.json-object-add-string`

```openc
export status json_object_add_string(ref JsonDocument document, JsonNode node, text key, text value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-object-add-number"></a>

### `system.data.json-object-add-number`

```openc
export status json_object_add_number(ref JsonDocument document, JsonNode node, text key, text lexeme);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-object-add-boolean"></a>

### `system.data.json-object-add-boolean`

```openc
export status json_object_add_boolean(ref JsonDocument document, JsonNode node, text key, bool value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-object-add-null"></a>

### `system.data.json-object-add-null`

```openc
export status json_object_add_null(ref JsonDocument document, JsonNode node, text key);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.json-serialize"></a>

### `system.data.json-serialize`

```openc
export status json_serialize(ref const JsonDocument document, usize byte_limit, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.Duration"></a>

### `system.data.Duration`

```openc
export struct Duration {
    u64 nanoseconds;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.Duration.nanoseconds"></a>

### `system.data.Duration.nanoseconds`

```openc
u64 nanoseconds;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.data.duration-milliseconds"></a>

### `system.data.duration-milliseconds`

```openc
export status duration_milliseconds(u64 value, out Duration result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.duration-seconds"></a>

### `system.data.duration-seconds`

```openc
export status duration_seconds(u64 value, out Duration result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.data.duration-add"></a>

### `system.data.duration-add`

```openc
export status duration_add(Duration left, Duration right, out Duration result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
