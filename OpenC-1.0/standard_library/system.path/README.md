# `system.path`

Provides lexical path operations and an explicit Windows native-path adapter.

SH-39 adds checked `parts` and `PathParts` (`directory`, `filename`, `stem`,
`extension`). See the [foundation contracts and native test
evidence](../../docs/sh39/filesystem.md#generator-text-and-path-primitives).

[OpenC source](source/path.p) · [Library index](../README.md) · [Full reference](../../docs/REFERENCE.md) · [Capabilities](../../docs/CAPABILITIES.md) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

## Public functions (5)

Signatures below are the current source `export` declarations. Import with
`import system.path;` and call through `path.…`.

| Signature | Behavior |
| --- | --- |
| `export status join(text left, text right, out memory.Bytes bytes)` | Join path components into a new owned UTF-8 byte buffer. |
| `export bool is_absolute(text value)` | Test lexical rooted/absolute syntax for the target. |
| `export text normalize(text value)` | Normalize Windows path components lexically; return text. |
| `export status native(text value, out memory.Bytes result)` | Resolve supported Windows paths into owned, NUL-terminated extended UTF-16 for filesystem APIs. |
| `export status parts(text value, out PathParts result)` | Split a checked lexical path into directory, filename, stem and extension. |

## Contracts and boundaries

`native` is the Windows filesystem adapter, not a general string encoder or a
command-line converter. Absolute drive and UNC paths, explicit extended drive
and UNC paths, ordinary current-directory-relative paths and current-drive-rooted
paths are supported. It normalizes dot components before adding `\\?\` or
`\\?\UNC\`, converts separators and encodes UTF-16. Empty input, embedded NUL,
unsupported device namespaces, drive-relative `C:relative` syntax, invalid UTF-8
and results exceeding 32,767 UTF-16 units including the terminator fail with
nonzero status. Use an absolute drive path instead of drive-relative syntax.
Check status before accessing the output and release it with
`memory.bytes_destroy`. Relative resolution reads the process current directory;
none of these operations proves existence, resolves links or changes Windows
registry settings.

`system.file` uses this adapter for long filesystem paths. Its normal short-path
behavior remains unchanged. It does not apply extended-path syntax to executable
arguments, window titles, environment variable names or other non-path strings.

`join` returns a new owned `memory.Bytes` buffer, not `text`. Check its status
and release the buffer with `memory.bytes_destroy`. An absolute right operand
replaces the left; otherwise the provider joins the components with the target
separator. Joining does not prove that the result exists. Use `normalize` when
explicit dot-component normalization is needed; `join` is not a filesystem
canonicalization operation.

`is_absolute` is target-lexical. The current Windows provider accepts leading
`/` or `\` as rooted paths, including UNC spellings, and a drive prefix followed
by a separator. `C:relative` is not absolute. A rooted path without a drive still
depends on Windows drive context when used for actual I/O.

`normalize` is an additional current source export beyond the Hosted 1.0
minimum. It accepts both separators and emits `/`, removes `.` components,
resolves `..` against ordinary preceding components, retains leading relative
parents, and prevents rooted paths from ascending above their root. UNC
server/share components are protected. It preserves component UTF-8 spelling;
it does not resolve links, case, drive context, or file existence.

The result is immutable text; the temporary `Bytes` buffer is cleaned up inside
`normalize`. It returns empty text on a returned allocation/UTF-8 decoding
failure; a checked allocator failure can still terminate through the provider.
Empty input normally normalizes to `.`.

| Input | Result |
| --- | --- |
| `alpha/../beta` | `beta` |
| `../../alpha` | `../../alpha` |
| `alpha\./beta\..\世界` | `alpha/世界` |
| `C:/alpha/../beta` | `C:/beta` |
| `C:alpha/../beta` | `C:beta` |
| `//server/share/../alpha` | `//server/share/alpha` |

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

<a id="system.path.join"></a>

## `system.path.join`

```c
export status join(text left, text right, out memory.Bytes bytes);
```

### Parameters

`left`: base path. `right`: appended component, or an absolute/rooted right operand replacing the base. `bytes`: uninitialized output for independent UTF-8 path bytes.

### Results and failures

Success publishes one Bytes owner. Provider allocation/representation failure may fail. No existence/access check or full dot/symlink/case canonicalization is performed. Empty components are valid.

### Ownership and encoding

Borrows input texts, creates an owned byte buffer. Destroy it after optional decode_utf8. Public length excludes any implementation terminator. This is the exported status/out API, not a compiler shortcut returning text.

### Target and execution modes

Current target: Windows x64 Hosted. These operations are lexical and do not read the filesystem. The evaluator executes public module bodies and bridges their runtime leaves. A lexical path operation is not an existence, permission, symlink, or security check.

### Example

```c
memory.Bytes bytes;
status joined = path.join("data", "input.txt", out bytes);
if !joined.ok { return 1; }
scope memory.bytes_destroy(bytes);
text name;
status decoded = text.decode_utf8(bytes, out name);
if !decoded.ok { return 2; }
io.println(name);
```

[Module source](source/path.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.path.is-absolute"></a>

## `system.path.is-absolute`

```c
export bool is_absolute(text value);
```

### Parameters

`value`: UTF-8 path spelling, tested without filesystem lookup.

### Results and failures

Returns bool, no status. Current Windows provider recognizes leading slash/backslash and drive-letter/colon/separator roots. Empty text and C:relative are false. Rooted-without-drive is not the same as a fully qualified drive path.

### Ownership and encoding

Borrows text only, with no result owner or encoding conversion. Does not authorize a path, prevent traversal, resolve links or prove existence.

### Target and execution modes

Current target: Windows x64 Hosted. These operations are lexical and do not read the filesystem. The evaluator executes public module bodies and bridges their runtime leaves. A lexical path operation is not an existence, permission, symlink, or security check.

### Example

```c
io.print(path.is_absolute("C:/data")); io.println(""); // true
io.print(path.is_absolute("C:data")); io.println("");  // false
```

[Module source](source/path.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)

<a id="system.path.normalize"></a>

## `system.path.normalize`

```c
export text normalize(text value);
```

### Parameters

`value`: UTF-8 path spelling using either slash or backslash separators.

### Results and failures

Returns normalized immutable text; empty input normally becomes a dot. Removes dot components, resolves parents against ordinary components, retains leading relative parents, protects rooted/UNC server-share prefixes, and emits /. Empty text signals a returned allocation/decode failure; checked allocation failure may still stop execution.

### Ownership and encoding

Copies component UTF-8 through temporary Bytes then checked decode; temporary buffer is cleaned up internally. No filesystem, link, case or drive-context resolution. A normalized path is not a security guarantee.

### Target and execution modes

Current target: Windows x64 Hosted. These operations are lexical and do not read the filesystem. The evaluator executes public module bodies and bridges their runtime leaves. A lexical path operation is not an existence, permission, symlink, or security check.

### Example

```c
io.println(path.normalize("C:/work/../data/./report.txt"));
// C:/data/report.txt
io.println(path.normalize("../../data")); // ../../data
```

[Module source](source/path.p) · [Hosted contract](../../standard/hosted/OpenC_Hosted_Current.md)
