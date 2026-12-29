# OpenC product constraints

- Deliver OpenC as one self-contained executable, including its compiler,
  scripting/evaluation runtime, editors, reference, libraries and first-party
  tool implementations. A companion interpreter, extracted tool payload or
  helper executable is not a substitute for an embedded implementation.
- Keep 12 MiB (12,582,912 bytes) as the executable size goal. At 20 MiB
  (20,971,520 bytes), explicitly review the architecture and reduce size.
  The warning threshold is not a replacement target. Report actual size and
  deviation honestly; do not describe an above-goal image as below the goal.
- Preserve historical qualification certificates and their original limits.
  New qualification must bind the complete required matrix to one exact binary.
  Component passes and unsupported gate placeholders are not milestone closure.

# Development workflow

- Implement maintained first-party automation in OpenC, not Python,
  PowerShell or batch wrappers. Name genuine independent comparison tools and
  operating-system dependencies explicitly; do not relabel an unported
  first-party verifier as an independent oracle.
- Work on independent major tracks in parallel, with clear file ownership.
- Keep development/test windows hidden or minimized whenever possible. Do not
  disturb the computer user or capture unrelated windows.
- Keep logs bounded and avoid retaining redundant build trees. Do not terminate
  unrelated user processes or delete unrelated files.
