# OpenC standard library

The six baseline `system.*` modules below are authored in OpenC `.p` source. Their public
surface contains **75 exported function declarations**, counting
`print` overloads separately, three resources (`File`, `Bytes`, `Directory`),
one metadata struct (`DirectoryEntry`) and eleven public fields.

SH-38 adds scripting, data/JSON, numeric, utility, live process, HTTP/network,
document and binary modules. Use the generated
[complete SH-38 API reference](../docs/sh38/generated/API_REFERENCE.md) for
their source-bound signatures, fields, ownership and finite limits. Counts
above describe the retained baseline only, not the enlarged library.

Start with the [language and API reference](../docs/REFERENCE.md) and
[capabilities and limits](../docs/CAPABILITIES.md). The
[Hosted specification](../standard/hosted/OpenC_Hosted_Current.md) defines the
minimum environment; these module references also identify current source
exports beyond that minimum.

| Module | Public functions | Reference | OpenC source |
| --- | ---: | --- | --- |
| `system.io` | 19 | [Console, redirected input and diagnostic output](system.io/README.md) | [io.p](system.io/source/io.p) |
| `system.file` | 18 | [Owned files, directories and metadata](system.file/README.md) | [file.p](system.file/source/file.p) |
| `system.memory` | 7 | [Owned byte buffers and byte operations](system.memory/README.md) | [memory.p](system.memory/source/memory.p) |
| `system.path` | 3 | [Lexical path operations](system.path/README.md) | [path.p](system.path/source/path.p) |
| `system.process` | 9 | [Arguments, environment and supervised execution](system.process/README.md) | [process.p](system.process/source/process.p) |
| `system.text` | 19 | [UTF conversion, search and numeric conversion](system.text/README.md) | [text.p](system.text/source/text.p) |

## Using the modules

Import the module, then use its short module name:

```c
import system.io;

i32 main() {
    io.println("Hello, world!");
    return 0;
}
```

[openc.project.json](openc.project.json) records the source module mapping.
Windows-specific modules have a separate [module overview](WINDOWS_MODULES.md);
consult the capabilities reference for the current supported target and delivery
modes.

## Ownership and failure

Check a returned `status` through `.ok` before reading its `out` values.
Operational failure does not publish an output owner. A checked runtime failure
(such as invalid argument indexing or allocator exhaustion) is distinct from a
returned failure status.

`ref` parameters borrow a value. `own` parameters consume an owner; release each
`File`, `Directory` or `Bytes` resource exactly once with its matching cleanup function.
Register no-fail cleanup with `scope` after successful acquisition. `flush` is
fallible and must be checked explicitly before closing when completion matters.
A `text` result is not a `Bytes` owner: its lifetime follows its producer's
contract, and arbitrary text storage must not be passed to `bytes_destroy`.

Only declarations marked `export` in these sources are enumerated as the public
module API here. `runtime_*` declarations, `oc_*` provider entry points, and
compiler/self-hosting helpers are implementation bridges. Compiler-recognized
intrinsic spellings do not automatically add source exports to this inventory.

## Scope of this reference

These pages describe the checked-in source and the Hosted contract. They do not
claim that every API, provider, or target has been execution-verified. Current
qualification evidence is tracked separately in
[SH-37 compiler/library qualification](../docs/SH37_QUALIFICATION.md) and
[SH-28 workbench qualification](../docs/SH28_QUALIFICATION.md). Historical provider and
bootstrap sources elsewhere in the repository are not the current `.p` module
entry points.

<!-- SH29-HOSTED-RECIPES -->

## Direct lookup and coverage

Each module page now contains one contract entry per overload/resource/field,
with stable anchors such as `system.io.print-i32`, `system.file.open-read`,
`system.memory.Bytes`, and `system.memory.Bytes.data`. Every entry explains
parameters, results/failures, ownership/encoding, target/execution modes and an
example. The [Hosted coverage map](../docs/reference/HOSTED_CONTRACT_COVERAGE.json)
joins all **75 functions, 3 resources, 1 struct and 11 fields** to their declarations and
README anchors. It records source identity and illustrative-example status;
explanatory coverage is not execution qualification.

## Status, ownership and mode recipes

A fallible call that publishes `out` values needs a stable local `status` and
an explicit success branch. Do not initialize the output first, overwrite a
pending proof carrier, inspect a failed output, or register cleanup before
acquisition. `scope` captures its arguments: keep a named live owner and register
its consuming no-fail cleanup only after `.ok` has been established.

The rules are in [Core status/out](../standard/core/OpenC_Core_Current.md#12-optional-values-status-and-recoverable-failure),
[ownership](../standard/core/OpenC_Core_Current.md#13-ownership-borrowing-and-lifetimes)
and [cleanup](../standard/core/OpenC_Core_Current.md#20-scope-actions-cleanup-and-termination).
For the minimum library contracts, see Hosted sections
[io](../standard/hosted/OpenC_Hosted_Current.md#3-systemio),
[memory](../standard/hosted/OpenC_Hosted_Current.md#4-systemmemory),
[file](../standard/hosted/OpenC_Hosted_Current.md#5-systemfile),
[path](../standard/hosted/OpenC_Hosted_Current.md#6-systempath),
[process](../standard/hosted/OpenC_Hosted_Current.md#7-systemprocess) and
[text](../standard/hosted/OpenC_Hosted_Current.md#8-systemtext).

Native executables use their own process and lifetime. Script/eval/REPL execute
checked module bodies through a bounded host session: allocations, files and
output have additional limits; arguments/location may refer to the script/host
rather than an independent executable. Reset/fault invalidates session state,
but does not undo file writes or external child effects. Read each API's mode
section and the [workbench limits](../docs/WORKBENCH.md). Numeric provider status
codes are not a portable replacement for `.ok` unless a specific contract says
otherwise.

## Recipes

These are complete **illustrative native programs** for direct lookup. They do
not, by themselves, claim same-candidate runtime qualification. The canonical
executable example set and its recorded results are maintained separately by
the SH-29 examples/verification work.

### Count scalars and bytes with checked access

```c
import system.io;
import system.text;
import system.memory;

i32 main() {
    text value = "A🙂";
    io.print(text.length(value)); io.println(" scalars");
    io.print(text.byte_length(value)); io.println(" bytes");
    u32 scalar;
    status found = text.scalar_at(value, 1, out scalar);
    if !found.ok { io.error("Missing scalar\n"); return 1; }
    io.print(scalar); io.println("");
    memory.Bytes encoded;
    status converted = text.encode_utf8(value, out encoded);
    if !converted.ok { return 2; }
    scope memory.bytes_destroy(encoded);
    text decoded;
    status valid = text.decode_utf8(encoded, out decoded);
    if !valid.ok { return 3; }
    if !text.equal(value, decoded) { return 4; }
    return 0;
}
```

Expected logical stdout: `2 scalars`, `5 bytes`, `128578`, each on its own
line. Accessing scalar index 2 would return a failed status; it would not publish
an output scalar. A grapheme containing a base and combining mark can have more
than one scalar even when it occupies one visual character.

### Copy a binary file with explicit acquisition and errors

```c
import system.io;
import system.file;
import system.memory;
import system.process;

unsafe i32 main() {
    if process.argument_count() != 2 {
        io.error("Expected source and destination paths\n"); return 1;
    }
    memory.Bytes bytes;
    status read = file.read_bytes(process.argument(0), out bytes);
    if !read.ok { io.error("Read failed\n"); return 2; }
    scope memory.bytes_destroy(bytes);
    status written = file.write_bytes(process.argument(1), bytes.data, bytes.length);
    if !written.ok { io.error("Write/flush failed; output may be partial\n"); return 3; }
    return 0;
}
```

Use two distinct paths: writing truncates the destination. This recipe copies
bytes without UTF-8 conversion, borrows the live buffer during the unsafe write,
and frees it on every later return path. It reads a whole file into memory;
provider/evaluator budgets still apply, and it is not an atomic replacement or
large-file streaming utility.

### Raw-buffer boundary for the current compiler provider

The ordinary recommendation is `file.read_bytes` plus `memory.bytes_destroy`.
The low-level export `read_bytes_raw` instead returns a pointer and a length;
its caller needs the exact provider allocator-release contract. The following
fragment is a complete **current-provider extension example**, not an additional
portable Hosted export or a promise for arbitrary foreign heaps:

```c
import system.io;
import system.file;
import system.memory;

unsafe i32 main() {
    ptr byte data; usize length;
    status read = file.read_bytes_raw("bytes.bin", out data, out length);
    if !read.ok { return 1; }
    scope memory.free(data); // current OpenC native/VM allocator extension
    io.print(length); io.println(" bytes");
    if length > 0 { io.print(cast(u8, *data)); io.println(""); }
    return 0;
}
```

Only release the returned owning base, once, and never its interior pointer.
The current native runtime recognizes the release extension in
[the runtime dispatch](../compiler/selfhost/source/backend_native_runtime_part2b.p);
the evaluator tracks the corresponding allocation in
[its Hosted bridge](../compiler/selfhost/source/sh28_eval_hosted.p).
This does not make `memory.free` a source export in `system.memory` or a general
foreign-allocator adapter.

## Language intrinsics and runtime-extension boundaries

The API catalog inventories explicit source exports. Language operations such
as `size_of`/`align_of` and checked/unsafe casts are specified by
[Core expressions](../standard/core/OpenC_Core_Current.md#7-expressions-and-conversions),
[typed storage and pointers](../standard/core/OpenC_Core_Current.md#14-typed-storage-raw-pointers-and-memory),
[unsafe obligations](../standard/core/OpenC_Core_Current.md#15-unsafe-code-and-safe-wrapper-obligations)
and [target rules](../standard/core/OpenC_Core_Current.md#21-target-model-and-portability).
The closed arithmetic intrinsic families `wrap_add`, `wrap_sub`, `wrap_mul`,
`saturating_add`, `saturating_sub` and `saturating_mul` have their own
[Core numeric contract](../standard/core/OpenC_Core_Current.md#19-exact-numeric-execution);
they are not missing `system.*` exports.

Compiler-recognized runtime spellings such as `memory.alloc/free`, unchecked
text bridges and internal cache helpers must not be inferred to be new portable
Hosted APIs from their use inside the compiler. Public resource allocation is
`memory.allocate`; public checked byte/text conversion is `decode_utf8` and
`encode_utf8`. Where a current-provider extension is used above it is labelled
and linked to the implementation, rather than inventing an extra normative
signature. External/raw allocation adapters must satisfy
[Native ownership/lifetime](../standard/native/OpenC_Native_Current.md#4-ownership-and-lifetime)
and [encoding/string](../standard/native/OpenC_Native_Current.md#5-text-and-strings)
contracts, in addition to Core pointer provenance, extent and lifetime rules.
