# system.archive

Public bounded deterministic **stored ZIP** (method 0) writer and reader, plus
CRC32. Adapted from the existing `cli_release_zip*` byte layout/CRC algorithm;
not an export of private CLI aliases, a language extension, or a foreign ZIP
wrapper. Writer builds a single bounded image, avoiding the private CLI's
append-helper dependency.

## API

| Function | Contract |
| --- | --- |
| `crc32(ref const memory.Bytes, out u32)` | Standard reflected CRC32, polynomial 0xEDB88320; at most 32 MiB. |
| `safe_name(text)` | Printable ASCII relative names, 1..240 bytes; rejects absolute paths, backslashes, colons, NUL/control characters, empty, `.` and `..` segments. |
| `create(usize byte_limit, usize entry_limit, out Writer)` | 22..33554432 output bytes and 1..1024 entries. Owns bounded local and central buffers. |
| `add(ref Writer, text name, ref const memory.Bytes)` | At most 16 MiB per entry; strictly increasing bytewise ASCII names. Rejects duplicates/unsorted input. Failure does not add a partial entry. |
| `finish(ref Writer, out memory.Bytes)` | Exact owned output image. Single-use; an empty ZIP is valid. |
| `destroy_writer(own Writer)` | Releases writer storage, including unfinished writers. |
| `open_bytes(ref const memory.Bytes, out Archive)` | Validates every record and CRC, then owns a copy. |
| `open(text path, out Archive)` | Seeks to bound the actual size before allocating, reads that exact bounded image and probes one trailing byte; oversized/growing input is rejected before parsing/copying. |
| `entry(ref const Archive, usize index, out Entry)` | Name, size, CRC32 and payload offset of an indexed member. |
| `extract(ref const Archive, usize index, out memory.Bytes)` | Owned uncompressed member bytes. Does not write filesystem paths. |
| `close(own Archive)` | Releases reader storage. |

Use `scope archive.destroy_writer(writer)`, `scope archive.close(reader)` and
`scope memory.bytes_destroy(bytes)` for owned resources. File serialization is
one normal `file.write_bytes` call on the finished bytes. Register `system.file`,
`system.memory`, and `system.text` disk modules with `system.archive`.

## Format and limits

Format bounds do not enlarge the evaluator's 16 MiB single-allocation budget.
File opening rejects over-format-limit input before allocating and allocates
only the actual image; valid larger images can still exceed the evaluator's
ordinary allocation budget. The native/VM tests do not certify 32 MiB VM images.

Writer emits version-needed 20, flags 0, method 0, time 0, DOS date 33
(1980-01-01), no extras/comments/descriptors, deterministic Unix regular-file
attributes, central directory and EOCD. Output order must already be sorted;
there is no filesystem traversal order or timestamp dependence.

Reader accepts the same restricted stored layout: exactly one disk, no ZIP64,
encryption, data descriptors, compression, extras or comments. Local and central
names/sizes/CRCs/offsets must agree; records must be contiguous, names sorted and
unique, directory counts exact and EOF exact. Trailing bytes, prefixes,
overlapping records, unsupported flags, truncated ranges and CRC corruption fail
closed. Metadata fields not relevant to payload safety (producer version and
external attributes) are not treated as filesystem extraction instructions.

Names are archive identifiers, **not an authorization to write Windows paths**:
there is deliberately no filesystem extraction API or promise about DOS device
names/case-fold collisions. Binary member content and empty members are supported.
Mutable implementation fields must not be changed by callers.

Statuses: 0 success, 2 malformed/unsupported/invalid bounds, 3 OS/allocation
failure, 5 writer capacity exhausted. File-open errors may propagate. No output
resource is published on failure. Worst-case read uses about 64 MiB transiently
(bounded input + owned copy); writer finish retains writer storage plus output
until the caller destroys the writer. This is not a streaming/compression API.

## Evidence

`tests/sh39/archive/stored.p`: CRC vector, safe names, duplicates/order, round
trip, empty member/archive, deterministic bytes, writer capacity, repeated finish
and corrupted payload rejection. Optional first argument writes a ZIP for an
independent reader.

`tests/sh39/archive/reject.p`: every truncation of a small archive and targeted
header/name/payload/central corruption. Both build and run with the specified
old compiler using disk modules, including the live file module after its
parallel owner's corrections. Initial seed-embedded-file fallback runs are
separately recorded in `docs/sh39/dependencies.md`.
