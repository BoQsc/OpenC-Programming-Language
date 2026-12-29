# Embedded asset and codec qualification

`sh39-assets-codec` runs from the supplied executable itself. Its internal
observer image must have the same complete SHA-256 as that executable.
No extracted verifier or foreign image-processing runtime is required.

The gate retains the existing forty PNG-master goldens: original Pillow pixel
hashes, source hashes, alpha bounds, and the exact 68,445-byte packed total.
Seven compressor vectors retain independent byte/hash expectations. A guarded
same-executable `codec-check` additionally requires all twelve literal-format
success and rejection contracts.

The two authored authorities remain `tests/sh39/resources/assets.p` and
`tests/sh39/resources/codec.p`. Their complete raw hashes are pinned by the
gate. Native `tool assets` produces LF-canonical compiler-source projections
of these files. Its check mode verifies the projections as well as both icon
manifests and all three embedded icon units. It reads both authorities before
publishing any generated output. Changing an authority requires explicit
review of the gate binding, not recording expectations from the candidate.

Twelve guarded native child commands exercise real generation in a fresh input
snapshot, exact canonical output hashes, read-only freshness checking, stale
output rejection without repair, regeneration, malformed PNG rejection without
publication, unknown/missing schema and license rejection, restoration, and
invalid-argument handling. Both prompt catalogs declare the same versioned
schema and existing CC0 license; the legacy reference catalog now declares
its previously missing schema explicitly. All original inputs,
outputs, observer sources, and the executable are rehashed afterward.

This document describes the required gate. It is not a passing report or
an SH-39 completion certificate.
