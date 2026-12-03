# SH-28 content integration

API frozen for the parallel integration stream:

- `unsafe status sh28_content_read(text logical_path, out text contents)` returns
  process-owned read-only UTF-8. Never free or mutate it. Views remain valid until
  process exit; each resource is decoded once, then shared by all projects.
- Status codes: 0 success, 1 unknown resource, 2 malformed logical path,
  3 corrupt/over-limit bundle, 4 cache runtime unavailable.
- `unsafe i32 sh28_new_command()` reads `process.argument(1)` as destination and
  `--template=console|window|script`. It refuses an existing destination.
- `sh28_content_module_path(text module)` returns a canonical virtual module
  source path, or empty text if the module is outside the embedded surface.
- `sh28_content_read_source(path, out text)` and `sh28_content_read_source_cached`
  dispatch explicit virtual paths and otherwise forward to normal/cached disk
  reads, preserving the Core status-carrier flow rules. Use direct status
  initialization at call sites; assigning a status carrier conditionally is
  rejected with OPENC-OUT-CARRIER-001.
- The script starter contains `task.p` (ordered script statements) as well as
  `main.p` (native project entry), so both script execution and native build work.

Native hooks (implemented by the cache emitter; main integrates dispatch):

```
unsafe ptr byte sh28_content_cache_acquire()
unsafe void sh28_content_cache_release()
```

Acquire returns a locked process-static, initially zero table of **128 entries,
16 bytes each (2,048 bytes total), aligned to 8 bytes** on Windows x64.
Each entry is `{usize data; usize length;}` at `id*16` and `id*16+8`.
Release unlocks. The same lock protects initialization/publication and subsequent
lookups; acquire/release must work across compiler worker threads. Keep both hooks
as intrinsic roots. OpenC fallback bodies return null / do nothing, intentionally
causing status 4 rather than silently leaking allocations on an older compiler.
Null from acquire means no lock is held, so the caller does not release it.
Decoded storage uses the existing memory.alloc/d_buffer_create allocator;
publication makes it process-owned and the caller must not free it. The current
total is 329,551 content bytes plus 19 NUL terminators (allocator overhead is
separate). The hard bundle bound is 1 MiB plus at most 128 NUL terminators.
No filesystem read intrinsic needs changing. No decoder or compression DLL needed.

## Cache emitter and data layout (implemented)

`source/sh28_content_backend.p` provides
`unsafe bool sh28_content_native_intrinsic(ref IrContext, ref DCompilerCallSpan,
ref NativeFunction, usize instruction, usize result)`. Main adds the dispatch call
inside native_compiler_intrinsic; the content stream has not edited that dispatcher.

Inventory of existing canonical data slots: 0 SHA resolver; 8 TLS; 16 argument
snapshot; 24 image anchor; 32 tracked heap payload bytes; 40 file cache; 48 path
cache; 56/64 file-cache hit/miss counters; 72/80 path-cache hit/miss counters;
88 fatal-output scratch. They occupy bytes 0..95 without spare space.

New slots: **96 table pointer; 104 qword lock; 112..127 reserved zero**.
The lock uses LOCK CMPXCHG with PAUSE retries and an aligned release store on
x86-64. The table allocation runs under the lock through the existing tracked
zeroing allocator, so only one 2,048-byte table can be published per PE image.
The allocation has 16-byte alignment (exceeding the 8-byte contract), is bounded
and process-owned. Fatal allocator failures terminate the process; every ordinary
return from sh28_content_read releases the lock. The lock is nonrecursive.

Exact existing-source reservation changes, all 96 -> 128:

- backend_native_image.p: `.data` virtual size.
- backend_coff_writer.p: data buffer capacity, data padding, shared-data relocation
  upper bound (and matching comment).
- backend_coff_link.p: strict object data size, shared-data relocation upper bound,
  output PE `.data` virtual size (and matching comment).

The older standalone PE substrate probe has an independent layout and is unchanged.
Restricted old 96-byte module objects are intentionally rejected by the new
128-byte reader; regenerate cache objects with the candidate compiler.

`verify_sh28_content_cache.py` freezes the verified platform bootstrap input,
copies only the three reservation changes plus the new cache emitter, and adds a
dispatch call only in its private snapshot. It proves exact Stage 2/3 closure and
the following results (build-output/z28/content-cache/cache-result.json):

- Cache/platform-only test compiler: 8,259,584 bytes, Stage 2/3 SHA-256
  `7b75100958e4eb599a5345650b8dc2472b85ff28d752ccfc1258e31a1ef297b7`.
  This is not a complete shipping candidate.
- 16 racing DLL threads, 4,096 first-call increments, one aligned table allocation.
- Concurrent publication/read of all 19 resources with stable pointer identity.
- Exact live payload bytes after loading all resources: 327,164.
- Corrupt-cache status-3 path releases its lock and permits successful retry.
- Both native PE and restricted module-COFF-linked EXEs run copied alone.
- Existing COFF relocation-target regression: repeated-target success plus five
  authenticated corruptions rejected. Existing bounded-reader regression: all
  three pre-allocation bound cases passed.
`sh28_template_create_directory` is now implemented through the shared
sh28_platform_library_open/symbol/call/utf16/word bridge. It calls CreateDirectoryW
and fails on ERROR_ALREADY_EXISTS (the existing cli_file_create_directory treats
that as success). No separate template intrinsic is needed. This preserves the
no-clobber contract even for empty destinations. The provider never writes or
extracts resources; only the explicit `new` command writes user project files.
The shared library_open and symbol APIs now return `status`; the template uses
assigned status carriers and `.ok`. Shared platform status/out fixes have landed.

Shared source write reservation: **project_manifest.p and cli_project_workflow.p**. Preserve explicit
`@openc/` paths before filesystem joining; read them through the content API.
Main owns cli.p, main_driver.p, sh28_driver.p, native runtime and project/build
integration. Source builder should include source/sh28*.p.

Namespace and precedence: canonical case-sensitive forward-slash `@openc/` paths
only; reject empty components, dot/parent components, backslashes, colon and NUL.
Explicit project module definitions win. Disk paths remain disk paths, even when
missing. Explicit virtual paths never consult disk or a companion directory.
Help and rule lookups should call the provider with the exact packaged logical
paths, replacing the executable-directory lookups in cli_explain. The generated
manifest records all paths and limits. Nothing is extracted on read.

cli_project_workflow.p hashes provider contents and logical names, and validates
but skips embedded sources for both format checks and writes. Other format entry
points must reject writes to virtual paths.
The ordinary native source/check/build path already uses project_read_source_record.

Embedded Windows surface for the window template: windows.foundation and
windows.window. Their windows.raw imports are existing compiler builtin modules,
so the multi-megabyte WinMD comment dumps are deliberately not packaged. The
starter is a native message-box window using existing Hosted/Windows backend
module interfaces; a full custom GUI event loop is outside this template's contract.

## Integration verification status

The original qualified compiler could not link the window starter. The separate
Windows stream has since supplied the friendly Windows bridges and passed its
isolated copied-alone starter/helper checks; see
build-output/z28/windows-backend/result.json. The content stream did not edit
sh28_windows_backend.p or its runtime dispatcher.

The main agent identified the initial Stage-1 exit-70 trap as allocation denial
under the unchanged 256 MiB job cap and supplied a compact seed. The full merged
`combined-sixth` bootstrap then passed all three stages under 256/64 MiB limits,
with exact Stage 2/3 closure. Stage 3 is 9,593,856 bytes; SHA-256
`2fcd83a541f3dafc471797cad53271c78fafcfec70e08bf7fc45ab1a2bd2bcde`.
The content stream used that guarded Stage 3, not any uncapped artifact.

Guarded full-compiler cache proof passes at
build-output/z28/content-cache-full-sixth/cache-result.json, including 16 threads,
all 19 resources, exact 327,164 live payload bytes and copied-alone PE/COFF runs.
The combined-sixth copied-alone CLI/template test passed creation/no-clobber/
check/hash/build/format for all three templates, actual script execution,
explicit module override, invalid virtual-path rejection and independent
generated console/script/override execution. That older snapshot failed only
because cli_explain still read its rule index beside the executable. Main has
since replaced both rule-index/NATIVE_PLAN reads with embedded-provider calls;
the newer content-help-full build and complete gate pass (see below).
Detailed command/guard evidence is under
build-output/z28/content-standalone-sixth-templates/content-standalone-result.json.

The cache verifier accepts `--compiler CANDIDATE.exe --source-root FROZEN/source`
and records guarded command results with 256 MiB private / 64 MiB working-set
ceilings. Its external-compiler mode does not claim Stage closure. The independent
focused cache/compiler closure above excludes the UI/evaluator and remains
component evidence, not full-product qualification.

## Source release inventory integration

The SH-28 source and supporting file presence is registered in the source
completeness contract and generated inventory/report. The explicit
SH28_SOURCE_RELEASE_ADDITIONS.tsv lists the required SH-28/bundle-input paths.
The list is refreshed when new authored SH-28 verification files appear; the
verifier reports exactly which paths remain absent from the canonical plan.
Main owns merging the entries and updating the canonical project and workflow.
`verify_sh28_source_inventory.py --require-plan` fails until that integration is
complete. Structural inventory PASS does not certify execution or publication.

Content checks already passed: deterministic regeneration, 125 Python codec
vectors, nine malformed-stream rejection vectors, parse of all content/template
sources, and an independently copied 191,488-byte native decoder that checks
all 19 resource SHA-256 digests plus malformed streams/path names. Evidence:
build-output/sh28-content-verification/content-result.json.

Current bundle totals after the offline-help update: 329,551 decoded bytes;
49,120 compressed bytes; 98,240
hexadecimal literal bytes. Every generated resource is stored exactly once.
Bundle SHA-256 identity:
`15affdbec5be95179e92bf30c6f45ecaee5f681d04d0cf01ed92cb62abd3a6e7`.
The help documents source-file/project commands, multiline REPL/session commands,
both UI entry paths and implemented shared keys/commands, session export, template
contents, and virtual-resource precedence. Regeneration, codec rejection and the
copied-alone 198,144-byte native decoder passed against this updated bundle;
evidence: build-output/z28/content-help-update/content-result.json. Earlier
combined-sixth component evidence above identifies the previous frozen bundle.

The updated full frozen build at build-output/z28/content-help-full passed three
guarded stages and exact Stage 2/3 closure. Stage 3 is 9,581,056 bytes, SHA-256
`3a2513c72dbb0cf45b0f3f129570652a3703a28caa39f9472bc43373691025dd`.
The copied-alone CLI/template/content gate now passes, including embedded rule
explanation and unknown-rule rejection:
build-output/z28/content-help-standalone/content-standalone-result.json.
The guarded full-compiler cache gate also passes with 331,618 live payload bytes:
build-output/z28/content-help-cache/cache-result.json. Interactive GUI window
execution remains a separate UI gate and is not inferred from template builds.

The requested combined-seventh Stage 3 was also tested directly: 9,566,720 bytes,
SHA-256 `188de37809e7a3f910615670d73b9bf4424188775e542746aea2e02e119b2373`.
Its copied-alone content/templates/explain gate passes at
build-output/z28/content-standalone-seventh/content-standalone-result.json and
the guarded cache gate passes at build-output/z28/content-cache-seventh/cache-result.json.
That snapshot still embeds the earlier 325,097-byte bundle; it predates the
expanded HELP. Do not attribute the updated-help bundle identity to that EXE.
`python compiler/selfhost/sh28_generate_content.py --check` checks freshness;
`python compiler/selfhost/verify_sh28_content.py --compiler BASELINE.exe` builds
and runs the independent decoder. After Stage 2/3 hook and CLI integration run
`python compiler/selfhost/verify_sh28_content_standalone.py --compiler CANDIDATE.exe`
for the copy-only-compiler, templates, module precedence and generated-EXE gate.
