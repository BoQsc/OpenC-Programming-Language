# Safe native portfolio component tests

The statistics fixture references the actual production
`sh39_benchmark_portfolio_statistics.p`. Build and run it using a parent-admitted
producer under the ordinary 256 MiB private / 64 MiB working-set guard with
hidden windows. Expected stdout:

```
benchmark-portfolio-statistics-contract-ok
```

It checks signed odd/even medians, all 31 x 5 x 2 fixed-ordinal side choices,
strict null-floor equality rejection, strict majority, fixed sample count,
nonnegative null floor and impossible win counts.

`projection.project.json` builds a small **OpenC** test-preparation program.
Pass the absolute forward-slash OpenC-1.0 directory and an owned output JSON
path as its two arguments. It references canonical sources plus the nine new
portfolio units without modifying shared files. Run the admitted producer's
`check --project=OUTPUT` on that projection with original guards. This is
semantic component validation, not a full build, source-matched compiler gate,
portfolio benchmark or qualification certificate.

After parent dispatch integration, run `tool benchmark-portfolio-contract` for
the additional marker/cut/pin/reducer contract checks. That command starts no
compiler, executes no generated fixture image and modifies no executable.
The real portfolio must retain four reports with 31 pairs, five observations
per side and two repeats; do not lower counts for a purported acceptance run.

The JSON measurements are local observed evidence only. Generated test
executables and the semantic projection are disposable, reproducible test
outputs, not shipping companions. No CI workflow change is included here.
