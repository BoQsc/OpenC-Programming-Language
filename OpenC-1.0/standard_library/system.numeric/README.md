# `system.numeric` — bounded binary64 decimal conversion

SH-38 source-authored library. Dependencies: public `system.memory` and
`system.text`. No CRT, hosted formatter, OS conversion routine, general bignum
dependency, private compiler bridge, or floating arithmetic is used for conversion.

## Public API

```c
export status parse_f64(text value, out f64 result);
export status format_f64(f64 value, out text result);
```

Both functions publish `out` only on success. Allocation exhaustion remains the
existing allocator/session checked failure, not a promised recoverable status.

| Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Invalid decimal syntax |
| `2` | Input/work bound or overflow to infinity |
| `3` | Nonfinite value is not admitted |

## Parsing

Input is at most **4096 UTF-8 bytes**. The locale-independent ASCII grammar is
`[+-]?(digits(\.digits?)?|\.digits)([eE][+-]?digits)?`. At least one mantissa
digit is required. Whitespace, separators, hexadecimal notation, embedded NUL,
Unicode digits, and trailing data are rejected. Leading/trailing decimal points
such as `.5` and `1.` are accepted; this is not a JSON lexeme validator.

Conversion is exact rational arithmetic followed by IEEE binary64
**round-to-nearest, ties-to-even**, independent of the processor's floating-point
rounding mode. Subnormals are supported. Underflow rounds to the nearest
subnormal or signed zero successfully. Overflow to infinity returns code `2`
without publishing a value. Positive and negative zero retain their sign.

Nonfinite tokens `inf`, `-inf`, `+inf`, `nan`, `-nan`, `+nan`, `Infinity`,
`-Infinity`, `+Infinity`, and `NaN` return code `3`. Other non-decimal spellings
are syntax errors. No NaN payload or infinity is silently constructed.

The private fixed-capacity integer arena uses 512 base-1000000000 limbs (2048 bytes).
Parsing owns three arenas. Length and decimal-order bounds precede integer work;
extreme exponents do not cause unbounded loops or allocation. All scratch owners
are registered for cleanup immediately after acquisition. Private raw arena views
never escape their owning buffers.

At most 800 significant decimal digits enter integer arithmetic; additional
digits contribute an exact nonzero sticky flag. This is not a lossy approximation:
every binary64 nearest-rounding midpoint has a terminating decimal coefficient
with at most 768 significant digits (an odd integer below `2^54` times at most
`5^1075`). Therefore no midpoint lies strictly inside an 800-digit decimal prefix
interval. A sticky tail only changes rounding when the retained prefix is exactly
a midpoint, in which case the positive magnitude is strictly above that midpoint.
Negative signs are applied after magnitude rounding. The original 4096-byte
syntax is still checked in full, including discarded digits and trailing input.

## Serialization

Finite binary64 values produce locale-independent ASCII scientific notation with
at most **17 significant decimal digits**, rounded nearest/even from the exact
decimal expansion. For every finite input, parsing the output returns the exact
original binary64 bit pattern, including signed zero. This is a round-trip
representation, **not a shortest-representation guarantee**. Examples include
`1.0e0`, `1.25e0`, `0.0`, and `-0.0`. Trailing fractional zeros are removed but a
decimal point and at least one fractional digit remain.

NaN (including signaling/payload patterns) and either infinity return code `3`.
Serialization does not evaluate these values arithmetically or emit invalid JSON
number tokens. There is no implicit fallback to the old display formatter.

Small fractional values use a private base-`2^32` view of the same bounded arena:
scaling by powers of five followed by quotient/half/sticky-bit extraction avoids
materializing a thousand-digit decimal expansion. The estimated decimal order is
confirmed from the exact integer quotient, never trusted as a rounding decision.
Other values use exact decimal-limb expansion. Both paths use the same nearest/even
17-digit contract and are checked against the independent formatter oracle.

## Example

```c
import system.numeric;
import system.io;

i32 main() {
    f64 amount;
    status parsed = numeric.parse_f64("0.1", out amount);
    if !parsed.ok { return 1; }
    text encoded;
    status formatted = numeric.format_f64(amount, out encoded);
    if !formatted.ok { return 2; }
    io.println(encoded);
    return 0;
}
```

## Qualification

`compiler/selfhost/verify_sh38_utilities.py` uses independent Python binary64 and
exact `Decimal` oracles. It checks native and CLI-script modes, signed zero,
normal/subnormal boundaries, exponent-stratified and seeded random patterns,
overflow, 4096-byte mantissas, malformed/Unicode input, nonfinite policy, and exact
halfway ties. It checks both the OpenC round trip and Python's interpretation of
serialized output, rather than allowing mutually wrong parser/formatter pairs.

The SH-38 compiler embeds these modules. `--disk-libraries` remains available
for source-integration diagnostics only. Full SH-38 qualification must use the
exact embedded binary. Component results are not final qualification.

The verifier uses fixed four-vector batches in both modes. The interactive
evaluator's existing per-invocation instruction budget is not raised or disabled;
arbitrarily long test streams are not passed off as single library operations.
Single-mode `--execution` checks are explicitly reported as partial diagnostics.

<!-- SH38-CONTRACT-INDEX -->

## Generated source contract index

Generated declaration/field anchors for reference tooling. Source adapters and stored fields are not additional frontend overloads or proof of execution. The authored sections above define the detailed limits, ownership and failure policy; final execution qualification is separate.

<a id="system.numeric.parse-f64"></a>

### `system.numeric.parse-f64`

```openc
export status parse_f64(text value, out f64 result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.

<a id="system.numeric.format-f64"></a>

### `system.numeric.format-f64`

```openc
export status format_f64(f64 value, out text result);
```

Parameters/results/failures, ownership/encoding, target/modes and illustrative examples: the authored module sections above. No execution claim.
