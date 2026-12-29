# SH-39 authored public API contracts

[Full Reference](../REFERENCE.md) first. Practical Guide and Foundations are complementary views, not replacement authorities.

Evidence state: **AUTHORED_NOT_QUALIFIED**. These are source-reviewed additions, not generated executable observations, milestone closure or a claim that new APIs were covered by SH-37/38. Exact source, signature, field, document and fixture identities live in [library_contracts.json](library_contracts.json). Fixture expectations are authored test inputs; reference generation never runs them or converts historical results into qualification. All execution_verified values remain false.

Parameters and ownership qualifiers are the exact frontend signatures bound by the authored JSON. The operation tables below supply behavior and failure/lifetime limits. Public aggregate fields are all documented, but ownership-bearing representation fields remain implementation-managed: source visibility is not permission to forge owners. Unless a row explicitly says otherwise, these records concern the Win64 native source implementation only; other execution modes require separate same-binary evidence. No ABI layout, offsets or packing is inferred.

## Stored ZIP and CRC32

Source: `standard_library/system.archive/source/archive.p`. Detailed owner-authored input: [track contract](../../standard_library/system.archive/README.md).

Win64 native source APIs for deterministic stored ZIP, not compression or filesystem extraction. Input bytes are borrowed; successful constructors transfer an owner. Consume Writer with destroy_writer and Archive with close exactly once, including unfinished/failed operations. Out parameters publish only on success. Status 2 means invalid/malformed/unsupported input, 3 OS/allocation failure, 5 writer capacity. Existing file statuses can propagate; allocator failures retain their provider behavior. No script/eval/repl or ABI qualification follows from these records.

Names are printable ASCII relative identifiers, 1..240 bytes, with no backslash, colon, NUL/control, empty/dot/parent segment. Strictly increasing names prevent duplicates. Writer limits: 22..33,554,432 output bytes, 1..1,024 entries, at most 16 MiB per payload. Reader validates contiguous local/central records, names, bounds, counts, flags, sizes, CRCs and exact EOF; it rejects ZIP64, encryption, compression, descriptors, extras/comments and trailing/prefixed bytes. Metadata is never filesystem authorization. Resource fields are implementation-maintained and must not be forged or mutated.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.archive.Writer"></a>`system.archive.Writer` | Owned local-image and central-directory builder. Only create initializes it; finish is single-use, destroy_writer always releases valid storage. |
| <a id="system.archive.Archive"></a>`system.archive.Archive` | Owned copy of one fully validated stored ZIP. No input byte-buffer lifetime is retained. |
| <a id="system.archive.Entry"></a>`system.archive.Entry` | Copyable indexed name, size, CRC and payload-offset metadata; not an extracted file or open handle. |
| <a id="system.archive.crc32"></a>`system.archive.crc32` | Standard reflected CRC32, polynomial 0xEDB88320, on at most 32 MiB; publishes one u32, no ownership transfer. |
| <a id="system.archive.safe-name"></a>`system.archive.safe-name` | Pure name-policy predicate; does not consult the filesystem or promise Windows device/case-collision safety. |
| <a id="system.archive.create"></a>`system.archive.create` | Select immutable byte/entry limits and acquire two bounded owned buffers. Empty archives remain valid. |
| <a id="system.archive.add"></a>`system.archive.add` | Borrow a live writer and payload; preflight name/order/capacity before adding an entry. Failure does not add a partial member. |
| <a id="system.archive.finish"></a>`system.archive.finish` | Publish the exact owned ZIP image and mark the writer finished. Empty ZIP succeeds; repeat finish/add fails. Writer storage remains owned until destroyed. |
| <a id="system.archive.destroy-writer"></a>`system.archive.destroy-writer` | Consume a valid writer and release both allocations; does not implicitly write a file or finish. |
| <a id="system.archive.close"></a>`system.archive.close` | Consume the archive and release its owned image, without affecting prior extracted byte owners. |
| <a id="system.archive.open-bytes"></a>`system.archive.open-bytes` | Validate the entire bounded borrowed input including CRCs, then acquire an independent copy. No owner publishes on failure. |
| <a id="system.archive.open"></a>`system.archive.open` | Seek and reject file lengths outside 22..33,554,432 bytes before allocating exactly the observed length. A separate one-byte EOF probe rejects growth/trailing input; complete validation rejects truncation. Reader transient storage can approach twice the bounded file size. |
| <a id="system.archive.entry"></a>`system.archive.entry` | Check index and publish independent immutable UTF-8 name/metadata. Out-of-range returns 2, no owner transfer. |
| <a id="system.archive.extract"></a>`system.archive.extract` | Check index and publish an owned uncompressed byte copy, including zero-length payloads. Caller destroys the resulting memory.Bytes. |

### system.archive.Writer stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.archive.Writer.data"></a>`data` | Owned bounded local ZIP image allocation; only archive operations write/release it. |
| <a id="system.archive.Writer.central"></a>`central` | Owned bounded central-directory allocation; released with the writer. |
| <a id="system.archive.Writer.capacity"></a>`capacity` | Selected byte capacity for bounded ZIP output, not a mutable growth request. |
| <a id="system.archive.Writer.length"></a>`length` | Implementation-maintained bytes used in the local image. |
| <a id="system.archive.Writer.central_length"></a>`central_length` | Implementation-maintained central-directory bytes used. |
| <a id="system.archive.Writer.entries"></a>`entries` | Number of successfully added entries. |
| <a id="system.archive.Writer.entry_limit"></a>`entry_limit` | Immutable selected maximum entry count. |
| <a id="system.archive.Writer.previous"></a>`previous` | Previous accepted ASCII name used to enforce strict increasing order. |
| <a id="system.archive.Writer.finished"></a>`finished` | Single-use seal maintained by finish; caller must not reset it. |

### system.archive.Archive stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.archive.Archive.data"></a>`data` | Owned independent validated archive image, released by close. |
| <a id="system.archive.Archive.length"></a>`length` | Validated archive image byte length. |
| <a id="system.archive.Archive.central_offset"></a>`central_offset` | Validated byte offset of the central directory in the owned image. |
| <a id="system.archive.Archive.entries"></a>`entries` | Validated member count used for indexed entry/extract checks. |

### system.archive.Entry stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.archive.Entry.name"></a>`name` | Independent immutable UTF-8 member name, not a filesystem destination. |
| <a id="system.archive.Entry.size"></a>`size` | Uncompressed stored payload byte length. |
| <a id="system.archive.Entry.crc32"></a>`crc32` | Validated reflected CRC32 for this member. |
| <a id="system.archive.Entry.data_offset"></a>`data_offset` | Validated payload byte offset in the archive image; not an exposed pointer. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/archive/stored.p](../../tests/sh39/archive/stored.p)
- [tests/sh39/archive/reject.p](../../tests/sh39/archive/reject.p)

## Concrete integer collections

Source: `standard_library/system.data/source/collections.p`. Detailed owner-authored input: [track contract](data.md).

Concrete signed-i64 collections, not generics or dynamically typed containers. All signed extrema, zero and negative keys are ordinary values. Constructors publish an owner only on success; register the matching consuming destroy immediately. No allocation pointer or borrowed element reference is exported. Fields are representation, not a supported mutation interface. Reads copy values. Native source contracts do not certify script/eval/repl execution or ABI layouts.

Status 0 succeeds, 1 means missing key/empty pop, 2 capacity/item/allocation bound, 6 list index out of bounds. Failed checks leave the collection unchanged. Fatal allocator behavior is unchanged. Lists cap at 1,048,576 items; maps/sets cap at 131,072 distinct keys. Capacities never exceed the chosen limit. Maps use power-of-two open addressing at at most 50% occupancy, bounded probes and backward-shift deletion; adversarial collisions can cause linear work. No iteration order is exposed.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.data.I64List"></a>`system.data.I64List` | Owned growable list through a fixed eight-byte private allocation handle; at most 8 MiB final element storage, up to 12 MiB across growth. |
| <a id="system.data.i64-list"></a>`system.data.i64-list` | Acquire an empty list with item limit 0..1,048,576 and zero element capacity. |
| <a id="system.data.i64-list-destroy"></a>`system.data.i64-list-destroy` | Consume the live list, releasing backing allocation and private handle. |
| <a id="system.data.i64-list-count"></a>`system.data.i64-list-count` | Borrow and return current item count, without allocation. |
| <a id="system.data.i64-list-capacity"></a>`system.data.i64-list-capacity` | Borrow and return allocated item capacity, not its immutable maximum. |
| <a id="system.data.i64-list-reserve"></a>`system.data.i64-list-reserve` | Grow exactly to requested capacity within the selected limit; no shrink and no element-count change. |
| <a id="system.data.i64-list-append"></a>`system.data.i64-list-append` | Append a copied integer, growing geometrically within the item limit; amortized O(1). |
| <a id="system.data.i64-list-at"></a>`system.data.i64-list-at` | Check index and publish a copied integer in O(1), status 6 if absent. |
| <a id="system.data.i64-list-set"></a>`system.data.i64-list-set` | Check index and replace a copied integer in O(1), without changing count. |
| <a id="system.data.i64-list-pop"></a>`system.data.i64-list-pop` | Remove and publish the final integer in O(1); status 1 for an empty list. |
| <a id="system.data.i64-list-clear"></a>`system.data.i64-list-clear` | Set count to zero while retaining capacity; no element ownership exists. |
| <a id="system.data.i64-list-sort"></a>`system.data.i64-list-sort` | Ascending signed heapsort in place: O(n log n) worst-case work, O(1) extra space, not stable. |
| <a id="system.data.I64Map"></a>`system.data.I64Map` | Owned bounded key/value table through a private handle; largest table is 6 MiB, up to 9 MiB across growth. |
| <a id="system.data.i64-map"></a>`system.data.i64-map` | Acquire an empty map with distinct-key limit 0..131,072. |
| <a id="system.data.i64-map-destroy"></a>`system.data.i64-map-destroy` | Consume the map and release table and private handle. |
| <a id="system.data.i64-map-count"></a>`system.data.i64-map-count` | Borrow and return distinct-key count. |
| <a id="system.data.i64-map-put"></a>`system.data.i64-map-put` | Insert copied key/value or replace the existing value. Replacement at the item limit succeeds. |
| <a id="system.data.i64-map-get"></a>`system.data.i64-map-get` | Publish a copied value if present; status 1 if missing, with no output. |
| <a id="system.data.i64-map-remove"></a>`system.data.i64-map-remove` | Remove an existing key and repair the probe cluster; status 1 if missing. |
| <a id="system.data.i64-map-clear"></a>`system.data.i64-map-clear` | Reset occupancy/count while retaining table capacity. |
| <a id="system.data.I64Set"></a>`system.data.I64Set` | Owns an I64Map; no separate key-sentinel or generic interface. |
| <a id="system.data.i64-set"></a>`system.data.i64-set` | Acquire a set with the same distinct-item bound as I64Map. |
| <a id="system.data.i64-set-destroy"></a>`system.data.i64-set-destroy` | Consume the set and its underlying map owner. |
| <a id="system.data.i64-set-add"></a>`system.data.i64-set-add` | Idempotent copied insertion; adding an existing member succeeds even at the limit. |
| <a id="system.data.i64-set-remove"></a>`system.data.i64-set-remove` | Checked member removal; status 1 if absent. |
| <a id="system.data.i64-set-count"></a>`system.data.i64-set-count` | Borrow and return distinct-member count. |
| <a id="system.data.i64-set-contains"></a>`system.data.i64-set-contains` | Borrow and return boolean membership; no missing-status output. |
| <a id="system.data.i64-set-clear"></a>`system.data.i64-set-clear` | Clear all members while retaining capacity. |

### system.data.I64List stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.I64List.handle"></a>`handle` | Owned eight-byte private indirection storage for the backing allocation; never call private allocation helpers. |
| <a id="system.data.I64List.count"></a>`count` | Current copied-integer item count maintained by list operations. |
| <a id="system.data.I64List.capacity"></a>`capacity` | Allocated element count, possibly lower than the selected item limit. |
| <a id="system.data.I64List.limit"></a>`limit` | Immutable caller-selected maximum number of items. |

### system.data.I64Map stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.I64Map.handle"></a>`handle` | Owned private backing-table indirection storage; not a public mutable byte-buffer API. |
| <a id="system.data.I64Map.count"></a>`count` | Current distinct-key count maintained by map operations. |
| <a id="system.data.I64Map.capacity"></a>`capacity` | Allocated power-of-two table slot count, not the distinct-key limit. |
| <a id="system.data.I64Map.limit"></a>`limit` | Immutable caller-selected maximum distinct-key count. |

### system.data.I64Set stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.I64Set.entries"></a>`entries` | Owned bounded map implementing membership; consume only through set lifecycle operations. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/data/collections.p](../../tests/sh39/data/collections.p)
- [tests/sh39/data/collections.golden](../../tests/sh39/data/collections.golden)
- [tests/sh39/data/negative_private_buffer.p](../../tests/sh39/data/negative_private_buffer.p)
- [tests/sh39/data/negative_private_buffer.golden](../../tests/sh39/data/negative_private_buffer.golden)

## Incremental JSON events

Source: `standard_library/system.data/source/stream_json.p`. Detailed owner-authored input: [track contract](data.md).

Transport-neutral bounded chunk APIs; they do not read a whole file or build a DOM. Native source contracts only; no automatic script/eval/repl or ABI qualification. Status 0 succeeds, 2 configured bound, 3 malformed JSON/event sequence, 4 writer needs drain, 5 poisoned/sealed state, 6 invalid chunk start. Outputs are used only on success. Allocation/provider failures retain existing behavior. Successful resources require their consuming destroy exactly once, and their fields must not be mutated by callers.

Total input/output limit is at most 1,073,741,824 bytes, depth 1..128, decoded reader token limit 0..1,048,576. Strict UTF-8, surrogate pairs, strict JSON numbers, separators and one root are checked across arbitrary chunk boundaries. Duplicate keys are intentionally delivered in order, not indexed or rejected. Reader events are provisional until kind 10; callers need their own publication transaction. Independent text snapshots follow the text provider lifetime.

Writer buffer is 2..1,048,576 bytes plus depth state. Each event must fit one buffer; string escaping uses lowercase control escapes, preserving UTF-8 and numeric lexemes. Event preflight is atomic: if an event fits capacity but not current free space, drain and retry the SAME event on status 4. Oversize/total-limit/depth/syntax failures do not mutate buffered bytes or grammar state.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.data.JsonEvent"></a>`system.data.JsonEvent` | Copyable event: 0 need chunk, 1 null, 2 boolean, 3 number lexeme, 4 string, 5/6 begin array/object, 7/8 end array/object, 9 key, 10 validated reader end. Only kinds 1..9 are writer input. |
| <a id="system.data.JsonStreamReader"></a>`system.data.JsonStreamReader` | Owned token/depth scratch plus incremental lexical/grammar counters. No chunk pointer is retained. |
| <a id="system.data.json-stream-reader"></a>`system.data.json-stream-reader` | Acquire a reader within total/token/depth limits; storage is token_limit + 8*depth_limit plus returned text snapshots. |
| <a id="system.data.json-stream-reader-destroy"></a>`system.data.json-stream-reader-destroy` | Consume reader scratch without converting provisional events into committed application data. |
| <a id="system.data.json-stream-consumed"></a>`system.data.json-stream-consumed` | Report total consumed input bytes, not a character count or current-chunk cursor. |
| <a id="system.data.json-stream-ended"></a>`system.data.json-stream-ended` | Report validated complete end, not just closure of an inner container. |
| <a id="system.data.json-stream-next"></a>`system.data.json-stream-next` | Borrow chunk at start, consume until one event and publish consumed count/event. Add consumed to the caller cursor; zero progress can finish a pending token. final means no later input. Invalid start returns 6 without poisoning; lexical/grammar/limit failure poisons future reads. Repeated empty final reads after end return kind 10; new nonempty input fails. |
| <a id="system.data.JsonStreamWriter"></a>`system.data.JsonStreamWriter` | Owned output/depth scratch with immutable selected limits and implementation-maintained grammar/sealed state. |
| <a id="system.data.json-stream-writer"></a>`system.data.json-stream-writer` | Acquire writer with bounded output buffer and total/depth limits; does not emit a root automatically. |
| <a id="system.data.json-stream-writer-destroy"></a>`system.data.json-stream-writer-destroy` | Consume writer storage; does not finish, flush or certify the output. |
| <a id="system.data.json-stream-buffered"></a>`system.data.json-stream-buffered` | Report bytes currently buffered, excluding previously drained bytes. |
| <a id="system.data.json-stream-written"></a>`system.data.json-stream-written` | Report all emitted bytes, including already drained output. |
| <a id="system.data.json-stream-write"></a>`system.data.json-stream-write` | Accept one kind 1..9 event, enforcing object key/value order and one root. Atomic drain/retry semantics and capacity preflight apply. |
| <a id="system.data.json-stream-drain"></a>`system.data.json-stream-drain` | Return an independent immutable text snapshot, clearing buffered bytes only; allowed before/after finish and for empty output. |
| <a id="system.data.json-stream-drain-bytes"></a>`system.data.json-stream-drain-bytes` | Return an owned byte chunk, clearing buffered bytes only; caller destroys the byte owner. |
| <a id="system.data.json-stream-finish"></a>`system.data.json-stream-finish` | Require a complete root and seal once without draining. Incomplete output returns 3 without sealing; repeated finish or later writes return 5. |

### system.data.JsonEvent stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.JsonEvent.kind"></a>`kind` | Copyable event discriminator0..10; reader need-input/end are not valid writer events. |
| <a id="system.data.JsonEvent.value"></a>`value` | Independent decoded UTF-8 string/key or strict original number lexeme; empty for other kinds. |
| <a id="system.data.JsonEvent.boolean"></a>`boolean` | Boolean payload for kind2; false for other produced events. |

### system.data.JsonStreamReader stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.JsonStreamReader.buffer"></a>`buffer` | Owned token/depth scratch; no caller input chunk pointer is retained. |
| <a id="system.data.JsonStreamReader.token_limit"></a>`token_limit` | Immutable configured maximum decoded token bytes. |
| <a id="system.data.JsonStreamReader.depth_limit"></a>`depth_limit` | Immutable configured maximum open-container depth. |
| <a id="system.data.JsonStreamReader.depth"></a>`depth` | Current grammar container depth maintained by the reader. |
| <a id="system.data.JsonStreamReader.used"></a>`used` | Pending decoded token bytes held in scratch. |
| <a id="system.data.JsonStreamReader.total"></a>`total` | Total consumed input bytes across chunks. |
| <a id="system.data.JsonStreamReader.byte_limit"></a>`byte_limit` | Immutable selected total input-byte budget. |
| <a id="system.data.JsonStreamReader.mode"></a>`mode` | Private incremental lexical continuation state, not a public enum contract. |
| <a id="system.data.JsonStreamReader.digits"></a>`digits` | Private count of hexadecimal digits consumed in a pending Unicode escape. |
| <a id="system.data.JsonStreamReader.unit"></a>`unit` | Private pending Unicode escape code-unit accumulator. |
| <a id="system.data.JsonStreamReader.high"></a>`high` | Private pending high-surrogate code unit; zero when no pair is pending. |
| <a id="system.data.JsonStreamReader.key"></a>`key` | Private state distinguishing an object-key string from a value string. |
| <a id="system.data.JsonStreamReader.root"></a>`root` | Private root grammar state; query validated completion through json_stream_ended. |
| <a id="system.data.JsonStreamReader.failed"></a>`failed` | Sticky lexical/grammar/limit rejection flag maintained by the reader. |
| <a id="system.data.JsonStreamReader.finished"></a>`finished` | Validated end-of-input flag, not just closure of an inner container. |

### system.data.JsonStreamWriter stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.data.JsonStreamWriter.buffer"></a>`buffer` | Owned output/depth scratch released by writer_destroy. |
| <a id="system.data.JsonStreamWriter.capacity"></a>`capacity` | Immutable configured byte capacity of the output portion. |
| <a id="system.data.JsonStreamWriter.used"></a>`used` | Bytes currently buffered and not yet drained. |
| <a id="system.data.JsonStreamWriter.total"></a>`total` | Total emitted bytes including previously drained bytes. |
| <a id="system.data.JsonStreamWriter.byte_limit"></a>`byte_limit` | Immutable selected total output-byte budget. |
| <a id="system.data.JsonStreamWriter.depth"></a>`depth` | Current grammar container depth maintained by writer operations. |
| <a id="system.data.JsonStreamWriter.depth_limit"></a>`depth_limit` | Immutable selected maximum container depth. |
| <a id="system.data.JsonStreamWriter.root"></a>`root` | Private root grammar state; callers must not forge/reset it. |
| <a id="system.data.JsonStreamWriter.finished"></a>`finished` | Seal set by successful finish; subsequent write/finish returns5. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/data/streaming.p](../../tests/sh39/data/streaming.p)
- [tests/sh39/data/stream_limits.p](../../tests/sh39/data/stream_limits.p)
- [tests/sh39/data/stream_scalars.p](../../tests/sh39/data/stream_scalars.p)
- [tests/sh39/data/streaming.golden](../../tests/sh39/data/streaming.golden)
- [tests/sh39/data/stream_limits.golden](../../tests/sh39/data/stream_limits.golden)
- [tests/sh39/data/stream_scalars.golden](../../tests/sh39/data/stream_scalars.golden)

## Chunk files and UTF-8 lines

Source: `standard_library/system.file/source/stream_fs.p`. Detailed owner-authored input: [track contract](filesystem.md).

Win64 synchronous I/O using valid acquired File/Lines resources; no helper process. Native contracts do not certify script/eval/repl or ABI layouts. Status 2 rejects documented bounds, malformed line UTF-8 returns 3, EOF for Lines is 1, OS failures retain 1000 + GetLastError mapping with existing overflow fallback. Allocation/encoding provider failures can propagate. Out parameters publish only on success. Failed reads may alter borrowed buffer bytes; failed writes may already alter the file. No rollback or implicit flush is promised.

Lines own an independent handle and chunk/line scratch, requiring close_lines once even after terminal errors/EOF. Implementation fields must not be changed. chunk_bytes is 1..1,048,576, line_limit 0..1,048,576 UTF-8 bytes; storage is chunk + line_limit + 1 plus bounded decode scratch and returned provider-managed text. LF terminates, CR is stripped only immediately before LF. Empty lines succeed; a final unterminated line is returned once; empty/trailing-LF files do not invent a final empty line. BOM and lone final CR remain content. UTF-8/CRLF may span one-byte chunks. Malformed/truncated UTF-8 or over-limit line makes the reader terminal; later calls return 2.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.file.read-chunk"></a>`system.file.read-chunk` | Borrow a live file cursor and existing 1..1,048,576-byte buffer; publish received <= capacity, allowing short reads and zero EOF. Buffer length is unchanged. |
| <a id="system.file.write-chunk"></a>`system.file.write-chunk` | Write exactly count <= buffer.length and 1,048,576 bytes, retrying short writes. Zero count is a valid no-op on a live file; no implicit close or flush. |
| <a id="system.file.seek"></a>`system.file.seek` | Origin 0 beginning, 1 current, 2 end; invalid origin/absolute negative offset fails before I/O. Other invalid positions fail through Windows. Publish absolute u64 position only on success. |
| <a id="system.file.Lines"></a>`system.file.Lines` | Owned incremental line reader; source representation is not a user-constructible handle or mutable scratch API. |
| <a id="system.file.open-lines"></a>`system.file.open-lines` | Open a validated bounded path and acquire independent read handle/scratch within chunk and line limits. |
| <a id="system.file.close-lines"></a>`system.file.close-lines` | Consume a valid Lines owner, closing its handle and releasing working storage, without invalidating returned immutable text. |
| <a id="system.file.next-line"></a>`system.file.next-line` | Read one strictly decoded line or return EOF 1 with no output. Terminal UTF-8/limit/I/O failure behavior and exact newline policy apply. |

### system.file.Lines stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.file.Lines.data"></a>`data` | Owned chunk/line working allocation, released by close_lines. |
| <a id="system.file.Lines.handle"></a>`handle` | Owned independent read handle; caller must not close or replace it externally. |
| <a id="system.file.Lines.capacity"></a>`capacity` | Configured chunk-read capacity, not current available byte count. |
| <a id="system.file.Lines.line_limit"></a>`line_limit` | Configured maximum returned line UTF-8 bytes. |
| <a id="system.file.Lines.cursor"></a>`cursor` | Private next-byte position within the current buffered chunk. |
| <a id="system.file.Lines.available"></a>`available` | Private count of available input bytes in the working chunk. |
| <a id="system.file.Lines.eof"></a>`eof` | Underlying read EOF observation; pending final line can still be returned. |
| <a id="system.file.Lines.failed"></a>`failed` | Sticky terminal-error state; later next_line calls return2. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/filesystem/stream.p](../../tests/sh39/filesystem/stream.p)
- [tests/sh39/filesystem/lines.p](../../tests/sh39/filesystem/lines.p)
- [tests/sh39/filesystem/boundaries.p](../../tests/sh39/filesystem/boundaries.p)

## Guarded tree mutation

Source: `standard_library/system.file/source/tree_fs.p`. Detailed owner-authored input: [track contract](filesystem.md).

Win64 source filesystem operations under an explicit trusted existing root/parent. These are lexical/observed-reparse guards, NOT a handle-relative filesystem sandbox. Root and ancestors must be trusted and no hostile actor may replace components during path-based operations (TOCTOU remains). Native contracts do not certify script/eval/repl or ABI layouts. Status 2 is invalid path/bound/reparse; OS failures retain existing mapping, allocation/encoding failures propagate. Outputs publish only on success; partial creation/deletion on failure is possible.

Relative descendants are nonempty, never the root itself; reject rooted/drive/stream/wildcard/control, empty/dot/parent, trailing-dot/space and DOS-device components (including console aliases/superscript COM/LPT forms). Both separators are recognized. At most 64 components and 16,000 UTF-8 bytes per resulting path. Roots/ancestors and encountered nodes are checked against reparse traversal. These APIs do not redefine ordinary remove/rename as sandboxed.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.file.create-directories"></a>`system.file.create-directories` | Check components before creating missing directories; existing ordinary directories succeed. No transaction rollback for I/O failure. |
| <a id="system.file.temporary-directory"></a>`system.file.temporary-directory` | Exclusively create a child of a trusted non-reparse parent, trying PID/tick/counter names at most 32 times. Names are not secret/random. Return a path, not an auto-deleting owner; never adopt/remove an existing directory. |
| <a id="system.file.remove-tree"></a>`system.file.remove-tree` | Remove only the validated relative target (ordinary files allowed) and descendants; reject encountered reparse points. Depth 0 means the target, maximum64; entry limit1..1,000,000 counts target. Bound/failure can leave partial removal. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/filesystem/tree.p](../../tests/sh39/filesystem/tree.p)
- [tests/sh39/filesystem/reparse.p](../../tests/sh39/filesystem/reparse.p)
- [tests/sh39/filesystem/boundaries.p](../../tests/sh39/filesystem/boundaries.p)

## Bounded walk and glob

Source: `standard_library/system.file/source/walk_fs.p`. Detailed owner-authored input: [track contract](filesystem.md).

Win64 depth-first preorder preserving unspecified Windows directory order. Both directory/file entries are returned; dot entries are skipped; reparse entries are reported but never descended into, and a reparse root fails. Caller closes Walk exactly once on EOF, early exit or error. Implementation fields are not mutation APIs; returned entry text is independent of enumeration buffer reuse. Native source contracts do not certify script/eval/repl or ABI layouts.

Depth is 0..64, direct children depth0; entry bound1..1,000,000 counts all visited entries including nonmatches. State storage is at most 608*(max_depth+1) bytes with one enumeration handle per active level. Attempted descent beyond depth returns2 rather than silent truncation. EOF1 and operational/limit failures are terminal and repeat their status. Exact limit exhaustion of a completed walk still returns EOF. OS/allocation provider behavior is retained; outputs publish only on success.

Globs are case-sensitive '/' paths: '*' within a component, '?' one Unicode scalar except '/', '**' across separators, '**/' zero or more directory prefixes. No shell, escapes, classes/braces, case folding or Unicode normalization. Empty pattern only matches empty value. Pattern<=1,024 bytes, value<=16,000; NUL/backslash pattern returns2. Two-row dynamic program needs 2*(value_bytes+1) bytes and O(pattern_bytes*value_bytes) work.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.file.Walk"></a>`system.file.Walk` | Owned enumeration stack and traversal state; not a materialized/sorted tree or concurrency-safe sandbox. |
| <a id="system.file.WalkEntry"></a>`system.file.WalkEntry` | Copyable relative-path, copied DirectoryEntry and depth result; relative paths use '/'. |
| <a id="system.file.open-walk"></a>`system.file.open-walk` | Validate root and select bounded depth/entry budget, acquiring enumeration state. |
| <a id="system.file.close-walk"></a>`system.file.close-walk` | Consume Walk and close all active enumeration handles, including after failure/EOF. |
| <a id="system.file.next-walk"></a>`system.file.next-walk` | Return the next preorder entry, or repeat terminal EOF/error; limit and no-reparse descent policy apply. |
| <a id="system.file.glob-match"></a>`system.file.glob-match` | Pure bounded matching, returning status success plus false on a nonmatch. No filesystem access or shell expansion. |
| <a id="system.file.next-glob"></a>`system.file.next-glob` | Validate pattern before advancing the same Walk, then skip entries until a match/terminal state; filtering is not subtree pruning. |

### system.file.Walk stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.file.Walk.data"></a>`data` | Owned bounded stack of enumeration state; close_walk releases active handles/storage. |
| <a id="system.file.Walk.root"></a>`root` | Validated trusted traversal root text, not a sandbox capability. |
| <a id="system.file.Walk.directory"></a>`directory` | Private current directory path used by traversal. |
| <a id="system.file.Walk.pending"></a>`pending` | Private pending directory path for preorder descent. |
| <a id="system.file.Walk.depth"></a>`depth` | Private active traversal level; result depth is separately returned in WalkEntry. |
| <a id="system.file.Walk.max_depth"></a>`max_depth` | Immutable selected traversal depth bound. |
| <a id="system.file.Walk.visited"></a>`visited` | All visited entries counted against budget, including glob nonmatches. |
| <a id="system.file.Walk.entry_limit"></a>`entry_limit` | Immutable selected maximum visited entries. |
| <a id="system.file.Walk.terminal"></a>`terminal` | Sticky EOF/error status maintained by traversal. |

### system.file.WalkEntry stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.file.WalkEntry.relative_path"></a>`relative_path` | Independent immutable UTF-8 path relative to root, using forward slashes. |
| <a id="system.file.WalkEntry.entry"></a>`entry` | Copied DirectoryEntry classification/name/size; metadata may immediately become stale. |
| <a id="system.file.WalkEntry.depth"></a>`depth` | Returned depth with direct children of the root at zero. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/filesystem/tree.p](../../tests/sh39/filesystem/tree.p)
- [tests/sh39/filesystem/glob.p](../../tests/sh39/filesystem/glob.p)
- [tests/sh39/filesystem/reparse.p](../../tests/sh39/filesystem/reparse.p)
- [tests/sh39/filesystem/boundaries.p](../../tests/sh39/filesystem/boundaries.p)

## Host facts and measurement

Source: `standard_library/system.host/source/host.p`. Detailed owner-authored input: [track contract](../../standard_library/system.host/README.md).

Win64 host facts and QPC timing, not wall-clock or CPU benchmarking certification. Status0 succeeds, 2 invalid/bounds/overflow, 3 OS/allocation/sampling error; task timeout4, output limit5, cancellation6 and closed-input7 may propagate. Out parameters publish only on success. Existing provider allocation failures remain possible. These source records are not script/eval/repl, ABI or resource-guard qualification.

process_resources borrows a valid query/read process handle for the duration and never closes it; this unsafe lifetime/rights obligation is the caller's. Current-process pseudo handle is supported. Working-set peaks are OS counters; private-byte peak in Measurement is sampled, not an exact lifetime maximum. Peak pagefile is never mislabeled private bytes. No CPU time, full processor-group aggregate, total RAM or process-tree accounting is promised.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.host.Instant"></a>`system.host.Instant` | Copyable QPC tick/frequency pair, never wall-clock timestamp or nanosecond-resolution guarantee. |
| <a id="system.host.Hardware"></a>`system.host.Hardware` | Copyable native architecture/current-processor-group logical count, page size and allocation granularity; not CPU model or all-system RAM. |
| <a id="system.host.Resources"></a>`system.host.Resources` | Copyable current working/private bytes and OS-reported peak working-set/pagefile counters. |
| <a id="system.host.Measurement"></a>`system.host.Measurement` | Copyable child exit, elapsed nanoseconds and sampled/private versus OS working-set peaks, with explicit limitations. |
| <a id="system.host.monotonic"></a>`system.host.monotonic` | Query QPF/QPC and publish ticks/frequency; reject failed/zero/>1GHz clock queries. |
| <a id="system.host.elapsed-nanoseconds"></a>`system.host.elapsed-nanoseconds` | Checked quotient/remainder conversion. Reject zero/>1GHz/mismatched frequencies, reversed ticks and u64 overflow; unit is nanoseconds, not resolution. |
| <a id="system.host.hardware"></a>`system.host.hardware` | Read GetNativeSystemInfo and publish bounded facts; zero processor/page facts are OS failure. |
| <a id="system.host.process-resources"></a>`system.host.process-resources` | Unsafe borrowed process-handle memory query with caller lifetime/access-rights guarantee; zero handle is invalid. |
| <a id="system.host.current-resources"></a>`system.host.current-resources` | Query current-process memory counters through the same resource contract; Win64 size required. |
| <a id="system.host.measure"></a>`system.host.measure` | Launch existing task with structured argv, inherited environment and closed stdin. Timeout1..300000ms, output1..4194304bytes PER stream, task job memory268435456bytes. Supervise/drain separate binary streams, sample resources; failure publishes no buffers and task teardown kills job/closes handles. Nonzero child exit is successful measurement. Success transfers output/errors byte owners for caller destruction; no whole process-tree/resource-guard guarantee. |

### system.host.Instant stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.host.Instant.ticks"></a>`ticks` | QPC counter ticks, not wall-clock or nanoseconds. |
| <a id="system.host.Instant.frequency"></a>`frequency` | QPF ticks per second bound to the tick reading; conversion requires matching nonzero frequencies. |

### system.host.Hardware stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.host.Hardware.architecture"></a>`architecture` | Native Windows processor architecture identifier from GetNativeSystemInfo. |
| <a id="system.host.Hardware.logical_processors"></a>`logical_processors` | Logical processor count in the calling processor group, not all groups. |
| <a id="system.host.Hardware.page_bytes"></a>`page_bytes` | Native system page size in bytes. |
| <a id="system.host.Hardware.allocation_granularity"></a>`allocation_granularity` | Native system allocation granularity in bytes. |

### system.host.Resources stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.host.Resources.working_set_bytes"></a>`working_set_bytes` | Current process working-set bytes from the OS counter. |
| <a id="system.host.Resources.peak_working_set_bytes"></a>`peak_working_set_bytes` | OS-reported peak working-set bytes. |
| <a id="system.host.Resources.private_bytes"></a>`private_bytes` | Current process private usage bytes, not a lifetime peak. |
| <a id="system.host.Resources.peak_pagefile_bytes"></a>`peak_pagefile_bytes` | OS-reported peak pagefile usage; deliberately not named private-byte peak. |

### system.host.Measurement stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.host.Measurement.exit_code"></a>`exit_code` | Child process exit code; nonzero is not a measurement-status failure. |
| <a id="system.host.Measurement.elapsed_nanoseconds"></a>`elapsed_nanoseconds` | Checked monotonic elapsed nanosecond units, not a timing-resolution guarantee. |
| <a id="system.host.Measurement.sampled_peak_private_bytes"></a>`sampled_peak_private_bytes` | Maximum observed private-byte sample; not an exact lifetime maximum. |
| <a id="system.host.Measurement.peak_working_set_bytes"></a>`peak_working_set_bytes` | Maximum observed OS peak working-set counter, not a process-tree aggregate. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/host/public.p](../../tests/sh39/host/public.p)
- [tests/sh39/host/clock_math.p](../../tests/sh39/host/clock_math.p)
- [tests/sh39/host/limits.p](../../tests/sh39/host/limits.p)

## Native Windows filesystem paths

<a id="system.path.native"></a>`system.path.native` returns owned,
NUL-terminated UTF-16 bytes for Windows filesystem APIs. Check status before
reading the output; destroy it with `memory.bytes_destroy`. It accepts absolute
drive and UNC paths, extended drive/UNC forms, ordinary paths relative to the
process current directory, and current-drive-rooted paths. Dot normalization
precedes extended-prefix insertion. Separators become backslashes. It does not
resolve links, check existence, change the working directory or alter registry
settings. Do not use this adapter for command lines or arbitrary strings.

Empty input, embedded NUL, malformed UTF-8, device namespaces, drive-relative
`C:relative` syntax, input over 131,068 UTF-8 bytes or output beyond 32,767 UTF-16
units including the terminator fail with nonzero status. Use an absolute drive
path for drive-relative cases. Inputs within the byte bound can still exceed the
UTF-16 bound; both checks apply. Allocation and encoding failures propagate.

The authored regression [path_native.p](../../tests/sh39/path_native.p) checks
a path longer than 280 UTF-8 bytes with Unicode components, create/write/read,
directory enumeration, rename, byte and line reads, cleanup, empty rejection and
UNC normalization. Its standalone pass is component evidence, not qualification.

## Lexical path parts

Source: `standard_library/system.path/source/path.p`. Detailed owner-authored input: [track contract](filesystem.md).

Pure lexical path manipulation, no filesystem access, resolution, case folding or Unicode normalization. Native source contract, not script/eval/repl or ABI qualification. Input nonempty and <=16,000 UTF-8 bytes, no NUL; invalid/incomplete UNC returns2. Normalize using existing lexical policy, preserving drive-relative character. Text snapshots follow provider lifetime; outputs publish only on success and provider failures propagate.

Directory-less names use '.', drive/UNC share roots have empty filename/stem/extension; the last dot begins extension including the dot, but a leading dot alone does not. world.gen.p => stem world.gen / extension .p; .gitignore has no extension. Trailing separators follow the existing normalizer.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.path.PathParts"></a>`system.path.PathParts` | Copyable immutable-text decomposition result; no path handle, existence or authorization claim. |
| <a id="system.path.parts"></a>`system.path.parts` | Validate/normalize a path and publish directory, filename, stem and extension with the exact lexical rules above. |

### system.path.PathParts stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.path.PathParts.directory"></a>`directory` | Immutable lexical directory text; dot for a directory-less filename. |
| <a id="system.path.PathParts.filename"></a>`filename` | Immutable lexical final component; empty for recognized drive/UNC share roots. |
| <a id="system.path.PathParts.stem"></a>`stem` | Filename before its final extension; leading-dot-only names keep the dot in the stem. |
| <a id="system.path.PathParts.extension"></a>`extension` | Final extension including its dot, or empty when no extension exists. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/filesystem/text_path.p](../../tests/sh39/filesystem/text_path.p)
- [tests/sh39/filesystem/boundaries.p](../../tests/sh39/filesystem/boundaries.p)

## Borrowed task resource snapshot

Source: `standard_library/system.task/source/task.p`. Detailed owner-authored input: [track contract](../../standard_library/system.host/README.md).

Win64 source accessor borrowing a live acquired Task; never consumes/closes it, retains no handle and exposes no native handle. Status2 rejects empty/invalid task state, 3 an OS counter query failure; allocation failures propagate. Success publishes a copyable result only after the full OS query. Working set/private are current, peaks are OS working-set/pagefile counters, not a claimed private-byte lifetime peak. Fields describe an observation and may immediately become stale. No script/eval/repl, ABI or resource-guard qualification follows. Using Task after consuming close is a compile-negative ownership obligation, not a supported query on released storage.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.task.ResourceSnapshot"></a>`system.task.ResourceSnapshot` | Copyable OS memory-counter result with exact counter names; not a task owner or resource-guard certificate. |
| <a id="system.task.resource-snapshot"></a>`system.task.resource-snapshot` | Borrow Task, check owned state/handle, query K32GetProcessMemoryInfo and publish the four counters. Caller keeps Task live; no raw task field mutation. |

### system.task.ResourceSnapshot stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.task.ResourceSnapshot.working_set_bytes"></a>`working_set_bytes` | Current task-process working-set bytes from the OS snapshot. |
| <a id="system.task.ResourceSnapshot.peak_working_set_bytes"></a>`peak_working_set_bytes` | OS-reported task-process peak working-set bytes. |
| <a id="system.task.ResourceSnapshot.private_bytes"></a>`private_bytes` | Current task-process private usage bytes; no private lifetime peak claim. |
| <a id="system.task.ResourceSnapshot.peak_pagefile_bytes"></a>`peak_pagefile_bytes` | OS-reported task-process pagefile peak, not private-byte peak. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/library-gates-task-snapshot.p](../../tests/sh39/library-gates-task-snapshot.p)
- [tests/sh39/library-gates-task-snapshot-closed-negative.p](../../tests/sh39/library-gates-task-snapshot-closed-negative.p)

## Byte-safe generator text operations

Source: `standard_library/system.text/source/text.p`. Detailed owner-authored input: [track contract](filesystem.md).

Exact UTF-8 byte operations without case folding, Unicode normalization, shell parsing or ownership transfer. Immutable text follows the existing provider lifetime. Native source contract, not script/eval/repl or ABI qualification. Fallible out values publish only on success; provider allocation/decoding failures retain their domains. The existing scalar-indexed slice is unchanged.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.text.starts-with"></a>`system.text.starts-with` | Exact byte prefix predicate; an empty prefix matches. |
| <a id="system.text.ends-with"></a>`system.text.ends-with` | Exact byte suffix predicate; an empty suffix matches. |
| <a id="system.text.slice-bytes"></a>`system.text.slice-bytes` | End-exclusive byte offsets with checked start<=end<=byte_length and result<=1MiB; strict UTF-8 decode rejects split scalars. |
| <a id="system.text.strip-prefix"></a>`system.text.strip-prefix` | Strip exactly one matching byte prefix; absent returns1 without output. |
| <a id="system.text.strip-suffix"></a>`system.text.strip-suffix` | Strip exactly one matching byte suffix; absent returns1 without output. |
| <a id="system.text.replace-all"></a>`system.text.replace-all` | Exact nonoverlapping left-to-right replacement. Empty needle is2; empty replacement deletes. Preflight overflow and selected byte_limit0..1MiB before allocation, including unchanged bytes; failure publishes nothing. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/filesystem/text_path.p](../../tests/sh39/filesystem/text_path.p)
- [tests/sh39/filesystem/boundaries.p](../../tests/sh39/filesystem/boundaries.p)

## Incremental SHA-256

Source: `standard_library/system.utility/source/utility.p`. Detailed owner-authored input: [track contract](data.md).

Source SHA-256 digest, not HMAC/authentication or cryptographic-library certification. Native contract, not script/eval/repl or ABI qualification. Caller owns valid Sha256 from begin and consumes destroy exactly once; fields are private implementation-maintained representation. State storage is 96 bytes plus a fixed64-word schedule, independent of total input. Outputs publish only on success; fatal allocator/provider behavior remains unchanged. Existing one-shot sha256 retains its1MiB public limit while sharing the compression implementation.

| Reviewed API ID | Behavior, result and lifetime |
| --- | --- |
| <a id="system.utility.Sha256"></a>`system.utility.Sha256` | Owned bounded incremental compression state and pending block; caller must not mutate fields. |
| <a id="system.utility.sha256-begin"></a>`system.utility.sha256-begin` | Initialize a stream with byte_limit<=2^61-1, preventing bit-length trailer overflow. |
| <a id="system.utility.sha256-destroy"></a>`system.utility.sha256-destroy` | Consume state without producing a digest. |
| <a id="system.utility.sha256-update"></a>`system.utility.sha256-update` | Borrow a byte chunk and checked start/count, retaining no chunk ownership. Bad range is6, budget/length overflow2; validate before mutation so rejection may be retried. After finish returns5. |
| <a id="system.utility.sha256-finish"></a>`system.utility.sha256-finish` | Pad once and publish an owned32-byte digest for caller destruction; repeated finish returns5 without output. |

### system.utility.Sha256 stored fields

| Field | Authored role; not a callable operation |
| --- | --- |
| <a id="system.utility.Sha256.buffer"></a>`buffer` | Owned96-byte compression/pending-block state, not a caller mutation interface. |
| <a id="system.utility.Sha256.total"></a>`total` | Total successfully accepted input bytes. |
| <a id="system.utility.Sha256.limit"></a>`limit` | Immutable selected maximum stream bytes, at most2^61-1. |
| <a id="system.utility.Sha256.used"></a>`used` | Pending bytes in the current64-byte SHA-256 block. |
| <a id="system.utility.Sha256.finished"></a>`finished` | Seal maintained by successful digest finish; no reset/reuse contract. |

Authoritative fixtures (source presence is not execution evidence):

- [tests/sh39/data/sha256.p](../../tests/sh39/data/sha256.p)
- [tests/sh39/data/sha256.golden](../../tests/sh39/data/sha256.golden)

