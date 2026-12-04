# Unicode scalars, bytes and a failed out

Build `openc.project.json` to `unicode.exe` and run it. Exact output:

```text
世界🙂
scalars=3 bytes=10
combining scalars=2 bytes=3
out-of-range handled
```

The source's `é` contains U+0065 followed by U+0301. A user-perceived glyph is
not necessarily one scalar, and a scalar need not occupy one UTF-8 byte.
`text.length` counts scalars; `text.byte_length` counts bytes. Neither is a
general terminal display-width calculation.

Indexes are zero based. Index 3 is outside a three-scalar string.
`text.scalar_at` reports failure through `status`; the program never reads
`scalar` after that failed `out`. Replace the deliberate invalid index with 2
to explore the successful branch, then restore the canonical source before
running its exact-output manifest case.
