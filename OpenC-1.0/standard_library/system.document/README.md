# `system.document`

A headless, single-owner UTF-8 text document. This module has no editor, window,
GUI pointer, callback, background thread or application-automation dependency.
It uses the existing file/memory/text providers; its JSON adapter uses the public
`system.data` owned JSON API, not a second JSON implementation.

## Lifetime and bounds

`create` acquires one `Document`; register `scope document.close(value)` directly
after success. `load` follows the same owning-output contract. No owning output
is published on failure. Resource fields are implementation state, not an API
for changing revisions, pointers, capacity or history. Do not copy owners or
retain pointers into their allocation. Access is single-threaded or externally
serialized; revision checking is not a synchronization primitive.

Capacity is fixed at creation: 1 through 1,048,576 UTF-8 bytes. Each owner reserves
three capacity-sized buffers, at most 3 MiB: working content, transaction base,
and one undo/redo group. No unbounded history or notification queue is retained.
`snapshot` returns immutable provider-owned text, copied independently of the
document. A snapshot remains unchanged by editing, undo, cancellation or close.
Its storage follows `system.text` lifetime rules, not `document.close`.

Indices are zero-based **UTF-8 byte offsets**, with an exclusive range end. Both
ends must be Unicode scalar boundaries. No implicit normalization, grapheme or
UTF-16 indexing occurs. Replacements are typed UTF-8 `text`; empty insertions,
deletions and end-of-document insertions are allowed within the capacity.

## Public interface

```c
export status create(text initial, usize capacity, out Document result);
export status load(text path, usize capacity, out Document result);
export void close(own Document value);
export u64 revision(ref const Document value);
export status snapshot(ref const Document value, out text result);
export status edit(ref Document value, u64 expected, usize first, usize end, text replacement);
export status begin(ref Document value, u64 expected);
export status commit(ref Document value, u64 expected);
export status cancel(ref Document value, u64 expected);
export status undo(ref Document value, u64 expected);
export status redo(ref Document value, u64 expected);
export status observe(ref const Document value, u64 since, out Change result);
export status save(ref const Document value, u64 expected, text path, bool replace);
export status watch(text path, usize capacity, out FileWatch result);
export void watch_close(own FileWatch value);
export u64 watch_revision(ref const FileWatch value);
export status watch_cancel(ref FileWatch value);
export status watch_snapshot(ref const FileWatch value, out text result);
export status watch_poll(ref FileWatch value, out FileChange result);
export status save_checked(ref const Document value, u64 expected, ref FileWatch observed, u64 expected_file);
export status json_snapshot(ref const Document value, usize byte_limit, usize node_limit, usize depth_limit, out data.JsonDocument result);
export status json_apply(ref Document value, u64 expected, ref const data.JsonDocument json, usize byte_limit);
```

New documents start at revision 1. Every successful standalone `edit`, `undo`
and `redo` advances the revision once, even when content is equal. Failed calls
leave content, revision, undo and transaction state unchanged. Revision overflow
is rejected, not wrapped.

`begin` starts a single transaction at the checked revision. Edits within it use
that same revision and update staged content; `snapshot` sees the staged text.
`commit` publishes all edits as **one** revision and undo group. An empty commit
does not advance the revision or replace undo history. `cancel` restores the
base without changing the revision or earlier undo history. Nested transactions,
undo/redo during a transaction, and saving uncommitted content are rejected.
Closing an owner discards uncommitted edits without writing any file.

Undo retains the most recent committed edit/group, not a full editing history.
Redo is available only immediately after undo; a new committed edit invalidates
redo. A cancelled transaction preserves the previous undo/redo availability.

`Change` contains `revision`, `before_bytes`, `after_bytes` and `kind`. Kind 1 is
a standalone edit, 2 a committed group, 3 undo, 4 redo. Observation is polling,
non-consuming and commit-only: multiple observers can read the same change.
`since == revision` means no change. Only the immediately preceding revision is
retained; older/initial cursors return 7, requiring a new full snapshot. Changes
describe the whole-document byte extent, not a retained range-edit log. A JSON
or other adapter should parse a snapshot and submit edits using its revision;
stale adapters must re-snapshot rather than access document memory directly.

## Save policy

`save` checks the revision before I/O, writes and flushes an owned staging file,
then uses the existing same-filesystem `file.rename` operation. `replace=false`
never replaces an existing destination, including one created before rename;
`replace=true` explicitly permits replacement. A write/rename failure leaves an
existing destination intact. There is no truncate-first destination write.

Staging uses an exclusively created sibling directory named `PATH.openc-save`
and its `content` child. A pre-existing stage directory is a busy/error result:
it is never reused or deleted. Cleanup of a newly acquired stage is attempted
on every structured exit. OS cleanup failures or process/power loss can leave
that directory; a user must inspect/remove it before retrying. This is not a
power-loss durability guarantee, ACL preservation contract, file watcher,
cross-process document lock or filesystem security sandbox. This staged API does
not detect external edits; use `save_checked` for the different locked policy.
An adversarial
same-user process that replaces filesystem objects is outside the contract.

`load` rejects directories, reparse entries and sizes above capacity before
reading, validates UTF-8, and checks capacity again at creation. It opens through
`system.file` and reads at most the observed size plus one byte into a fixed
buffer using the existing Windows `ReadFile` ABI. Growth past the observed size
is rejected, even if still below capacity. No size-dependent allocation exceeds
capacity plus one; no cross-process snapshot or hostile-path sandbox is promised.

## External observation and checked saves

`FileWatch` owns one fixed baseline buffer (1 through 1 MiB) and an immutable
path. Register `scope document.watch_close(watch)` after successful `watch`.
Implementation fields are not a supported mutation interface. `watch` captures
existing UTF-8 bytes or a missing-file baseline. `watch_poll` synchronously reads
the path and detects exact content/existence changes, including same-size edits;
it is real filesystem observation, not an editor buffer notification. It retains
only the latest accepted baseline and increments its separate revision once per
observed change. `FileChange` fields are `revision`, `kind`, `before_bytes` and
`after_bytes`; kinds are create (1), modify (2), and delete (3). No change is 1.

Polling is explicit, synchronous and single-caller. It is not a background
watcher, OS change-notification queue, nonblocking disk API, or promise to observe
transient changes reverted between polls. File identity/mtime/ACL-only changes
with identical bytes are not content conflicts. Invalid UTF-8, growth beyond
capacity or read failures preserve the last accepted baseline/revision.
`watch_snapshot` returns an independent snapshot of that baseline, or 1 for an
absent file. `watch_cancel` is idempotent and latches cancellation; subsequent
poll/snapshot/checked-save calls return 9 before I/O. It does not interrupt an
already running synchronous call from another thread; concurrent calls are not
permitted. Closing consumes the owner and releases its buffer, without callbacks.

`save_checked` requires both the current document revision and the accepted
watch revision. It refuses uncommitted content, stale revisions and cancellation
before opening a file. For an existing baseline it opens the path read/write
with read-sharing only: other writers and deletion/replacement are denied while
the handle is held. It compares the bytes under that lock **before writing**.
Changed/deleted content or a conflicting open returns 8, preserving external
bytes. For an absent baseline it uses exclusive `CREATE_NEW`; a concurrently
created file is a conflict, not an overwrite. Final-component reparse points are
opened without following their target. This is not a filesystem sandbox or a
file-ID-based identity guarantee across ancestor-directory replacement.

After comparison it seeks, writes, truncates and flushes **the same locked file**,
then updates the watch baseline/revision. This prevents a compare/close/rename
TOCTOU lost-update race. It is deliberately an in-place, conflict-checked policy,
not the staged atomic-name replacement performed by `save`. Readers may observe
in-progress contents; an I/O failure or crash after writing begins can leave a
partial file. There is no claim of an arbitrary-external-writer atomic compare-
and-replace operation or rollback on disk failure. Do not silently substitute
one policy for the other. A caller may explicitly poll/reconcile an external
update before retrying against the new accepted revision.

## JSON adapter

`json_snapshot` parses a document snapshot into a separately owned
`data.JsonDocument`; register `scope data.json_destroy(json)` after success.
Its byte/node/depth limits and strict number/duplicate-key policy are those of
`system.data`. JSON node handles belong to that JSON owner and revision; they
are never pointers into a text document or GUI internals.

`json_apply` serializes the owned JSON view through its public API and performs
one revision-checked whole-document edit. It participates in an active text
transaction, or produces one normal undo group outside a transaction. Stale
document revisions and capacity/serialization failures do not edit the text.
JSON parsing failure does not mutate the source document. Formatting/whitespace
preservation is not promised; the serializer's exact-number policy still applies.

## Status values

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | No pending observation, undo, or redo |
| 2 | Invalid range/capacity, capacity limit, or revision exhaustion |
| 3 | Allocation/read failure |
| 4 | Stale expected revision or future observation cursor |
| 5 | Invalid transaction state |
| 6 | Range splits a UTF-8 scalar |
| 7 | Observation history lost; take a new snapshot |
| 8 | External content/existence/open conflict; no checked-save write occurred |
| 9 | File observation cancelled |

File/UTF-8 provider failures are propagated unchanged. `out` values are usable
only after checking the returned status. Tests exercise exact native and
CLI-script behavior; embedding these sources/resources in a shipping compiler
remains the parent SH-38 integration task.

See [maintained sample](../../programs/SH38_LIVE_DOCUMENT/README.md) and
[`verify_sh38_documents.py`](../../compiler/selfhost/verify_sh38_documents.py).

## Integration qualification

Disk-source tests against the verified SH-37 compiler (`61644524400f`) pass the
functional native/script cases, but deliberately retain failing shared-runtime
stress regressions. Native loop-body `scope` cleanup is deferred across iterations,
so repeated 768 KiB owners exceed the guard; explicit close and function-return
cleanup release them. The VM physically frees owners but does not restore its
cumulative 32 MiB allocation allowance, so repeated function-return cleanup also
eventually fails allocation despite low resident memory. These are compiler/VM
integration blockers, not permission to weaken tests or advertise qualification.
The parent SH-38 compiler integration must repair both, bundle `system.document`,
and rerun the complete verifier on its single final binary.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.document.Document"></a>

### `system.document.Document`

```openc
export resource Document {
    own ptr byte data;
    usize capacity;
    usize length;
    usize baseline_length;
    usize history_length;
    u64 revision;
    bool transaction;
    bool pending;
    bool undo_ready;
    bool redo_ready;
    usize change_before;
    usize change_after;
    u32 change_kind;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.Document.data"></a>

### `system.document.Document.data`

```openc
own ptr byte data;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.capacity"></a>

### `system.document.Document.capacity`

```openc
usize capacity;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.length"></a>

### `system.document.Document.length`

```openc
usize length;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.baseline_length"></a>

### `system.document.Document.baseline_length`

```openc
usize baseline_length;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.history_length"></a>

### `system.document.Document.history_length`

```openc
usize history_length;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.revision"></a>

### `system.document.Document.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.transaction"></a>

### `system.document.Document.transaction`

```openc
bool transaction;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.pending"></a>

### `system.document.Document.pending`

```openc
bool pending;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.undo_ready"></a>

### `system.document.Document.undo_ready`

```openc
bool undo_ready;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.redo_ready"></a>

### `system.document.Document.redo_ready`

```openc
bool redo_ready;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.change_before"></a>

### `system.document.Document.change_before`

```openc
usize change_before;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.change_after"></a>

### `system.document.Document.change_after`

```openc
usize change_after;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Document.change_kind"></a>

### `system.document.Document.change_kind`

```openc
u32 change_kind;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Change"></a>

### `system.document.Change`

```openc
export struct Change {
    u64 revision;
    usize before_bytes;
    usize after_bytes;
    u32 kind;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.Change.revision"></a>

### `system.document.Change.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Change.before_bytes"></a>

### `system.document.Change.before_bytes`

```openc
usize before_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Change.after_bytes"></a>

### `system.document.Change.after_bytes`

```openc
usize after_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.Change.kind"></a>

### `system.document.Change.kind`

```openc
u32 kind;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.create"></a>

### `system.document.create`

```openc
export status create(text initial, usize capacity, out Document result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.close"></a>

### `system.document.close`

```openc
export void close(own Document value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.revision"></a>

### `system.document.revision`

```openc
export u64 revision(ref const Document value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.snapshot"></a>

### `system.document.snapshot`

```openc
export status snapshot(ref const Document value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.begin"></a>

### `system.document.begin`

```openc
export status begin(ref Document value, u64 expected);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.edit"></a>

### `system.document.edit`

```openc
export status edit(ref Document value, u64 expected, usize first, usize end, text replacement);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.commit"></a>

### `system.document.commit`

```openc
export status commit(ref Document value, u64 expected);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.cancel"></a>

### `system.document.cancel`

```openc
export status cancel(ref Document value, u64 expected);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.undo"></a>

### `system.document.undo`

```openc
export status undo(ref Document value, u64 expected);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.redo"></a>

### `system.document.redo`

```openc
export status redo(ref Document value, u64 expected);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.observe"></a>

### `system.document.observe`

```openc
export status observe(ref const Document value, u64 since, out Change result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.save"></a>

### `system.document.save`

```openc
export status save(ref const Document value, u64 expected, text path, bool replace);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.load"></a>

### `system.document.load`

```openc
export status load(text path, usize capacity, out Document result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.FileWatch"></a>

### `system.document.FileWatch`

```openc
export resource FileWatch {
    own ptr byte data;
    text path;
    usize capacity;
    usize length;
    u64 revision;
    bool present;
    bool cancelled;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.FileWatch.data"></a>

### `system.document.FileWatch.data`

```openc
own ptr byte data;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.path"></a>

### `system.document.FileWatch.path`

```openc
text path;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.capacity"></a>

### `system.document.FileWatch.capacity`

```openc
usize capacity;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.length"></a>

### `system.document.FileWatch.length`

```openc
usize length;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.revision"></a>

### `system.document.FileWatch.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.present"></a>

### `system.document.FileWatch.present`

```openc
bool present;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileWatch.cancelled"></a>

### `system.document.FileWatch.cancelled`

```openc
bool cancelled;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileChange"></a>

### `system.document.FileChange`

```openc
export struct FileChange {
    u64 revision;
    u32 kind;
    usize before_bytes;
    usize after_bytes;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.FileChange.revision"></a>

### `system.document.FileChange.revision`

```openc
u64 revision;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileChange.kind"></a>

### `system.document.FileChange.kind`

```openc
u32 kind;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileChange.before_bytes"></a>

### `system.document.FileChange.before_bytes`

```openc
usize before_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.FileChange.after_bytes"></a>

### `system.document.FileChange.after_bytes`

```openc
usize after_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.document.watch"></a>

### `system.document.watch`

```openc
export status watch(text path, usize capacity, out FileWatch result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.watch-close"></a>

### `system.document.watch-close`

```openc
export void watch_close(own FileWatch value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.watch-revision"></a>

### `system.document.watch-revision`

```openc
export u64 watch_revision(ref const FileWatch value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.watch-cancel"></a>

### `system.document.watch-cancel`

```openc
export status watch_cancel(ref FileWatch value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.watch-snapshot"></a>

### `system.document.watch-snapshot`

```openc
export status watch_snapshot(ref const FileWatch value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.watch-poll"></a>

### `system.document.watch-poll`

```openc
export status watch_poll(ref FileWatch value, out FileChange result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.save-checked"></a>

### `system.document.save-checked`

```openc
export status save_checked(ref const Document value, u64 expected, ref FileWatch observed, u64 expected_file);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.json-snapshot"></a>

### `system.document.json-snapshot`

```openc
export status json_snapshot(ref const Document value, usize byte_limit, usize node_limit, usize depth_limit, out data.JsonDocument result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.document.json-apply"></a>

### `system.document.json-apply`

```openc
export status json_apply(ref Document value, u64 expected, ref const data.JsonDocument json, usize byte_limit);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
