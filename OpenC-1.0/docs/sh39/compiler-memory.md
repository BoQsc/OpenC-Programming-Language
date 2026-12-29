# Native compiler memory foundations

## Demand-committed diagnostic storage

The main diagnostic arena previously allocated its source-sized logical
capacity eagerly, even for an error-free compilation. The new internal arena
reserves that unchanged capacity but commits pages only before records are
written. Its address remains stable across growth. Flow and semantic writers
and parallel merges share the commit check; count-only null buffers retain
their existing behavior. Allocation/commit failure stops compilation rather
than dropping errors or publishing a partial executable.

The arena uses Windows VirtualAlloc/VirtualFree and the reported native page
size. Its private header/tag is an internal Windows-x64 compiler contract, not
a public allocator ABI: ordinary owned heap diagnostic blocks remain 16-byte
aligned, while the reserved arena's data address is eight modulo sixteen and
still eight-byte aligned for the five-word records. Only owned buffers enter
these unsafe routines. Dense compatibility, invalid capacity, actual page
states, 4,097 complete records, two merges, overflow refusal and release are
covered by the compiler's runtime memory contracts.

The actual v209 two-worker self-build passes with **91,410,432 bytes reserved
and only 4,096 committed** for diagnostics. These values are explicit timing
fields, not hidden from OS memory sampling. Its initial tracked validation
payload is 63,769,175 bytes. Overall measured Job peak is still 205,647,872
bytes: reducing validation waste does not imply the emission-phase peak or
the historical relative worker-savings target has passed. That comparative
target is now advisory under assessment policy v2; absolute guards remain.

## Scalar comparisons and dead-flag zeroing

Integer equality/inequality against zero uses TEST; other right-hand constants
use CMP imm8/imm32 only when its sign extension exactly represents the original
64-bit value. Other values use the full register comparison. Floating and text
comparisons retain their separate paths. Stack/constructor zero initialization
uses XOR only where flags are dead; general constant loads preserve flags.

The target regression checks every signed and unsigned comparison operator in
both value-producing and branching forms: 369 input/constant pairs, or 4,428
comparisons, around byte/dword sign-extension boundaries and 64-bit extrema.
There are also forty zero-comparison vectors. Native PE and module-COFF runtime
groups pass on v209 and v213. Identical compiler inputs decrease from
12,614,144 to 12,545,536 bytes between v208 and v209: 68,608 bytes saved.

## ABI instruction selection and scalar slots

Scalar call arguments load directly into their actual Win64 argument register.
The backend no longer routes each through RAX and adds a redundant move.
Aggregate/reference conversion paths remain separate; floating arguments retain
the corresponding XMM transfer. At explicit ABI argument and return boundaries,
where flags are dead, integer zero uses XOR32 with the correct extended-register
prefix. General immediate loads retain their flag-preserving encodings.
Identical compiler inputs decrease from 12,567,552 to 12,263,936 bytes between
the first and second generations using this emitter: 303,616 bytes saved.
Silent PE/COFF runtime vectors cover all four argument registers, stack arguments,
floating arguments, high-bit scalars and hidden aggregate-return pointers.

Constant integer/bool slots are rematerialized only where the complete lifetime
contract permits it. Optional scalar payload copies use the value's typed load
and indirect store, not its slot address. Ordinary return epilogues are shared
only when profitable and compatible with the function's cleanup/tracing path.
These changes do not replace checked-failure cleanup or scope flag storage.

The compiler's 256 MiB private/Job and 64 MiB working-set qualification guards
are unchanged. Development diagnostics are not qualification certificates.

Large cache publication now orders its temporary owners explicitly: the bundle
writer releases its encoded bundle, then the frontend writer prepares its
snapshot, then the linker may allocate the PE image. Constant/layout discovery
can still overlap those writes. Separate owned completion events prevent the
large bundle, frontend snapshot and image from becoming resident together.
All callbacks join before the caller reuses owners or closes either event.
Setup failure retains the serial fallback; publication remains optional cache
work, never permission to bypass validation or atomic publication rules.
This changes allocation lifetimes, not working-set trimming, sampling or limits.

Mixed cache rebuilds first construct the merged object stream, then release the
saved cache and consumed fresh objects before constructing the replacement
bundle. Partition boundaries are retained in a small offset table. Rebuilt
headers, keys and hashes retain their original format and validation. The
31-hit/one-miss recovery path therefore no longer needs three full code buffers
at once. It still needs its complete live corruption/recovery gate recheck.

Known bridge argument counts use direct argument setup, retaining zero fill of
all omitted slots and the existing dynamic fallback. The runtime gate exercises
all 17 static and 17 dynamic counts against an order-sensitive native ABI leaf,
plus real null-target and count-17 checked failures in the same executable.

## Shared frame addressing

Native scalar loads, stores and addresses retain physical RSP slot operands.
Only the x64 memory encoder chooses RBP-relative addressing for admitted local
slots, using the same 1664-byte bias as the function prologue. The first 32
eight-byte locals then fit the signed eight-bit displacement range. Incoming
arguments, saved-frame boundaries, small RSP offsets and non-frame bases keep
their original interpretation; frame size and slot layout do not change.
The 192 byte contracts include -129/-128, -1/0, 127/128, frame-limit boundaries
and non-frame RBP/R12 operands. A self-build is necessary before an image uses
the new encoder for its own instructions. Size observations on earlier
prototype generations are not qualification of a later image.

## Declaration-proportional storage

The ordered predeclaration pass already visits every parsed source. It now
counts syntax kinds 2, 3, 4, 5, 6, 7, 9, 10 and 12: the only nodes from which
the two `resolution_add_symbol` sites create records. Each node contributes
at most one symbol. Symbol/detail arenas are allocated after this pass, with
one sentinel record, rather than reserving both arenas from source byte count.
Opaque frontend-cache predeclaration hits retain the conservative capacity.
No additional lexer/parser pass or source rewriting is required.

After resolution, arenas are compacted one at a time, releasing the first
oversized allocation before allocating the second compact copy. Symbol order,
record contents, semantic checks and artifact identities are not changed.

## Parallel diagnostics

Previously every validation worker reserved the complete project-sized
diagnostic arena, in addition to the coordinator's arena. Two workers on the
development compiler reserved approximately 120 MiB for diagnostics that were
empty on a successful build.

Workers now count diagnostics without retaining records. No flow analysis
reads diagnostic records while validating. When every count is zero, the
normal parallel result is complete. If any count is nonzero, the coordinator
replays validation in source order into its original full-capacity arena.
The replay preserves the complete diagnostics and their original order; it
does not truncate to a smaller worker budget or suppress errors. Only the
replay's semantic counters are merged for this path.

The compiler-runtime gate requires the supplied executable's
`live-check` protocol `native-live-validation-12-memory-8-ok`. In addition to
twelve linker graph contracts, eight memory contracts cover the declaration
kind bound, count-only diagnostics, exact recorded diagnostics, and absence
of a project-sized diagnostic allocation when constructing a parallel worker,
plus idempotent buffer release, bounded project-inventory storage, and
consumed-object storage with native allocation accounting.
An older executable's graph-only reply cannot satisfy this protocol.

## In-place PE assembly

The linker computes every section's final size before emitting code. It now
allocates the final PE image once and uses its `.text` region as the bounded
code buffer. Relocations are patched in place. Serialization verifies the
predicted image length and fixed header extent before publishing any file.
The code view is detached before releasing its owning image; it is never
freed as a separate allocation. This removes the simultaneous linked-code
and complete-image copies without changing section order or artifact bytes.

Native lowering also releases each joined worker's object buffer immediately
after appending it to the merged stream, rather than retaining every original
buffer until the final append. Worker threads and cache preparation are joined
before this point. Their remaining metadata keeps its existing lifetime.

Early release exposed a destructor defect: `d_buffer_destroy` cleared the
length and capacity but retained a dangling data pointer. Final chunk cleanup
then freed that pointer again. The destructor now nulls the pointer after
release. The fifth memory contract verifies the reset fields, allocation
balance, a second cleanup, and the intact replacement allocation. The
`ports5` image predates this correction and is not an admitted producer.

## Project inventory storage

Module and source record capacities no longer scale with the descriptor's byte
length. Every record originates from a JSON string; counting opening quotes
outside escaped strings, plus a sentinel, provides a conservative record bound.
Long paths and large descriptive strings therefore do not reserve one record
per byte. Parsing still validates the complete JSON and rejects null or exhausted
record arenas before writing. The sixth memory contract covers escaped quotes,
backslashes, Unicode, a 70,000-byte description and undersized-arena canaries.

## Measured linker overlap

The 655-source `integration-phase-profile.json` records the remaining peak:
19,444,078 bytes of serialized-object storage coexist with a 17,508,352-byte
final image. Code completion reaches 65,699,840 peak working-set bytes; releasing
the input drops current WS to 46,313,472. This is measured storage overlap,
not evidence that another working-set flag should be changed.

The new consuming writer is explicitly selected only by the noncached EXE
coordinator after lowering workers have joined. Existing cache, COFF-linked and
DLL callers retain the nonconsuming entry. Graph validation, address planning
and constant interning finish before any input is consumed. At complete function
boundaries, dead prefixes are discarded, remaining bytes move left, and the
owned allocation is shrunk in place. The threshold scales with capacity with a
4MiB minimum, preserving global symbol addresses and constant ordinals.

Actual resizing uses `HeapReAlloc` with `HEAP_REALLOC_IN_PLACE_ONLY`; refusal
keeps the original physical allocation valid. No working-set trimming or page
discard against heap-managed memory is used. See the [Windows API contract](https://learn.microsoft.com/en-us/windows/win32/api/heapapi/nf-heapapi-heaprealloc).
The allocator's private header and atomic live-byte counter are reconciled only
after a successful real resize. Unsupported old compiler generations cannot
activate this path through the fallback stubs.

The seventh contract requires actual native resize/accounting support, verifies
overlapping bytes across two consumptions, checks pointer stability and complete
cleanup, and retains the threshold/null checks. The stronger ten-MiB contract
consumes four MiB twice, verifying every retained byte through both the six-MiB
overlapping move and the final two-MiB move.

Actual 661-source buffered and consuming compilations of the same native v2
input snapshot both pass unchanged 256/64 MiB guards and emit exactly
17,599,488 bytes with SHA-256
`376cc84f00163eb51625ef028cd99737786cbd3b084ecc48f47c92004c24ca04`.
The consuming trace records four real shrinks; code-completion current WS is
45,867,008 bytes instead of 63,578,112. Their overall process peaks are
64,823,296 and 64,212,992 respectively: lowering, not final image assembly,
now dominates the remaining peak. Do not claim an overall peak reduction from
this comparison. A new compilation by that full image reproduces it byte for
byte in 27,000 ms with peak WS 65,642,496 bytes.

That full image passes all six runtime programs, twelve graph contracts, seven
memory contracts and three actual ordered parallel-diagnostic replay checks
(`consume-full-runtime/report.json`). These are component observations, not
the complete 87-group matrix or the required twenty-generation lineage.

## Consuming worker merge (2026-12-12)

The parallel native coordinator previously copied each complete worker output
into a new combined buffer before releasing that worker's allocation. Already
copied prefixes therefore remained resident while the destination grew.
The native-only merge now copies bounded one-MiB segments and consumes copied
prefixes at a quarter-capacity threshold with a one-MiB minimum. The existing
linker keeps its original four-MiB minimum. Both use the same validated,
in-place-only heap shrink and native allocator accounting; no working-set trim,
page-discard workaround or raised guard is involved. A refused shrink preserves
the allocation and exact output semantics. Other C/text merge paths are unchanged.

The eighth memory contract checks the complete six-MiB byte pattern (including
NUL bytes), a retained output prefix, actual allocation shrink/header agreement,
short-output rejection without input consumption, repeated destruction and
balanced live-byte accounting. Earlier seven-contract replies are not accepted
as eight-contract evidence.

The complete development product `build-output/sh39-dev/openc-v3.exe` reproduces
itself from the authenticated `input-v3` component snapshot with byte-identical
SHA-256 `95425e1c8b6d0b868acc4112e7fed47df4bdc08a555d83aaede3c000ee7d7717`.
`full-selfbuild-v3.json` records 91,437 ms, 183,021,568 peak Job-private bytes and
65,789,952 peak working-set bytes, below unchanged 256/64 MiB guards. This is
one measured self-reproduction, not the required twenty-generation certificate.
The product remains 18,254,336 bytes, above the 12 MiB size goal. Its six runtime
cases, twelve graph contracts, eight memory contracts, three diagnostic replays,
278 conformance cases, 45 native semantics cases, fourteen native output cases
and retained SH-37 language component pass. These results do not replace the
complete 87-group final matrix.

## Lowering scope and parameter initialization

The native JSON-node port exposed a separate correctness defect: nested type
and call queries can select a callee's function scope while lowering a caller.
The completed IR then retained that selected scope. Parameter-name lookup during
emission could consequently use the callee's parameter inventory, leave the
caller's parameter slots uninitialized, and produce false results or access
violations. Renaming caller parameters to match callee parameters masked the
failure; it was not a valid fix.

`ir_lower_function` now restores the declared function node, symbol, result and
local range after lowering its body, before implicit returns and emission.
The retained aggregate-copy runtime case exercises recursive linked-node
comparison and lookup with deliberately different caller/callee parameter names,
including 64 empty/populated transitions. The unchanged output expectation
still applies. The augmented case crashes with development v29 and passes with
v31. The smaller isolated reproducer likewise fails with the original names
under v29 and passes under v31. No allocator, stack or qualification limit was
raised. These regression observations are not full-matrix qualification.

## Opt-in phase profiling

The v45 complete image is 12,255,232 bytes (327,680 below 12 MiB), SHA-256
`f53a980fbf08e1068488b58948dd09671a4ec63463a8542fd871de7f1abae942`.
It self-reproduces exactly in a traced ordinary automatic-chunk build:
19,390 ms, 61,149,184 peak working-set bytes, with unchanged guards. The trace
and timings are `build-output/sh39-dev/self-build-v45-traced.json` and
`self-build-v45-timings.json`. This single reproduction is not twenty generations
or whole-matrix qualification. The same image passes the compiler/runtime gate,
including six exact-lexer-storage checks and 22 latency/stream checks.

### Frame and record storage

Full native frames preserve RBP in a dedicated nonvolatile save slot and use it
as the local-frame base. Smaller displacements replace repeated wide RSP
addressing. Compact scalar leaves remain a separate frame class, including
large compact leaves. Normal returns and checked-cleanup landing pads restore
RBP; unwind metadata records the actual save and stack allocation. The retained
aggregate-copy case includes a large scalar expression and nested aggregate
calls to protect both classes. This reduces generated code rather than omitting
product components or extracting tool payloads.

Lexer record storage now uses an allocation-free counting pass, then allocates
the exact token count instead of one record per source byte. The lexer writes
only inside a declared non-null arena while still counting every token. Six
native comparisons exercise empty, normal, dense punctuation, Unicode, invalid
and large-comment sources against the previous byte-capacity allocation, with
guard records on both sides. Retained resolution parsing also uses a count-only
diagnostic sink where only parse acceptance is consumed; the reporting frontend
and ordered diagnostic replay retain their actual diagnostic records.

### Differential runner storage

The JSON evidence arena uses aligned stable 64 KiB slabs and separate larger
blocks, with unchanged total/request budgets. Inventory source buffers are
released immediately after tokenization; file hashes do not keep artifact
copies in that arena. The v43 integrated differential gate passes all 359 cases
and its strict report adapter at 39,989,248 peak working-set bytes. Earlier v41
and v42 outer-memory failures remain failures. These are exact-image component
observations, not transferable qualification results.

Emission reparsing only needs to know whether malformed input exists: it emits
one refusal rather than the frontend's individual diagnostic records. It now
uses a null, count-only diagnostic sink instead of allocating four records per
source byte. `report_error` counts all events while writing only records that
fit a non-null declared arena. Full frontend diagnostic arenas and their ordered
messages are unchanged. Two additional native contracts exercise 64 events in
the null sink and an undersized arena surrounded by canaries. These are separate
from the eight historical memory contracts, whose certificates are unchanged.

Native branch compaction retains absolute block identities while remapping
relocations, cross-IR short-circuit jumps and checked-cleanup landing offsets.
Twenty-four forward/backward boundary cases and four malformed-layout cases
exercise it. Native scalar memory primitives fold constant record fields and
offsets into memory displacements without changing their dynamic fallback.
These additions still require full qualification on the final executable.

`OPENC_TRACE_NATIVE_MEMORY=1` emits bounded stderr checkpoints with tracked live
bytes, OS private/current/peak working set and phase-specific buffer sizes.
It is off by default and changes no allocation budget or sampling interval.
Use it for diagnosis, not during quiet-output qualification. A traced build is
not a qualification certificate.

### Native object-stream reservation

The v122 trace exposes 136,028,346 reserved object-stream bytes for 14,047,943
used bytes. The emitter previously committed that C-backend-derived estimate
before lowering. Native serial emission now starts at at most 1 MiB and grows
only before complete function records, within the unchanged original estimate.
It copies the exact binary prefix before releasing the old allocation. Fixed
worker buffers retain their previous ceilings. C output, object encoding and
the 256/64 MiB compiler guard are not relaxed.

The v124 development trace uses 16,777,216 reserved bytes for 14,053,386 used
bytes. Peak Job-private is 175,292,416 bytes, versus 256,253,952 in the earlier
development trace; peak working set is 58,798,080 bytes. The intervening source
changes mean these are diagnostic snapshots, not a paired speed certificate.
The failed v122 quiet build remains failed. The new mandatory stream contract
covers growth, all binary byte values, exact ceilings, overflow refusal, fixed
buffers, null/malformed state and allocation balance.

### Shared scope-free checked unwinding

Source now uses a compact frame descriptor only when a function has no cleanup
actions and no script tracing. The shared dispatcher validates frame size,
alignment and optional saved-RBP offset before unwinding. Functions with actual
cleanup or tracing retain their original cold pads and cleanup order. Win64
prologues, nonvolatile preservation and `.pdata`/`.xdata` remain required.

COFF objects using the descriptor identify their checked runtime as
`$openc_checked_fault_v2`. The current restricted linker accepts both runtime
names; older restricted linkers reject the new name rather than silently
dropping caller cleanup. The existing 24 branch-layout boundary cases run
against both footer kinds, in addition to the four original rejection cases.
That is 52 cases, not a replacement of the earlier cases. Actual native/COFF
checked-failure and cleanup execution still must pass on the rebuilt image.
# Typed construction and field access

Controlled identical-input builds additionally reduce the image by 25,600 bytes
(v185 to v186) and 18,944 bytes (v187 to v188). Construction skips zero stores
only for complete eight-byte regions that explicit members overwrite; holes,
tail padding and missing regions remain initialized. Small stack members use
exact-width copies and stores rather than creating temporary addresses.

Scalar field reads now use typed stack operands where storage is local, or fold
the field displacement into the typed indirect load where storage is referenced.
This avoids a separate address-adjustment instruction without changing flags,
signed extension, floating representations, optional checks or address-taking.
The v201 development image containing the source-worker tools is 12,543,488 bytes,
39,424 below the size goal. This is the actual integrated size, not an attribution
of its entire change to one optimization. All eight native/COFF runtime groups
pass, including signed/unsigned field widths, floats, reordered constructors,
padding and byte-copy canaries. Full qualification remains required.

# Referenced text views

New regression vectors exposed a pre-existing defect in unchecked native text
access: a `ref text` operand could be treated as its byte pointer instead of a
reference to a two-word view. Native pointer and length lowering now explicitly
loads the descriptor before accessing its fields. Ordinary views retain their
direct loads. Full and sliced UTF-8 copies, embedded NUL/Unicode, descriptor
mutation and surrounding canaries run in both native PE and COFF-linked targets.

