# SH-38 live text document

Replaces the first occurrence of text in a UTF-8 file using a revision-checked
transaction, observes the grouped commit, and saves to a **new** destination.
There is no GUI dependency, hidden re-execution or implicit file overwrite.

```powershell
openc build --project=programs/SH38_LIVE_DOCUMENT/openc.project.json --output=live-document.exe
.\live-document.exe input.txt output.txt "old text" "new text"
```

Explicitly wait for compiler completion when using a GUI-subsystem OpenC from
an interactive shell. Paths/arguments with spaces must be quoted by the shell;
the program itself never evaluates shell command text.

The input limit is 1 MiB. Matching is exact and case-sensitive, without Unicode
normalization. A missing match leaves the destination untouched. An existing
destination or occupied sibling staging directory causes a save failure rather
than replacement. The source remains unchanged.

Exit codes: 0 saved, 2 usage/empty needle, 3 load/edit failure, 4 text not found,
5 save failure. Successful output reports the committed revision and UTF-8 byte
length. The maintained source uses only public APIs. It can execute as a CLI
script when an explicit `process.exit(main());` entry statement is appended;
the shared verifier does that without a second implementation.

## JSON, undo and stale revisions

```powershell
.\live-document.exe --json input.json output.json name "new value"
```

The input must be a strict JSON object with an existing string member. This mode
uses the public text/JSON adapter, changes that string, and rejects the old JSON
node handle after the edit. It applies the JSON change in one text transaction,
checks that the previous document revision is rejected, undoes the transaction
and verifies the original bytes including whitespace, then redoes the change.
Only then does it save to a new destination. Successful output is
`json revision=4 bytes=N stale=4 node-stale=5 undo=restored`.

The JSON limits are 1 MiB input/stored/serialized text, 4,096 nodes and depth 64.
Serialization is compact; original JSON formatting is not retained in the saved
result. The input file is unchanged. Invalid JSON exits 6; missing/non-string
members or edit failures exit 7. A failed stale/undo invariant exits 8.

## Conflict-checked in-place save

```powershell
.\live-document.exe --checked notes.txt "old text" "new text"
```

This explicitly selected mode edits the same file. It captures a real
`FileWatch` baseline, stages a transaction, and proves a future watch revision
is rejected before any write. At `Ready to save; press Enter after any external
edits.`, another editor/process may change or delete the file. Press Enter to
attempt `save_checked`. Different contents, deletion or a conflicting open
produce exit 8 and preserve the external state; they are never overwritten.
With no conflict the locked, in-place write succeeds and reports
`checked revision=2 bytes=N stale=4`. EOF instead of confirmation exits 9 without
saving. Closing the program also discards its staged change.

This is synchronous, explicit observation, not a background watcher. Checked
saves compare and write under the same file handle, but a write failure/crash
can leave a partial in-place file. They are not the atomic-name publication
policy of the default/new-destination modes. Identical-byte file replacement
is not an identity conflict. No change automatically reruns code or side effects.

All three modes use the same maintained source in native-script and CLI-script
checks. The verifier performs actual same-size external writes and deletion
after the readiness prompt, verifies stale/no-confirmation preservation, and
checks exact JSON/output bytes and staging cleanup. Dependencies include all
three `system.document` source units and `system.data`.

[Document API](../../standard_library/system.document/README.md) ·
[Native/script acceptance](../../compiler/selfhost/verify_sh38_documents.py)
