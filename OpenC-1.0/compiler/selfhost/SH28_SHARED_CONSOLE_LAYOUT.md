# SH-28 shared native output layout

The console runtime is owned by main in sh28_console_backend.p. Its ABI is
RCX=stderr flag, RDX=UTF-8 bytes, R8=length; no return value. It uses only volatile
registers and an independent 1,032-byte stack frame with a seven-byte allocation
prologue. sh28_console_runtime() returns its allocated NativeFunction and
sh28_console_runtime_destroy(ref NativeFunction) releases it.

## Direct native PE

backend_native_image.p emits the routine once at .text+256, after the entry and
two fault stubs. The helper's constant pool is the first contribution after the
1,536-byte fixed runtime .rdata area. Ordinary function code, constants, and
unwind offsets follow those contributions. The helper has a separate .pdata
record and allocation-only .xdata record. Sentinel 0xfffffffd maps to .text+256;
0xffffffff/0xfffffffe keep their checked/target-fault meanings.

sh28_content_console_link.p validates the helper's closed relocation vocabulary:
relative32 width four, zero addend, imports, bounded own constants, or the exact
checked-fault sentinel. No user-function, data, recursive-console or unknown
sentinel relocation is accepted for the helper. Final relative deltas are checked
against signed 32-bit range.

## Independent COFF objects

Each object contains one private helper at .text+32 and its constants at the
start of .rdata. Fault stubs remain at offsets 0 and 16. The symbol prefix is:

| Index | Symbol |
| --- | --- |
| 0..4 | .text, .rdata, .data, .pdata, .xdata |
| 5 | $openc_checked_fault |
| 6 | $openc_target_fault |
| 7 | $openc_console_write (private, section 1, value 32) |
| 8 onward | ordinary functions, then imports, then cross-module references |

The helper is the first runtime-function row, followed by ordinary functions.
Thus the runtime-function count includes the helper while the ordinary-function
count does not. This makes the import start equal to 7 + runtime-function count.
Objects remain independently linkable by the native linker or a system linker;
no cross-object global console definition or runtime DLL is required.

The restricted reader validates prefix names/values/classes, the helper's exact
stack-allocation prologue and unwind record, bounds on its code span, and each
ordinary symbol's matching runtime-function row. Fault/helper-target relocation
addends must be zero. Legacy seven-symbol-prefix objects are rejected rather
than reinterpreted as the new layout. Data remains the shared zeroed 128-byte area.

The current helper is 890 code bytes; 64 objects contribute 56,960 helper code
bytes, below the requested 64 KiB bound. Raw object relocation metadata is not
part of the linked executable.

## Native object cache

backend_native_object_cache.p accepts only the three exact sentinel values and
data offsets below 128. It previously retained the obsolete 96-byte data bound;
that rejected current content-cache slots at 96 and 104. Compiler identity binds
persisted objects to the producing emitter; old COFF-prefix objects must be rebuilt.

## Executed evidence

build-output/z28/shared-console-strict/bootstrap-result.json records three guarded
stages and exact Stage 2/3 closure. Stage 3 is 7,538,688 bytes; SHA-256
37868b23ac2f8f164783141c28c41f9c539d2b81dc90c7c0f0155a62d65c28ff.
All stages retained the 256 MiB private / 64 MiB working-set limits.

verify_sh28_console_layout.py verifies Unicode stdout/stderr through pipes,
byte-exact direct/cold/warm builds, two warm native-object-cache hits (including
new sentinel/data-slot relocations), linked COFF execution, and authenticated
rejection of four helper-prefix corruptions. Its result is under
build-output/z28/shared-console-proof-r2/console-layout-result.json.

The final strict compiler also passes test_module_coff_set.py (independent/native/
saved linking, recovery and identity checks), the copied-alone template/content
gate (shared-console-strict-standalone), and the 16-thread/cache/PE/COFF gate
(shared-console-strict-cache). The first integration build additionally passed
the existing relocation-target and bounded-reader corruption regressions.
Native console/ConPTY execution is owned by main's console tests; pipe output is
the output path exercised here.

source/sh28_content_console_link.p is registered once in the canonical project;
the frozen build helper also includes it through its sh28*.p discovery.
Release metadata/hash pins remain draft until the complete source freeze.
