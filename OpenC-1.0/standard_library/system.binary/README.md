# `system.binary`

Checked byte access and a bounded **metadata inspector**, not a loader,
disassembler, trust verifier, debugger or machine-code execution facility.
Runtime target: Windows x64. Supported inspected formats: ordinary AMD64 COFF
objects and AMD64 PE32+ images. PE32/x86, ARM, archives, COFF bigobj, debug-symbol
decoding and arbitrary executable-byte invocation are deliberately unsupported.

## Public interface

```c
export status read_u8(ref const memory.Bytes bytes, usize offset, out u8 result);
export status read_u16(ref const memory.Bytes bytes, usize offset, bool big_endian, out u16 result);
export status read_u32(ref const memory.Bytes bytes, usize offset, bool big_endian, out u32 result);
export status read_u64(ref const memory.Bytes bytes, usize offset, bool big_endian, out u64 result);
export status copy(ref const memory.Bytes bytes, usize offset, usize count, out memory.Bytes result);
export status inspect(ref const memory.Bytes bytes, out Image result);
export status load(text path, out Image result);
export void close(own Image image);
export Header header(ref const Image image);
export status section(ref const Image image, usize index, out Section result);
export status rva_offset(ref const Image image, u32 address, usize count, out usize offset);
export status import_library(ref const Image image, usize index, out text result);
export status import_symbol(ref const Image image, usize library_index, usize index, out Import result);
export status export_symbol(ref const Image image, usize index, out Export result);
```

Byte reads accept unaligned byte offsets and explicitly select little/big endian.
They check subtraction-based bounds before any dereference, including maximum
`usize` offsets. `copy` returns a new independent `Bytes` owner, released using
`scope memory.bytes_destroy`. Its count is capped at 16 MiB.

`inspect` validates the borrowed buffer before acquiring an independent `Image`.
The original `Bytes` can be mutated or destroyed afterwards. `load` rejects
directories/reparse entries and opens through `system.file`; its bounded reader
reuses the existing Windows `ReadFile` ABI rather than an unbounded whole-file
read. It allocates only the observed file size plus a separate one-byte probe,
up to 16 MiB + 1, and rejects growth past the observed size. It does not allocate
from a later, unchecked file size. Successful `load` transfers the validated
buffer into the image without allocating a second full-file copy.
Register `scope binary.close(image)` after success. No owning output is
published on failure. Image fields are opaque implementation state: do not
change its pointer, header, or length. Metadata strings are copied into immutable
provider text and follow `system.text` lifetime rules, independently of close.

## Metadata

`Header` reports format (2 = PE32+, 3 = ordinary COFF), machine, section count,
timestamp, characteristics, entry RVA, image base, header/section-table extents,
import/export directory extents, imported-library count and export slot count.
COFF has no image-base/RVA/import/export view; these fields are zero.

`Section` reports the raw eight-byte name (as checked ASCII text up to NUL),
virtual address/size, raw file offset/size and characteristics. A COFF long-name
`/decimal` reference is reported literally, not resolved as a symbol string.

`Import` reports library, symbol name or ordinal, and `by_ordinal`. Lookup uses
the original thunk table, falling back to the address table only when absent.
Bound images without recoverable lookup entries can be rejected. Delay imports,
bound-import records and the remaining optional directories are not decoded.

`Export` reports name (empty for ordinal-only slots), ordinal, address RVA,
presence and forwarder text. Slot indices include sparse zero-address holes;
`present=false` identifies those holes. Forwarders are metadata, never resolved
or invoked. Multiple aliases are not enumerated separately; the first name for
a slot is reported. This inspector does not establish that an address is safe
to execute or that Windows would accept the complete image.

RVA mapping is checked and read-only; it never exposes a pointer. Only headers
and raw-backed section data map. Virtual zero-fill tails do not map to bytes.

## Hostile-input limits and rejection

- 16 MiB maximum input/file and independent image copy.
- 1 through 96 sections; raw and PE virtual overlaps are rejected.
- All section/raw/symbol/string/relocation/line-table extents checked before use.
- Up to 16 optional data directories; only import/export are interpreted.
- Import/export directory extents must map wholly to one raw-backed region.
- Up to 1,023 nonterminating import descriptors plus a terminating descriptor,
  and at most 4,096 imported symbols total.
- Each thunk table must terminate within 4,096 slots; all lookup/address slots
  are bounded. Reserved ordinal bits and invalid name RVAs are rejected.
- At most 4,096 export slots; ordinal/name/function arrays must map and agree.
- Metadata C strings must terminate within 4,096 bytes and contain printable
  ASCII. This deliberately rejects unusual/non-ASCII metadata rather than
  guessing an ANSI code page. Section names are checked before owner publication.
- COFF symbols are not decoded; an advertised ordinary symbol table is limited
  to 65,536 entries with its declared string table fully bounded.

Unknown directories and overlay bytes are not claimed as validated code or
content. Malformed-file rejection is structural and scoped to the decoded
metadata, not a cryptographic signature or malware-safety decision. Concurrent
filesystem replacement is not sandboxed. Reads on the opened handle are capped
at the observed, checked size plus one; inspected data is immutable in the owner.

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | Metadata index/end not present |
| 2 | Byte bounds or inspector resource/count limit |
| 3 | Malformed/truncated/ambiguous mapped metadata |
| 4 | Unsupported format, machine or operation for COFF |
| 5 | Image allocation failure |
| 6 | Bounded read I/O failure |

File/text/allocation provider failures are otherwise propagated unchanged.
Failed queries do not publish their output. Successfully inspected data remains
untrusted input; launching a program is an explicit, separate operation.

The [binary-tool sample](../../programs/SH38_BINARY_TOOL/README.md) launches only
through existing `process.execute`, with a deadline, separate bounded streams,
structured arguments and a kill-on-close Job. It is not a security sandbox and
does not execute bytes within the compiler/evaluator.

See [`verify_sh38_binary.py`](../../compiler/selfhost/verify_sh38_binary.py) for
shared native/CLI-script endian, lifetime, hostile-input and metadata tests.
Bundling these new module paths remains the parent SH-38 integration task.

## Integration qualification

Disk-source tests against the verified SH-37 compiler (`61644524400f`) pass endian
access, 30 hostile fixtures, independent ownership, both maintained sample modes,
supervised child output/exit behavior, the actual compiler image, and a valid
16 MiB image. Stress regressions remain intentionally failing: native loop-body
`scope` cleanup retains successive image owners, while VM allocation accounting
does not credit freed bytes against its cumulative 32 MiB allowance. Native
function-return cleanup does release images. The parent compiler/runtime track
must resolve both regressions and register/bundle `system.binary` before this
module is qualified. No guard, deadline or stress case is relaxed to hide them.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.binary.Header"></a>

### `system.binary.Header`

```openc
export struct Header {
    u32 format;
    u16 machine;
    usize sections;
    u32 timestamp;
    u16 characteristics;
    u32 entry_rva;
    u64 image_base;
    usize section_table;
    usize header_bytes;
    u32 export_rva;
    u32 export_bytes;
    u32 import_rva;
    u32 import_bytes;
    usize import_libraries;
    usize exports;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.Header.format"></a>

### `system.binary.Header.format`

```openc
u32 format;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.machine"></a>

### `system.binary.Header.machine`

```openc
u16 machine;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.sections"></a>

### `system.binary.Header.sections`

```openc
usize sections;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.timestamp"></a>

### `system.binary.Header.timestamp`

```openc
u32 timestamp;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.characteristics"></a>

### `system.binary.Header.characteristics`

```openc
u16 characteristics;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.entry_rva"></a>

### `system.binary.Header.entry_rva`

```openc
u32 entry_rva;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.image_base"></a>

### `system.binary.Header.image_base`

```openc
u64 image_base;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.section_table"></a>

### `system.binary.Header.section_table`

```openc
usize section_table;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.header_bytes"></a>

### `system.binary.Header.header_bytes`

```openc
usize header_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.export_rva"></a>

### `system.binary.Header.export_rva`

```openc
u32 export_rva;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.export_bytes"></a>

### `system.binary.Header.export_bytes`

```openc
u32 export_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.import_rva"></a>

### `system.binary.Header.import_rva`

```openc
u32 import_rva;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.import_bytes"></a>

### `system.binary.Header.import_bytes`

```openc
u32 import_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.import_libraries"></a>

### `system.binary.Header.import_libraries`

```openc
usize import_libraries;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Header.exports"></a>

### `system.binary.Header.exports`

```openc
usize exports;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section"></a>

### `system.binary.Section`

```openc
export struct Section {
    text name;
    u32 virtual_address;
    u32 virtual_bytes;
    usize file_offset;
    usize file_bytes;
    u32 characteristics;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.Section.name"></a>

### `system.binary.Section.name`

```openc
text name;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section.virtual_address"></a>

### `system.binary.Section.virtual_address`

```openc
u32 virtual_address;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section.virtual_bytes"></a>

### `system.binary.Section.virtual_bytes`

```openc
u32 virtual_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section.file_offset"></a>

### `system.binary.Section.file_offset`

```openc
usize file_offset;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section.file_bytes"></a>

### `system.binary.Section.file_bytes`

```openc
usize file_bytes;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Section.characteristics"></a>

### `system.binary.Section.characteristics`

```openc
u32 characteristics;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Import"></a>

### `system.binary.Import`

```openc
export struct Import {
    text library;
    text name;
    bool by_ordinal;
    u16 ordinal;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.Import.library"></a>

### `system.binary.Import.library`

```openc
text library;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Import.name"></a>

### `system.binary.Import.name`

```openc
text name;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Import.by_ordinal"></a>

### `system.binary.Import.by_ordinal`

```openc
bool by_ordinal;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Import.ordinal"></a>

### `system.binary.Import.ordinal`

```openc
u16 ordinal;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Export"></a>

### `system.binary.Export`

```openc
export struct Export {
    text name;
    u32 ordinal;
    u32 address;
    bool present;
    text forwarder;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.Export.name"></a>

### `system.binary.Export.name`

```openc
text name;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Export.ordinal"></a>

### `system.binary.Export.ordinal`

```openc
u32 ordinal;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Export.address"></a>

### `system.binary.Export.address`

```openc
u32 address;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Export.present"></a>

### `system.binary.Export.present`

```openc
bool present;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Export.forwarder"></a>

### `system.binary.Export.forwarder`

```openc
text forwarder;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Image"></a>

### `system.binary.Image`

```openc
export resource Image {
    own ptr byte data;
    usize length;
    Header header;
}
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.Image.data"></a>

### `system.binary.Image.data`

```openc
own ptr byte data;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Image.length"></a>

### `system.binary.Image.length`

```openc
usize length;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.Image.header"></a>

### `system.binary.Image.header`

```openc
Header header;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.binary.read-u8"></a>

### `system.binary.read-u8`

```openc
export status read_u8(ref const memory.Bytes bytes, usize offset, out u8 result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.read-u16"></a>

### `system.binary.read-u16`

```openc
export status read_u16(ref const memory.Bytes bytes, usize offset, bool big_endian, out u16 result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.read-u32"></a>

### `system.binary.read-u32`

```openc
export status read_u32(ref const memory.Bytes bytes, usize offset, bool big_endian, out u32 result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.read-u64"></a>

### `system.binary.read-u64`

```openc
export status read_u64(ref const memory.Bytes bytes, usize offset, bool big_endian, out u64 result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.copy"></a>

### `system.binary.copy`

```openc
export status copy(ref const memory.Bytes bytes, usize offset, usize count, out memory.Bytes result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.inspect"></a>

### `system.binary.inspect`

```openc
export status inspect(ref const memory.Bytes bytes, out Image result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.load"></a>

### `system.binary.load`

```openc
export status load(text path, out Image result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.close"></a>

### `system.binary.close`

```openc
export void close(own Image image);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.header"></a>

### `system.binary.header`

```openc
export Header header(ref const Image image);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.rva-offset"></a>

### `system.binary.rva-offset`

```openc
export status rva_offset(ref const Image image, u32 address, usize count, out usize offset);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.section"></a>

### `system.binary.section`

```openc
export status section(ref const Image image, usize index, out Section result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.import-library"></a>

### `system.binary.import-library`

```openc
export status import_library(ref const Image image, usize index, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.import-symbol"></a>

### `system.binary.import-symbol`

```openc
export status import_symbol(ref const Image image, usize library_index, usize index, out Import result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.binary.export-symbol"></a>

### `system.binary.export-symbol`

```openc
export status export_symbol(ref const Image image, usize index, out Export result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
