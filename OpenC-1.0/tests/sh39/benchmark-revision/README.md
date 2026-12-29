# Paired-revision native component checks

`openc.project.json` compiles the actual production model unit. Pass this owned
directory as the test executable's single argument. It checks the policy and
binary64 decimal-rounding model, emits both valid first-file workloads, and
prints `benchmark-revision-model-contract-ok`. The generated source files can
then be compiled and executed under the ordinary 256/64 MiB limits. Expected
program exit is zero and stdout/stderr are empty.

These are functional source-generation tests, **not** a three-pair or reduced
workload performance acceptance run. The real workflow generates all eight or
four files, bootstraps both revisions three times, and observes all requested
pairs under its explicitly preserved original 512/512 MiB profile.

`projection.project.json` builds a native semantic-test preparation program.
Its arguments are the absolute forward-slash OpenC-1.0 directory and an owned
output project JSON path. It references canonical sources plus missing frozen
portfolio dependencies and the six new revision units. It changes no shared
project and no frozen source, and copies no source tree. Run the producer's
guarded `check --project=OUTPUT` only as mutable component validation.

Raw `*-measurement.json` observations distinguish component build, model test,
valid workload build/execution, projection preparation and semantic check.
They are not release certificates or CI migration closure. The full bootstrap,
paired performance run and post-registration embedded command tests remain
parent-owned validation steps. No GitHub dispatch, commit, push or publication
is performed by these tests.
