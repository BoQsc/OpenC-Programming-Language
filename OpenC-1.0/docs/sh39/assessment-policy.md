# SH-39 assessment policy v2

The user explicitly changed comparative improvement goals into guardrails and
warnings. This is a new assessment policy, not a rewrite of earlier evidence.
Historical qualification certificates, failed experiments and their original
threshold outcomes remain unchanged.

All 87 matrix entries and all 20 bootstrap generations still execute on the
same exact executable. Missing or malformed evidence, incomplete measurements,
wrong output, omitted tests, changed inputs, nonreproducible images, unported
first-party tools and absolute resource-limit violations remain failures.
The administrator audit remains required. GUI polish remains out of scope.

Timing gains, the historical 1.05 retention ratio and relative worker-memory
savings are advisory. New reports show the original thresholds, actual values,
whether each threshold was met, and warnings separately from functional
completion. A warning must never turn a crash, timeout, bad byte comparison,
missing sample or identity mismatch into a pass. Existing strict experiment
commands retain their strict modes for explicit research comparisons.

The executable target remains 12 MiB, with a separate 20 MiB architecture-review
warning. Actual size and deviation remain visible; neither advisory language
nor the warning threshold makes an above-target executable size-compliant.
The current integration continues to aim below 12 MiB.

Machine-readable policy: [assessment-policy.json](assessment-policy.json).
