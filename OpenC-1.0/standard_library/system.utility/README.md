# `system.utility` — bounded encodings, digest, clocks and random bytes

SH-38 source-authored library. Dependencies: public `system.memory` and
`system.text`. It supplies concrete common helpers, not a general cryptography,
calendar, scheduler, TLS, or randomness framework.

## Common contracts

All `out` values publish only on success. Returned `memory.Bytes` owners must be
consumed exactly once by `memory.bytes_destroy`, normally through `scope` after
checking acquisition. Text outputs are independent immutable snapshots.
Allocator exhaustion retains existing checked allocator/session behavior.

| Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Invalid encoded input, including noncanonical Base64 pad bits |
| `2` | Named size/duration/range limit |
| `3` | System random provider failure |

## Encodings and digest

```c
export usize byte_limit();
export status hex_encode(ref const memory.Bytes value, out text result);
export status hex_decode(text value, out memory.Bytes result);
export status base64_encode(ref const memory.Bytes value, out text result);
export status base64_decode(text value, out memory.Bytes result);
export status sha256(ref const memory.Bytes value, out memory.Bytes result);
export status random_bytes(usize count, out memory.Bytes result);
```

`byte_limit()` is **1 MiB**. Each encoded/decoded text or byte input and output
must fit this bound. Hex encoding therefore accepts at most 524288 bytes, and
Base64 encoding at most 786432 bytes. Bounds are checked before size arithmetic
or output allocation. Empty inputs are valid and produce empty outputs.

Hex output is lowercase ASCII. Decoding accepts either case, requires even
length, and rejects whitespace, prefixes, NUL and non-ASCII digits. No ignored
characters or silent truncation occurs.

Base64 uses the standard `A-Z a-z 0-9 + /` alphabet and required terminal `=`
padding. Decoding requires a multiple-of-four input length, permits padding only
at the end, and rejects nonzero unused pad bits. Whitespace and URL-safe `-`/`_`
are not accepted. Encoding/decoding operate on bytes, not Unicode code points.

`sha256` accepts at most 1 MiB and returns exactly 32 digest bytes. SHA-256 is
implemented in OpenC using bounded stack arrays, defined masked integer sums,
the standard compression schedule and big-endian padding. It has no hosted hash
dependency. It is not password hashing, authentication, signing or encryption.

`random_bytes` uses the Windows system-preferred CSPRNG through
`BCryptGenRandom(NULL, buffer, length, BCRYPT_USE_SYSTEM_PREFERRED_RNG)` and checks
NTSTATUS success. It never falls back to time, process IDs, a deterministic PRNG
or all-zero success output. The 1 MiB bound is checked before allocation; an empty
request succeeds without a provider call. Failed provider calls release the
buffer and do not publish a resource.

## Clock types and duration bounds

```c
export struct Instant { u64 milliseconds; }
export struct Deadline { u64 monotonic_milliseconds; }
export struct WallTime { i64 unix_milliseconds; }
export Instant monotonic();
export status elapsed(Instant start, out u64 milliseconds);
export u64 deadline_limit_ms();
export status deadline(u64 milliseconds, out Deadline result);
export u64 remaining(Deadline value);
export bool expired(Deadline value);
export status wall_time(out WallTime result);
export u64 sleep_limit_ms();
export status sleep(u64 milliseconds);
```

`Instant`/`Deadline` use Windows `GetTickCount64` monotonic milliseconds. They are
not Unix timestamps or high-resolution benchmarking counters. `elapsed` rejects
a future/invalid start; deadlines guard addition overflow. A zero-duration
deadline is already expired; remaining time saturates to zero. The deadline
duration limit is **86400000 ms (one day)**.

`WallTime` is separately typed signed Unix milliseconds derived from Windows
`GetSystemTimeAsFileTime`. Wall time can move backward and is not used to enforce
deadlines. Millisecond representation does not promise millisecond clock
resolution. No calendar/time-zone or leap-second conversion API is implied.

`sleep` is explicitly blocking, at most **300000 ms (five minutes)**. It is not
an asynchronous delay, cancellation boundary or exact wake-up-time guarantee;
zero yields according to Windows `Sleep(0)` behavior.

## Parent integration request

Register/embed `source/utility.p` as `system.utility`, and approve only these
scalar external signatures in native and CLI-script execution:

| Symbol | DLL | Arity | Signature |
| --- | --- | --- | --- |
| `GetTickCount64` | `kernel32.dll` | 0 | `u64 ()` |
| `Sleep` | `kernel32.dll` | 1 | `void (u32)` |
| `GetSystemTimeAsFileTime` | `kernel32.dll` | 1 | `void (ptr byte)` |
| `BCryptGenRandom` | `bcrypt.dll` | 4 | `i32 (usize, ptr byte, u32, u32)` |

The first two already exist in some qualified scalar bridge paths. The latter
two must be supported before the complete verifier can pass. Safe library
wrappers validate pointers/sizes before passing them to OS calls; samples do not
declare private runtime bridges or unsafe OS imports. `GetTickCount64` has no
caller-supplied pointer or invalid scalar input and is declared safe internally.

## Qualification

`compiler/selfhost/verify_sh38_utilities.py --executable EXE --output DIRECTORY`
checks both native and CLI-script behavior. Python `hashlib` and `base64` provide
independent byte oracles, including SHA padding/block boundaries. Tests include
malformed/Unicode input, Base64 pad-bit rejection, size rejection, clock separation,
duration limits and fresh system-random output. Statistical output checks are
regression smoke tests, not a proof of cryptographic security.

Every execution is hidden and guarded at 64 MiB private bytes, 64 MiB working set,
bounded captured output and 180 seconds. Cleanup is exercised through repeated
function returns with a 1 MiB scratch owner per iteration, rather than only testing
allocation success. The verifier retains the evaluator's existing instruction
budget; numeric oracle vectors use fixed four-value batches and digest/encoding
vectors use independent invocations. `--execution native` or `--execution script`
is diagnostic only and sets `partial: true`; the final qualifier uses both modes.

Use `--disk-libraries` only before parent embedding is complete. A diagnostic
component pass does not replace the same-binary full SH-38 qualification.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.utility.Instant"></a>

### `system.utility.Instant`

```openc
export struct Instant { u64 milliseconds; }
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.Instant.milliseconds"></a>

### `system.utility.Instant.milliseconds`

```openc
u64 milliseconds;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.utility.Deadline"></a>

### `system.utility.Deadline`

```openc
export struct Deadline { u64 monotonic_milliseconds; }
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.Deadline.monotonic_milliseconds"></a>

### `system.utility.Deadline.monotonic_milliseconds`

```openc
u64 monotonic_milliseconds;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.utility.WallTime"></a>

### `system.utility.WallTime`

```openc
export struct WallTime { i64 unix_milliseconds; }
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.WallTime.unix_milliseconds"></a>

### `system.utility.WallTime.unix_milliseconds`

```openc
i64 unix_milliseconds;
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. Stored field, not a call. No execution claim.

<a id="system.utility.byte-limit"></a>

### `system.utility.byte-limit`

```openc
export usize byte_limit();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.deadline-limit-ms"></a>

### `system.utility.deadline-limit-ms`

```openc
export u64 deadline_limit_ms();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.sleep-limit-ms"></a>

### `system.utility.sleep-limit-ms`

```openc
export u64 sleep_limit_ms();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.monotonic"></a>

### `system.utility.monotonic`

```openc
export Instant monotonic();
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.elapsed"></a>

### `system.utility.elapsed`

```openc
export status elapsed(Instant start, out u64 milliseconds);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.deadline"></a>

### `system.utility.deadline`

```openc
export status deadline(u64 milliseconds, out Deadline result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.remaining"></a>

### `system.utility.remaining`

```openc
export u64 remaining(Deadline value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.expired"></a>

### `system.utility.expired`

```openc
export bool expired(Deadline value);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.wall-time"></a>

### `system.utility.wall-time`

```openc
export status wall_time(out WallTime result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.sleep"></a>

### `system.utility.sleep`

```openc
export status sleep(u64 milliseconds);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.random-bytes"></a>

### `system.utility.random-bytes`

```openc
export status random_bytes(usize count, out memory.Bytes result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.hex-encode"></a>

### `system.utility.hex-encode`

```openc
export status hex_encode(ref const memory.Bytes value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.hex-decode"></a>

### `system.utility.hex-decode`

```openc
export status hex_decode(text value, out memory.Bytes result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.base64-encode"></a>

### `system.utility.base64-encode`

```openc
export status base64_encode(ref const memory.Bytes value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.base64-decode"></a>

### `system.utility.base64-decode`

```openc
export status base64_decode(text value, out memory.Bytes result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.utility.sha256"></a>

### `system.utility.sha256`

```openc
export status sha256(ref const memory.Bytes value, out memory.Bytes result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
