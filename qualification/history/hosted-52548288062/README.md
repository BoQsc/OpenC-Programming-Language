# Hosted SH-39 attempt 52548288062: failed qualification

These are unchanged native reports from
[the hosted run](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/52548288062)
at commit `91328af69ae3110ff9ba4f89ca68ef85857b0cde`, attempt 1.
They are **not a passing qualification certificate or publication authority**.

Twenty generated executables are byte-identical to the admitted predecessor,
SHA-256 `bdcb20e2ec6e53616bdad5e064087324bb21ab89b93b17becef805fa4c23a067`,
12,548,608 bytes. All 87 matrix entries execute; 86 pass. Dependency closure now
passes. Only `sh39-ci-controller` fails, with 74 of its 75 cases passing.

The checkout correction works: comparing this manifest to local q48 finds only
the intentional `.gitattributes` policy change among all 8,907 input entries.
The fourteen historical LF files and all project inputs match their original
bytes. The frozen manifest's top-level absolute roots differ by host too, so
cross-host equality is evaluated per input, not by equating manifest digests.

The remaining failure is the publication-set test's project-relative output
assumption. Its report requires 39 observations but records only 13. All thirteen
in-process observations pass; twenty-six real CLI observations never start
because `.oc/w/...` is outside the project root and the helper returns early.
The nine-family release-contract runner correctly rejects that incomplete set.
The fix must execute all 39 observations using the test's owned fixture root,
not lower counts, skip CLI checks, move evidence into frozen source inputs or
relax the publication verifier's relative-path policy.

The ten reports/text files here are copied byte-for-byte from GitHub artifact
`18167593868`, 30,131,705 bytes, ZIP SHA-256
`022b95fd3371cd8aea3a001c126a859289eb0d54155e4c7b2d6a30799e340a24`.
Their native absolute paths and failed status remain unchanged. The original
passing local q48 certificate applies only to its named predecessor image;
it does not qualify a subsequent fixed compiler. Any new executable still
needs its own complete same-binary hosted qualification before publication.
