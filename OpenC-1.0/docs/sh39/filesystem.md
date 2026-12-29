# SH-39 filesystem, text, and streaming foundation

This is an implemented foundation, not SH-39 completion or release qualification.
All implementation is OpenC in the existing `system.file`, `system.path`, and
`system.text` disk modules. There is no shell, Python, PowerShell, batch, helper
executable, or additional runtime dependency in these APIs. Existing entry
points, status/out conventions, resource layouts, and whole-file limits remain
unchanged. No generated contracts, SDK catalog, or global projects are edited.

## Integration boundary

**New Win32 imports required: zero.** `SetFilePointerEx` is the only newly
declared external in this patch and is already in the approved native scalar
import set. Its declaration is `(usize, i64, ptr u64, u32) -> i32`.
Everything else reuses existing module imports. No import-cache expansion is
needed for this foundation. Native fixture builds run independently in parallel;
no concurrent compiler self-build is performed.

The single self-contained EXE goal remains **12 MiB**. **20 MiB is a redesign
warning, not a new target.** These library fixture results do not establish the
size, full embedded-resource production, or closure of the parent compiler.

## Source membership and legacy compatibility

Only the SH-39 additions are split into three additional sources in the same
`system.file` module. `source/file.p` is byte-for-byte the 20,045-byte baseline
at `2c1f168`, SHA-256
`97980c50d1e78ea31d601b5bc82a51db74b6d502d58158b502b1d6d68a24c896`.
Its old APIs and source path remain usable by legacy explicitly mapped projects.
No public API was renamed or moved to another module.

Projects using the new APIs need this complete module membership (relative to
`standard_library/openc.project.json`):

```json
"system.file": [
  "system.file/source/file.p",
  "system.file/source/stream_fs.p",
  "system.file/source/tree_fs.p",
  "system.file/source/walk_fs.p"
]
```

`stream_fs.p` contains chunk I/O, seek, and `Lines`; `tree_fs.p` contains
temporary directories and guarded tree mutation; `walk_fs.p` contains walk and
glob. Each new source declares its own memory/text imports. They reuse private
helpers and the existing Win32 declarations in the same module. This requires
the parent's cross-source internal-FFI fix, exercised by the split fixture run.

The parent owns the SDK project registration and native `tool resources`
regeneration/check. The native producer reads the SDK project, checks registered
source membership, and regenerates embedded SDK/index/digest data; adding files
without updating that project is not complete embedded integration. Explicit
test projects using new APIs must likewise list all four sources. Projects
derived from the SDK registry inherit the list after its update. The retained
SH-37/38 gate project deliberately lists only the legacy file source and uses
only legacy APIs; it is not evidence that the new three sources were embedded.
No global project or generated resource has been changed by this split.

## Streaming files

| API | Contract |
| --- | --- |
| `status read_chunk(ref File file, ref memory.Bytes buffer, out usize received)` | Read at the current cursor into an existing buffer. Capacity must be 1..1,048,576 bytes. Success publishes a count at most the capacity; zero means EOF, and short reads are valid. Buffer length is not changed. |
| `status write_chunk(ref File file, ref const memory.Bytes buffer, usize count)` | Write exactly the first `count` bytes, retrying short writes. `count` must be at most both buffer length and 1,048,576. Zero is a valid no-op on a live file. No implicit flush or close. |
| `status seek(ref File file, i64 offset, u32 origin, out u64 position)` | Origins 0, 1, 2 mean beginning, current cursor, end. Absolute negative offsets and invalid origins fail before I/O. Other invalid positions fail through Windows. Publishes the absolute position only on success. |

Use the existing `open_read`, `open_write`, `temporary`, `flush`, and consuming
`close`. `open_write(path, false, ...)` retains its existing append-position
behavior; an explicit seek can subsequently position that writer. Access rights
are checked by Windows. `temporary` produces a read/write file as before.
File handles are borrowed, never copied or consumed by chunk/seek calls.

On failure, no count/position output is published. A read may have changed the
buffer; a write may already have changed the file. There is no rollback.
Explicitly check `flush` before no-fail `close` when completion matters.

The native test streams **17,825,792 bytes (17 MiB)** using one 65,536-byte
buffer, seeks backward from EOF, checks short reads, and checks repeated EOF.
It does not raise or remove the public scripting `readBytes` 16 MiB ceiling or
the evaluator's 32 MiB heap constraint. Whole-file operations retain their
provider-specific behavior. Streaming bounds each buffer, not the total file.

## Incremental UTF-8 lines

```openc
status open_lines(text path, usize chunk_bytes, usize line_limit, out Lines result);
status next_line(ref Lines lines, out text result);
void close_lines(own Lines lines);
```

`Lines` owns one independent read handle and working allocation. Register
`scope file.close_lines(lines)` after proving open success. Do not copy owners,
modify their implementation fields, or close their raw handles externally.
`chunk_bytes` is 1..1,048,576; `line_limit` is 0..1,048,576 UTF-8 bytes.
The working allocation is `chunk_bytes + line_limit + 1`; the extra byte permits
an exact-limit CRLF line. A returned line also uses a bounded temporary decode
buffer. Returned immutable text follows the existing text provider's lifetime;
this API does not introduce text reclamation or promise constant total memory
when callers/provider storage retain every returned line.

LF terminates a line. One immediately preceding CR is removed only for CRLF.
Empty lines are returned successfully. A final unterminated line is returned
once; a lone final CR is data. Empty files and repeated EOF return status 1
without an output. A trailing LF does not invent another empty line. A BOM is
preserved as content. No locale conversion is performed.

UTF-8 scalars and CRLF may span any number of input chunks, including one-byte
chunks. Each complete line is strictly decoded before publication. Malformed
or EOF-truncated UTF-8 returns 3. Line-limit failure returns 2. Either error
makes the reader terminal; subsequent calls return 2. I/O errors also make it
terminal. Previously returned lines are independent of buffer reuse. The
path-based reader is synchronous; it is not a timeout/cancellation abstraction
for arbitrary devices or pipes.

## Walk and glob

```openc
status open_walk(text root, usize max_depth, usize entry_limit, out Walk result);
status next_walk(ref Walk walk, out WalkEntry result);
status next_glob(ref Walk walk, text pattern, out WalkEntry result);
void close_walk(own Walk walk);
status glob_match(text pattern, text value, out bool matched);
```

`WalkEntry` contains `text relative_path`, `DirectoryEntry entry`, and
`usize depth`. Entries directly below the root have depth 0. Relative paths
use `/`. Traversal is depth-first and preorder, preserving unspecified Windows
directory order rather than sorting or materializing the tree. Directory
entries are returned as well as file entries. Reparse-point entries are
reported through `entry.is_symlink` and **never descended into**. A reparse-point
root is rejected. Dot entries are skipped; ambiguous/reserved component names
fail conservatively rather than being followed.

Depth is 0..64; entry limit is 1..1,000,000. The owner uses at most
`608 * (max_depth + 1)` bytes of enumeration state and one search handle per
active level. A directory can be returned at the depth limit, but attempting
to descend on the next call returns 2, rather than silently truncating the
walk. Entry limits count all visited entries, including nonmatching glob
entries. Exact exhaustion of an otherwise complete walk succeeds with EOF.
EOF returns 1; operational/limit failures are terminal and repeat their status.
`close_walk` consumes the owner and closes all active levels, including after
early exit or failure. Callers must still close after EOF.

Globs are case-sensitive, use `/`, and have no shell expansion, escaping,
character classes, or brace expansion. `*` matches within one component;
`?` matches one Unicode scalar other than `/`; `**` can cross separators;
`**/` matches zero or more directory prefixes. Thus `**/*.p` also matches
`main.p`. Empty patterns match only empty values. Pattern and value bounds are
1,024 and 16,000 UTF-8 bytes; empty inputs are allowed. NUL and backslash in a
pattern return 2. `glob_match` returns success plus `false` for a nonmatch.
Its two-row dynamic program uses `2 * (value_bytes + 1)` bytes, no recursive
backtracking, and work proportional to pattern bytes times value bytes.
`next_glob` advances the same `Walk` until a match or terminal status. Invalid
patterns are rejected before advancing it. Filtering is not directory pruning.

## Temporary directories and guarded tree mutation

```openc
status temporary_directory(text parent, out text result);
status create_directories(text root, text relative);
status remove_tree(text root, text relative, usize max_depth, usize entry_limit);
```

`temporary_directory` exclusively creates a directory below an explicit existing
non-reparse parent. PID/tick/counter names are collision-retried up to 32 times;
they are not secret or random. Existing directories are never adopted or
removed. This returns a path, not an auto-deleting resource. No environment
variable or system temporary-directory import is required.

Tree operations take an explicit **trusted root** and a nonempty relative
descendant, never the root itself. Both separators are recognized. Relative
paths reject empty, dot, parent, rooted, drive, stream, wildcard, control,
trailing-space/dot, and DOS-device components (including console aliases and
superscript COM/LPT digits). Paths/components are validated before creation.
At most 64 relative components and 16,000 bytes per resulting path are allowed.

`create_directories` checks each existing component and creates missing ones;
existing ordinary directories are success. Roots, ancestors, and newly created
components are checked for directory/reparse attributes. Partial creation on an
I/O failure is possible; it is not a transaction.

`remove_tree` checks ancestors under the root, rejects every encountered reparse
point, and removes only the named descendant. It also accepts ordinary leaf
files. Depth 0 means the target itself; depth and entry limits are 0..64 and
1..1,000,000, counting the target and its descendants. Limit/I/O failure may
leave a partially removed tree. Links are rejected, not removed implicitly;
the existing explicit leaf `remove` remains available to deliberate callers.

**Concurrency boundary:** these guards prevent lexical escapes and observed
reparse traversal, but are not a handle-relative filesystem sandbox. The root
and its ancestors must be trusted, and no other actor may replace components
during the operation. Path validation followed by path-based Win32 calls has a
TOCTOU window against hostile concurrent mutation. Race-resistant containment
would require separately designed handle-relative operations/backend support;
it is not claimed here. The ordinary `remove`, `rename`, and other existing
path APIs are not silently redefined as sandboxed.

## Generator text and path primitives

| API | Contract |
| --- | --- |
| `bool starts_with(text value, text prefix)` | Exact UTF-8 prefix; empty prefix matches. |
| `bool ends_with(text value, text suffix)` | Exact UTF-8 suffix; empty suffix matches. |
| `status slice_bytes(text value, usize start, usize end, out text result)` | Byte offsets, end-exclusive. Bounds, output ceiling 1 MiB, and strict UTF-8 validation prevent publishing split scalars. Existing scalar-indexed `slice` is unchanged. |
| `status strip_prefix(text value, text prefix, out text result)` | Strip once; status 1 with no output when absent. |
| `status strip_suffix(text value, text suffix, out text result)` | Strip once; status 1 with no output when absent. |
| `status replace_all(text value, text needle, text replacement, usize byte_limit, out text result)` | Exact, nonoverlapping, left-to-right replacement. Empty needle is invalid (2); empty replacement deletes. Output size is preflighted before allocation, including unchanged bytes. `byte_limit` is 0..1,048,576; overflow/limit failure returns 2 without publishing text. |
| `status parts(text value, out PathParts result)` | Lexically normalize a nonempty path of at most 16,000 bytes and return `directory`, `filename`, `stem`, `extension` as text. No filesystem access. |

`parts` is in `system.path`; all other rows are in `system.text`. Extensions
include the last dot; a leading dot alone does not make an extension.
`world.gen.p` has stem `world.gen` and extension `.p`; `.gitignore` has no
extension. Directory-less files use `.`. Drive and UNC share roots have an
empty filename/stem/extension; drive-relative paths remain drive-relative.
Incomplete UNC roots fail. Trailing separators follow the existing lexical
normalizer's behavior. None of these operations performs case folding, Unicode
normalization, link resolution, or shell parsing.

All new status/out APIs publish outputs only on success. Status 2 means invalid
arguments or a documented bound; file OS errors use the existing `1000 +
GetLastError()` mapping (with the existing overflow fallback). Underlying
whole-file/text providers retain their own status domains. Allocation follows
the current provider's behavior, including fatal native allocation-budget
failures where already applicable.

## Executed evidence

The original, pre-split run used
`build-output/z28/sh38/closure-10/bootstrap/candidate/stage20/openc.exe`.
SHA-256: `96f9983e266ad16ef5ba70aac8de1b1c2785aa9f50c56bb90bd70912b4a2e5e7`.
Baseline HEAD: `2c1f168`, with these disk-module changes. Each fixture is built
as a native Windows x64 project, not evaluated through the VM or script prelude.

| Fixture in `tests/sh39/filesystem/` | Observed result |
| --- | --- |
| `text_path.p` | Native build 0, run 0: Unicode replacement, overlap/deletion/limits, prefix/suffix, byte-boundary rejection, drive/UNC/dotfile parts. |
| `stream.p` | Native build 0, run 0: 17 MiB file through 64 KiB buffer, seek/tell, short read, repeated EOF, invalid origin/negative absolute seek/write bounds. |
| `lines.p` | Native build 0, run 0: one-byte UTF-8/CRLF chunks, exact byte cap, blank/final lines, EOF, oversized line, malformed and EOF-truncated UTF-8, terminal errors, retained text, empty file. |
| `glob.p` | Native build 0, run 0: zero-directory `**/`, recursive/component distinction, scalar `?`, multiple stars, empty matches, rejected backslash pattern. |
| `tree.p` | Native build 0, run 0: exclusive temp directory, nested Unicode mkdir, six-entry walk, recursive glob, escape/alias refusal, depth failure, recursive removal. |
| `boundaries.p` | Native build 0, run 0: empty walk/repeated EOF, depth/entry terminal state, owner early close, invalid limits/paths/closed files/zero and oversized chunks, device aliases. |
| `reparse.p` | Native build 0, run 0: actual Windows junction reported but not followed; mutation through link/ancestor rejected; external sentinel unchanged. |
| `generator.p` | Native build 0, run 0: real recursive template generation using glob, path parts, one-byte incremental lines, token replacement, staged chunk writes, flush/close, and publication by rename; both generated outputs checked byte-for-byte through text reads. |

The reparse fixture takes one argument: a fixture directory containing a
`linked` junction to another directory with `sentinel.txt` containing exactly
`untouched`. Its setup is test infrastructure, not an API implementation.
Other fixtures require only a writable current directory and clean up their
own uniquely named files/directories through the public OpenC APIs.

Ephemeral fixture projects and native artifacts are under
`%TEMP%/openc-sh39-filesystem-4ca4b316b2e14b7bb260f6190a0cf3b6/`.
Each project maps `app.main` to the corresponding absolute fixture source and
maps `system.file`, `system.io`, `system.memory`, `system.path`, and
`system.text` to the repository's existing `source/<module>.p` disk files.
`reparse` additionally maps `system.process`. Reproduce with
`openc build --project=<fixture.json> --output=<fixture.exe> --no-cache`, then
execute the resulting console EXE (pass the junction fixture root to reparse).
No tracked project or test manifest was added or changed.
`evidence.json`, per-fixture `.build.log`/`.run.log`, and compiler-produced
`.exe.build.json` records in that artifact directory retain hashes, results,
and native backend/no-external-tool evidence for this run.

Remaining integration work belongs to the parent: one brokered compiler build,
full embedded-resource producer adoption, API-contract generation, VM/execution
mode qualification, final size evidence, and wider SH-39 closure. No claims are
made for those from these native fixtures alone.

### Split-source rerun

All eight native fixtures also build and pass with explicit four-source
`system.file` membership on `build-output/z28/sh39/initial/openc-live1.exe`,
SHA-256 `73831e9a3059cfb8f614c2cfacfc0353cb2351dbb90bcc2dbcd739d21ebf6204`.
Artifacts are in
`%TEMP%/openc-sh39-fs-split-6f62eb6d05414406bfdf9793c07ff91d/`.
The stream again covers 17,825,792 bytes, and the junction sentinel remains
unchanged. The boundary fixture's unexpected-success branches now close any
acquired owner before failing, satisfying the newer ownership checker without
changing the expected status-2 assertions. Its first rejected build remains
separate from the corrected passing build/run.

The subsequent all-tracks rerun also builds and passes all eight fixtures with
those same explicit four-source disk projects. Compiler:
`build-output/z28/sh39/initial/openc-all-tracks.exe`, SHA-256
`f7a9aa9c42d03707f4322a806716b50542f711da6e18c7a3b19a46a892148b3a`.
Each build and run exits 0. Per-fixture logs, native backend build reports,
source/project hashes, and `evidence.json` are under the split artifact
directory's `all-tracks/` child. The image is 13,980,160 bytes, above the 12 MiB
goal but below the 20 MiB redesign warning; these functional passes do not
qualify its size or SH-39 overall.

This verifies native cross-source linkage and preserved API behavior. It does
not measure an embedded post-registration image or claim a startup improvement;
the parent's independent compact ownership/out-proof analysis removed the
reported quadratic startup blocker without relying on this optional split.
