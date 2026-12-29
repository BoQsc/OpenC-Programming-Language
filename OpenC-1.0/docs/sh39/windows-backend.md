# Native retained Windows backend gate

## Handoff contract

Owned scope: new `sh39_windows_backend_gate*.p`, `tests/sh39/windows-backend`,
and this document only. Shared `Sh39CoreRun`, `Sh39Capture`, PE readers, source
binding and resource-template helpers are read-only dependencies.

- `unsafe bool sh39_windows_backend_gate(text compiler, text root, text output,
  ref DBuffer report)` tests an already integrated compiler.
- `unsafe i32 sh39_windows_backend_gate_command()` provides
  `tool windows-backend --root=OpenC-1.0 --output=FRESH-DIRECTORY
  (--compiler=EXE | --bootstrap=EXE [--base-project=PROJECT])`.
- The bootstrap route performs only the retained isolated **source** dispatcher
  integration, never executable modification. It is not required for testing
  an already integrated candidate.

The source authority remains `compiler/selfhost/verify_sh28_windows_backend.py`,
SHA-256 `ee23d45219f8b172f67acc0fe5de4f6c3ccc940de27df069f7960d4e240619b2`.
It is a retained first-party verifier being ported, not an independent oracle.
The canonical starter authority is `sh28_generate_content.py`, SHA-256
`0052ebbcbbdbfde4036c3512bc17b68ba24aafef6b8d5b98dab6a16bb9a73298`.
Neither Python file is executed. Windows USER32/KERNEL32 APIs are genuine OS
dependencies, including an independent host `FormatMessageW(2)` expectation.
There is no C toolchain, remote dispatch, publication, worker-pool test, fault
image, malformed executable execution, screenshot or unrelated-window capture.

## Exact coverage

- Compile the byte-exact retained helper source, including both native alias
  spellings, and the exact canonical window starter. **Never run the starter**:
  its `message_box` is compile-only and `message_box_executed` remains false.
- UTF-16 checks retain empty/ASCII/mixed Unicode/embedded-NUL round trips,
  terminators, overlong/surrogate/truncated UTF-8 rejection, lone UTF-16
  surrogate/null/excessive input rejection, empty decode/free-null and all
  **1,000** repeated allocation/free round trips. These are ordinary encoding
  API contracts, not executable-format fault tests.
- Retain trimmed error-2 formatting, unknown-error failure and actual
  thread-local error 1113 after an invalid encoding call; desktop/invalid
  handle/title checks remain in the compiled helper.
- Create only owned top-level `STATIC` windows with style **zero**, dimensions
  1x1 and no parent. No ShowWindow, dialog, UI automation or enumeration is used.
  Check their owner PID and invisibility before and after each helper run;
  always destroy only the stored owned handle.
- Three titles: empty, `OpenC Україна 世界 🙂` (19 UTF-16 units), and exactly
  32,760 ASCII X characters. Match complete `title=` and OS-localized `error=`
  output plus `unicode PASS` and `SH28-WINDOWS-NATIVE PASS`.
- Copy the helper alone to a fresh directory, verify identical image hash,
  execute all three cases from that directory, and require it still contains
  exactly `windows.exe`. Remove only this owned temporary tree.
- Inspect valid generated images only. Both starter and helper must have
  exactly the original case-sensitive normal import DLL `KERNEL32.dll`.
- Ordinary builds: 256 MiB private / 64 MiB WS, retained 180-second timeout;
  owned helper executions: same memory limits and retained 30 seconds. Optional
  isolated bootstrap retains 900 seconds, with unchanged ordinary compiler
  memory limits. Native capture is bounded; no unbounded log retention.
- Bind authority, native gate units, compiler, friendly/raw Windows modules,
  embedded starter source and generated fixtures; recheck hashes at finish.

## Size truth

The retained verifier asserts compiler size **strictly below** 12 MiB. That
historical assertion is not silently replaced or recorded as passing.
`functional_status` reports only the native functional checks;
`legacy_strict_compiler_size_under_12_mib` records the exact original predicate;
the retained gate `status`/return value also requires that legacy assertion.
The current product policy separately records a 12 MiB size goal and a 20 MiB
architecture-review warning, not a hard 20 MiB acceptance target.

The supplied `initial/consume-compare-2.exe` is 17,599,488 bytes, SHA-256
`376cc84f00163eb51625ef028cd99737786cbd3b084ecc48f47c92004c24ca04`:
5,016,576 bytes above the 12 MiB goal, below the 20 MiB warning. Thus its retained
strict size check must FAIL even if every functional check passes. This is not
full-matrix qualification closure or a waiver of historical certificates.
