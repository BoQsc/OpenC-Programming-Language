# Lossless bounded dependency census

The native census uses a sparse Aho-Corasick matcher over all script basenames
and Python import stems, then applies the retained import-reference rules.
Duplicate basenames and overlapping suffixes retain every matching script.
Source paths are sorted once using the same byte-order comparison as before.
No source class, retained output or reference is excluded to make reports small.

`openc tool audit-match-check` compares against the naive matcher, including
683 comparisons, 512 identical basenames, a one-MiB line, ordering and bounds.

Short reference lines remain inline. Longer lines use
`reference_blob_encoding: "source-byte-range-sha256.v1"` and shared
`reference_blobs` records containing source path, whole-file SHA-256, byte offset
and byte length, keyed by the exact line SHA-256. References retain that key.
This preserves all bytes without duplicating multi-megabyte JSON lines.

`openc tool audit-reference --root=ROOT --inventory=JSON --sha256=SHA256
[--output=FRESH_FILE]` reconstructs the exact bytes from the same checkout.
It verifies both source and line hashes, boundaries and paths. Missing or stale
sources fail; it cannot reconstruct a different historical checkout from the
range metadata alone. Raw NUL/invalid-UTF8 lines are binary-safe.

The v165 development census records all 310 scripts, 2,617 references and
49 shared ranges in 1,267,151 bytes, with zero discovery errors or new
unreviewed scripts. It retains 283 CONVERT entries and is not closure evidence.
Its 67,954 ms run uses 69,779,456 private bytes and 20,189,184 working-set bytes.
Canonical inventory regeneration and full qualification remain separate.
