# SH-39 native resources and assets

## Commands and integration

The compiler-private callbacks are `unsafe i32 sh39_resources_command()` and
`unsafe i32 sh39_assets_command()`. Dispatch them as:

```text
openc tool resources [--root=ROOT] [--check]
openc tool assets [--root=ROOT] [--check]
```

The default root is the current directory. Options start at process argument 2,
after `tool` and the selected command. Duplicate/unknown options and an empty
root return 64; input, codec, policy, output and stale-check failures return 1.
Success returns 0. `--check` recomputes from inputs, compares bytes and never
writes, creates output directories, or repairs stale files.

## Ordered regeneration

Generated resource literals use `q85:` / `quoted-safe85-fixed-v1`: fixed-width
base-85 words over printable ASCII excluding quote and backslash, with an
explicit 0–3 byte padding count. Decoding validates every digit, word overflow,
length and zero padding. This avoids source-escape overhead without changing
the LZSS payload or its packed/decoded digests. The old `a85:` decoder remains
supported and retains all 269 checks; another 269 round-trip and malformed-input
checks cover the new alphabet. Resource generation is still native OpenC.

From the product root, publish the reviewed reference inputs, then the bundle
and registration, and finally refresh the reference manifest's bundle/project
bindings:

```text
openc tool reference
openc tool resources
openc tool register
openc tool reference --phase=topics
openc tool reference --check
openc tool resources --check
openc tool register --check
```

Run asset generation first when authored icons change. After reviewed CLI
parser/option changes, run registration and explicitly refresh commands with
`openc tool reference --refresh-commands` before this sequence. Do not edit
bound inputs during generation or checks. Check modes never repair drift.
The final topics pass is necessary because bundle generation changes the raw
bundle manifest and may change generated compiler-project membership. It does
not replace full reference checking or add a runtime/executable dependency.

## Source integration

Register these source units in the private `openc.selfhost.main` module:

- `sh39_resources.p`, `sh39_resources_codec.p`, `sh39_resources_generate.p`
- `sh39_resources_inventory.p`, `sh39_resources_io.p`, `sh39_resources_sdk.p`
- `sh39_resources_templates.p`
- `sh39_assets.p`, `sh39_assets_generate.p`, `sh39_assets_resize.p`, `sh39_assets_wic.p`

They use only the six compiler built-in imports, existing private DBuffer,
JsonState, JSON-string, SHA-256, bounded-file and platform-bridge helpers, and
`sh39_content_encode_literal`. No Python, PowerShell, batch file, helper process,
SDK module import, network service, or non-OS DLL participates at runtime.

The integration owner registers sources and CLI dispatch and updates the
consumer. Content literals require the SH-39 dual hex/base64 reader. Icon data
also uses base64: `sh31_icon_unpack` must accept it, while `sh31_octet` retains
its hex behavior for icon bounds and other callers. The generators intentionally
do not rewrite the compiler project or its CLI sources.

## Resource inputs and lifecycle

The SDK registry is `standard_library/openc.project.json`, not an embedded
15-module table. All registered `system.*` modules and the hosted
`windows.foundation`/`windows.window` modules are included. Every registered
source participates, including `system.host`, `system.archive` and all three
`system.data` sources. Starter project manifests and generated module lookup
functions derive from that same registry. An unregistered `.p` file in a selected
SDK source directory is an error. Add API sources to the SDK project before
regenerating resources; removing or forgetting source registration must not
silently ship a partial module.

Other inputs are the canonical Core rule/diagnostic JSON files,
`conformance/fixtures/NATIVE_PLAN.tsv`, and the SH-29 resource list in
`docs/reference/sh29_manifest.json`. SH-29 paths must be below
`docs/reference/sh29/resources/`, have an `@openc/docs/` logical path, and match
their manifest's SHA-256 on disk. Those rendered reference files are an explicit
upstream-stage input, not a claim that this component ports SH-29 rendering.
Regenerate the native metadata/reference stage when its authored inputs change,
then run resources. Hash authentication detects a stale or altered rendered file;
it does not independently reconstruct or certify its authored-source provenance.

Help and starter source texts are authored native constants. Help intentionally
differs from SH-28: terminal/redirected no-argument startup prints help, bare
source paths do not launch the editor, `edit` is explicit, GUI F6/Ctrl+R opens
Interactive Session without evaluating the document, Ctrl+Enter runs from the
source editor, and Console/Run/Stop descriptions follow current editor behavior.
This is not a byte-identity claim for obsolete SH-28 help.

Text resources normalize UTF-8 BOM and CRLF/CR to BOM-free UTF-8/LF, reject NUL
and invalid UTF-8, and sort logical paths bytewise. No embedded content blob or
generated compiler source is used as an input. Resource IDs, hashes, source,
manifest and totals are recomputed from actual input bytes.

## Codec, budgets and outputs

The `lzss-128-v1` compressor preserves SH-28's greedy longest match, newest-match
tie break, 256 candidates per exact three-byte key, 65,535-byte distance,
130-byte match, minimum four-byte reference and 128-byte literal run. A hashed
chain may contain colliding keys, but collisions do not count against the
256 exact-key candidates. Every encoded resource is independently decoded and
compared before publication.

The SH-39 policy is explicit and separate from historical SH-28 limits:

| Limit | Bytes/count |
| --- | ---: |
| Resource count | 192 |
| One decoded resource | 262,144 |
| Bundle decoded bytes | 3,145,728 |
| Bundle packed bytes | 1,048,576 |
| One generated compiler source/cache unit | 131,072 |

Packed bytes are binary LZSS, independent of source literal encoding. The current
resource producer emits `a85:` followed by one ASCII padding digit (`0`–`3`) and
five ASCII85 digits (`!`–`u`) per four big-endian bytes. The last word is padded
with zero bytes. There are no shorthand groups or whitespace. The reader rejects
overflow, invalid digits, incomplete groups, invalid padding and nonzero omitted
bytes. Source quotes and backslashes are escaped by the ordinary JSON/string
writer; this escaping is not part of the stored executable literal.

The manifest has `literal_encoding: "ascii85-fixed-v1"` and counts
`literal_bytes = sum(5 + 5 * ceil(packed_bytes / 4))`. The existing hex and
canonical `b64:` readers remain supported; icons still use base64. Resource
entry identity remains SHA-256 of compact, key-sorted entry JSON; it does not
depend on pretty-print whitespace or literal encoding.

`tool codec-check` retains its twelve original decoder cases and additionally
requires 269 ASCII85 contracts: every length 0–257, the full 262,144-byte boundary
with all byte values, and ten malformed encodings. Each round trip checks the
exact encoded length and every decoded packed byte. The complete embedded-content
gate must still compile and decode every resource and compare its original hash.

Resources publish `compiler/selfhost/sh28_content_manifest.json`,
`source/sh28_content_index.p`, and one `source/sh28_content_data_ID.p` per resource.
Assets publish `source/sh31_icon_data.p`, groups of 20 icons in
`source/sh31_icon_data_GROUP.p`, and both icon manifests. Source paths here are
relative to `compiler/selfhost/`. Orphan numbered units are rejected, not deleted.
All source units are sized before publication. A resource or icon group whose
generated source exceeds 131,072 bytes fails without publishing; automatic
sub-unit splitting is not implemented. Publication of otherwise valid files is
not a multi-file transaction, so an I/O failure can require rerunning generation.

Input/output relative paths reject traversal and non-allowlisted characters;
existing path components are checked for Windows reparse points. Bounded input
reads reject oversized files before size-dependent allocation. Paths assembled
from mutable DBuffer views are copied to process-lifetime immutable storage,
avoiding SH-38's pointer-keyed `path.join` cache retaining reused buffer addresses.

## Native PNG processing

Asset order comes from `icons/design-v1/prompts.json` followed by
`icons/reference-v1/prompts.json`. Each source must be a real 8-bit RGBA PNG,
at most 4,096 pixels on either axis and below the bounded 16 MiB input allocation.
WIC decodes the PNG through OS `ole32.dll` and `windowscodecs.dll`. COM objects,
apartment ownership and temporary pixel storage are released. Every bridge call
has at most six arguments. `WICConvertBitmapSource` avoids a seven-argument
format-converter initializer and provides unassociated BGRA pixels.

Resizing is native OpenC, not WIC's OS-version-dependent scaler: a separable
Lanczos-3 filter with normalized signed 22-bit coefficients, deterministic sine
evaluation, 8-bit premultiplied filtering, contain sizing with ties-to-even,
centered transparent 48x48 canvas, alpha>=16 bounds, unassociation and final
floor-premultiplied BGRA. Fully opaque and empty masters are rejected. The
resampler identifier is `openc-lanczos3-22bit-v1`.

## Validation evidence and remaining integration

An isolated native component project, containing snapshots of existing private
helpers rather than the full compiler, was built with the supplied SH-38 stage20
`openc.exe`. Its runtime has no compiled content bundle. No parallel full compiler
build or canonical-output publication was performed by this component owner.

- Resource generate then check passed on an isolated real-input snapshot:
  153 resources, 2,101,791 decoded bytes, 674,524 packed bytes and 900,180 literal
  bytes. Largest generated source: 50,743 bytes.
- An independent development-only SH-28 Python oracle verified the exact packed
  bytes, round trips, decoded/packed hashes, bundle identity and literal totals of
  all 153 entries, including 145 disk-derived inputs. Python is not a runtime
  dependency or implementation path.
- `tests/sh39/resources/codec.p` passed seven byte-exact compressor digest vectors:
  empty, overlap, 128/129 literal boundaries, zero runs, a 262,144-byte seeded
  input and an 80,000-byte repeated-key/distance case; malformed-stream and
  base64 literal checks also passed.
- `tests/sh39/resources/assets.p` passed all 40 actual PNG masters against
  existing Pillow-produced pixel hashes, source hashes and alpha bounds. Total
  packed bytes matched exactly: 68,445. Native asset check also passed. This is
  byte parity for these fixtures, not a universal Pillow-equivalence claim.
- Negative tests rejected an unregistered SDK source without changing the
  manifest, an orphan generated source, duplicate options, and a modified output.
  Stale check preserved the modified output rather than repairing it.

The test units are a separate component executable: include the producer units,
existing private helpers, `tests/sh39/resources/codec.p`, `assets.p` and `main.p`
in `openc.selfhost.main`, omitting the compiler's ordinary main. Run it without
arguments for codec checks, or with one repository-root argument for all PNG
fixtures. Do not register test main in the shipping compiler project.

Final full-image size, CLI/project registration, icon-reader integration,
upstream native reference freshness, source splitting beyond current cache-unit
capacity, and final canonical regeneration remain integration responsibilities.
