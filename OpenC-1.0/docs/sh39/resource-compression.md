# Bounded resource packing

The embedded decoder and packet format are unchanged. The native generator
can choose a shorter deterministic packetization using the same 64-KiB history,
130-byte maximum match, literal blocks of at most 128 bytes and 256 matching-key
candidate bound. A backwards minimum-cost pass chooses literal or match packets.
It uses the original greedy result on ties and only replaces it when strictly
smaller. Allocation or codec validation failures stop generation.

`openc tool resource-codec-check` retains all seven original byte-exact greedy
goldens, including empty, incompressible, repeated and maximum-size inputs. It
additionally checks compact output length, determinism and exact decompression.
The greedy compressor's output hashes and the runtime decoder are not rewritten.

The v192 generator reduces 164 embedded resources from 839,361 to 821,355 packed
bytes, and forty icons from 68,445 to 67,234 bytes. Actual generation takes
20,985 ms and 25,860 ms respectively on the development machine. The rebuilt
v193 image is 12,580,864 bytes, 2,048 below the 12-MiB goal, while also containing
the new worker-tradeoff implementation. This is measured component evidence,
not an attribution of the whole image-size difference to compression.

Regenerate with `openc tool resources --root=ROOT` and
`openc tool assets --root=ROOT`, then rebuild. Read-only `--check` reports drift
without overwriting outputs. A complete freshness pass and same-image
qualification are still required after subsequent source changes.
