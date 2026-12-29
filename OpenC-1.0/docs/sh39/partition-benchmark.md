# Native paired source-partition benchmark

Implementation status: native development component exercised; historical CI
revision/bootstrap orchestration remains unported. This is not qualification.

`openc tool partition-pairs --baseline=EXE --candidate=EXE --project=PROJECT
--output=FRESH-DIRECTORY [--pairs=1..31] [--partitions=2..32]` implements the
maintained `benchmark_source_partition_identity.py` comparison in OpenC.
Defaults remain eleven alternating pairs and thirty-two source partitions.
Unknown, duplicate, malformed and out-of-range arguments reject with exit 64.
The destination must not already exist. Its parent must exist.

Each side builds a fresh module-COFF set with a linked executable and source
chunks fixed at one. Both retain the original 120-second deadline, 256MiB
private/Job limit, 64MiB working-set limit, ten-millisecond sampling, and 1MiB
combined captured-output ceiling. Every manifest must be COMPLETE with the
requested number of partitions; each actual object must match its recorded
SHA-256 and exact owned output path. Linked executables and ordered object
hashes must match between compilers. Rejected outputs are never executed.

QPC ticks retain sub-millisecond timing precision. Median values are stored
times two so even-sized samples remain exact. Passing still requires every
pair to improve and the candidate median to be at least twenty percent lower;
there is no noise allowance. Equal compilers do not receive an artificial pass.

The project and every top-level `source/*.p` file are bound using the original
length-prefixed raw-byte hash encoding, with sorted UTF-8 paths. Source files
are bounded at 16 MiB and the encoded inventory at 64 MiB; reparse points reject.
Source and executable hashes must remain unchanged after the experiment.
Only objects and executables with exact names inside freshly owned run
directories are removed. Small manifests, timings and the aggregate report
remain; the tool never recursively removes a supplied directory.

The companion `partition-pairs-check` command checks odd/even medians, exact
twenty-percent boundaries, all-pairs wins, and bounded decimal admission.
The two-file project under `tests/sh39/partition-benchmark` is a real native
COFF fixture, not a precomputed benchmark report.

## Native CI request

`tool partition-pairs-ci REQUEST.json` embeds the historical revision/bootstrap
controller. Its exact six fields are `schema` (the string
`openc.sh39.partition_identity_ci_request.v1`), `root` (repository), `seed`,
`baseline_ref`, `pairs` (a decimal string 3 through 31), and fresh `output`.
Unknown, duplicate, mistyped and budget/partition override fields reject.
The workflow retains eleven pairs, 32 partitions, its pinned baseline/seed,
30-minute deadline and 90-day evidence retention. Inner bootstrap/comparator
limits and the every-pair/20-percent gain conditions are unchanged.

Git is the named external revision-materialization dependency, not a first-party
implementation or ordinary compiler requirement. A randomly named owned OS-temp
checkout avoids deep Windows paths; a verified ownership marker and reparse
checks guard removal. Wrong hashes, changed markers and traversal names refuse
cleanup. The same-image worker retains bounded supervision and raw failures.

Current-source rejection by the old SH25 seed remains a failure, even though
the eligible historical comparison passes. The native caller is not evidence
of a qualified hosted controller or of current-source SH39 qualification.
