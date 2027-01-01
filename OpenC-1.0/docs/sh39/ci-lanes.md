# OpenC CI lanes

Use `.github/workflows/openc-sh39.yml` for current CI and manual qualification.
Reusable callers use `.github/workflows/openc-native-checks.yml`, which contains
only read-only verification jobs. The central entry calls the separate publisher
after successful full qualification; read-only callers never request an elevated
publication job, even a skipped one.
First-party checks execute inside OpenC. Official SHA-pinned checkout and artifact
actions are platform transport, not first-party JavaScript implementations. Their
Node runtime is not an OpenC product dependency. Windows APIs and Git for Windows
used by native qualification remain explicit OS/tool dependencies.

## Select a lane

| Trigger or reusable inputs | Checks | Publication |
| --- | --- | --- |
| Push to any branch; pull request | Guarded current build, offline CI contracts, four read-only freshness checks, small compiler-runtime component | Never |
| Owner repository push of `v*-rc.*` | Same build/contracts/freshness, then exactly 20 generations and all 87 gates on one stage20 image | Same qualified artifact only |
| Manual `full=true`, `publish=false` (defaults) | Full qualification on an owner-repository branch | Never; no release tag required |
| Manual `full=false` | Fast checks | Never |
| Owner master dispatch with `full=true`, `publish=true`, `release_tag=RC_TAG` | Full qualification, then promote that artifact | Explicit RC tag only |
| Reusable `preflight_only=true` | Current build, offline contracts and freshness | Never |
| Reusable `component_gate=NAME` | Current build/contracts/freshness and one explicit component | Never |

Full runs require `BoQsc/OpenC-Programming-Language` and never run for pull
requests; forks receive fast checks. Publication additionally requires an owner
RC-tag push or an explicit master dispatch. Empty tags are valid for inspection
and nonpublishing contracts. Publication requires a valid RC tag and rejects a
missing/invalid tag in offline contracts before starting the long matrix.
Native policy also rejects reserved historical versions; use an authorized new
RC version, not a historical tag. No synthetic tag is created for testing.

The reference and release-integrity wrappers remain manually dispatchable and
reusable, without automatic triggers. Legacy preflight/component arguments remain
compatible. A reusable call without scope inputs still defaults to full on
trusted owner refs; ordinary push events have no such reusable input defaults
and select fast. The 75-case `sh39-ci-controller` group is explicit/full work,
not an ordinary-commit check. The active release workflow is now only the reusable
same-artifact publisher; manual users start the central workflow. Historical
workflows and certificates are unchanged.

Only superseded automatic fast jobs cancel one another. Full/manual/component
runs use run-and-attempt-specific groups, so ordinary pushes cannot cancel them.
Publication uses a separate per-tag lock with cancellation disabled. GitHub's
default queue may replace a pending publication for the same tag, but does not
cancel the running publication.

## Bootstrap and admission

Maintainers set `OPENC_SH39_INPUTS_COMMIT` to the immutable admitted-input commit
and `OPENC_SH39_CONTROLLER_SHA256` to the exact controller digest. Missing input
registration fails closed. The selected owner-repository commit supplies the
admitted controller, historical SH-27 comparator and `qualification/SH39_ADMISSION.json`.
The current admission records SHA-256
`7bcea70e668564a288effe5087430fae0aee24d10e2afc292837d6248c7c2eb1` at
12,546,048 bytes: 36,864 bytes below the 12,582,912-byte goal. This is input
identity, not a size claim for the new build.

One inline OpenC script uses the admitted executable's embedded script
runtime to preserve `GITHUB_PATH` and append native tool directories. It does not
implement checks, compilation or publication. It also creates fresh `.oc` and
`.oc/current` output parents: the compiler does not implicitly create them.
Job-default custom shells support
the workspace expression; subsequent step shells use static executable names
resolved through the runner's PATH. Relative executable shell paths are not
assumed to resolve against the checkout.

Automatic fast jobs have a 25-minute outer timeout, explicit components 60
minutes, and full jobs 360 minutes. Native child resource guards stay unchanged.
The four read-only freshness operations avoid eight redundant whole-tree scans.
The following runtime component, explicit component, or full controller checks
the original frozen tree again; full qualification retains every source check.

The admitted controller freezes source, including active workflow bytes, then
directly measures one uncached build of the canonical compiler project:

```text
openc-sh39-bootstrap.exe tool measure --output=.oc/build.measure.json --timeout-ms=180000 -- .openc-sh39-inputs/.github/bootstrap/openc-sh39-bootstrap.exe build --project=OpenC-1.0/compiler/selfhost/openc.project.json --output=.oc/current/openc.exe --timings="{0}.timings.json" --no-cache
```

The run body is inert `{}`. `{0}` supplies only a unique compiler timing filename;
`.oc/build.measure.json` is the fixed native receipt. The hosted runner's initial
executable token must be space-free. `tool measure` alone is not a success gate:
it can return zero for a completed child with a nonzero exit.

Before fast/full work, the new image runs `tool ci-build-check REQUEST` with strict
`openc.ci_build_check.v1` fields `schema`, absolute `root`, absolute `compiler`,
absolute `measurement`, and `output=WORKSPACE/.oc/build-check.json` (a file). It
requires observed child exit zero, original resource guards and an actual compiler
image no larger than 12,582,912 bytes. A missing image fails shell launch; the old
input image is not a fallback. The check exports `compiler_sha256` and
`compiler_bytes` through `GITHUB_OUTPUT`. Its scope is build-only-not-qualification.

Next, `tool ci-release-check REQUEST` uses schema `openc.ci_release_check.v1` and
fields `schema`, `output=.oc/c/release-contracts`, `release_tag`, and boolean
`publication_required`. The latter is true for RC-tag pushes or a manual publish
request. This native offline check includes build-receipt rejection contracts and
early tag validation; no credentials or remote publication are required.

Freshness operations use the current image's exact digest and frozen source.
They check reference, assets, resources and source registration without
regeneration. Full native workflow uses that same source, the current image as
explicit seed, and the historical comparator. Exactly 20 generations and the
complete 87-gate matrix bind one exact stage20 executable. Component passes are
not milestone closure. Historical certificates retain their original limits.
The 20 MiB architecture-review warning is not a replacement for the 12 MiB goal
or publication ceiling.

## Same-artifact publication

After full native success, the current image invokes `tool ci-release REQUEST`
with schema `openc.ci_release_request.v1`, operation `inspect`, root `OpenC-1.0`,
artifact root `.`, a fresh output directory, `source_commit=github.sha`, and an
optional `release_tag`. Native inspection verifies full qualification and image
size, then exports `compiler_sha256`, `compiler_bytes`, `workflow_sha256`,
`bootstrap_sha256`, `qualification_sha256`, `source_freeze_sha256`, and
`source_commit`. The action's `artifact-id`/`artifact-digest` and native hashes
become successful predecessor job outputs.

The qualified artifact contains `.oc/w/bootstrap/stage20/openc.exe` and bounded
native JSON/text evidence, not intermediate executables or entire build trees.
Its layout retains the `.oc` prefix. Reports-only artifacts contain no executable
and expire after three days. Qualified artifacts and publication reports expire
after fourteen days. Failed/incomplete qualification cannot supply publication.

Only publication jobs receive `contents: write` and `actions: read`. All build
and check jobs stay contents-read-only; no checkout persists credentials. The
publisher downloads only the predecessor's immutable artifact ID from the same
run, with no external run selector or name/pattern search. The pinned official
download action rejects transport digest mismatches.

Before any downloaded code executes, the old admitted controller runs `tool ci`
operation `assetscheck`, compiler set to the downloaded stage20 and
`compiler_sha256` set to the trusted predecessor's native hash. This old operation
hashes the compiler and checks that expected identity before launching any child;
it also checks the image remains unchanged afterward. It receives no `GH_TOKEN`.
Old `freeze` is unsuitable here because it requires compiler/controller identity.
The downloaded stage20 then runs token-free `ci-release inspect`. Only the next
`publish` step receives `GH_TOKEN`; native publication rechecks every expected
binding before any write. Publication never rebuilds or regenerates the image.

### Native request contract

`inspect` has seven fields: `schema`, `operation`, `root`, `artifact_root`,
`output`, `source_commit`, `release_tag`. Output is a fresh directory containing
`inspection.json`, not a JSON filename.

`publish` uses those fields plus five string hashes:
`expected_compiler_sha256`, `expected_workflow_sha256`,
`expected_bootstrap_sha256`, `expected_qualification_sha256`,
`expected_source_freeze_sha256`; numeric `run_id`, `run_attempt`, `artifact_id`;
and string `artifact_sha256` (the upload action's digest). Compiler bytes are
independently recomputed and ceiling-checked, not an extra request field.

Native promotion authenticates source, tag, artifact/run/attempt identity and all
bound evidence. The overall run is still `in_progress` during same-run promotion;
the qualification predecessor's success is enforced by `needs`, not by requiring
the entire run to have completed. Reusable callers may expose an outer workflow
reference, so native policy must not assume a single central filename.

Do not publish another release merely to test these lanes. Run local offline
contracts and lint, then dispatch the central workflow with `publish=false` for
a hosted full test. Actual publication needs a separately authorized RC request.

## Official references

- [Events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows) and [workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax): caller event inheritance, branch/tag filters, typed inputs and permissions.
- [Concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency): running/pending cancellation behavior.
- [Secure use](https://docs.github.com/en/actions/reference/security/secure-use): least privilege and full commit-SHA pins.
- [Verified download action commit](https://github.com/actions/download-artifact/commit/9000827ccba6bdab643e8b6fd33ac0654aef8333) and [its metadata](https://raw.githubusercontent.com/actions/download-artifact/9000827ccba6bdab643e8b6fd33ac0654aef8333/action.yml): official v8, artifact-ID transport, digest mismatch errors.
- [Runner shell handler](https://github.com/actions/runner/blob/main/src/Runner.Worker/Handlers/ScriptHandler.cs) and [executable lookup](https://github.com/actions/runner/blob/main/src/Runner.Sdk/Util/WhichUtil.cs): required `{0}` and absolute/PATH shell resolution.

Existing official checkout/upload pins remain
`11d5960a326750d5838078e36cf38b85af677262` and
`ea165f8d65b6e75b540449e92b4886f43607fa02`. These are transport dependencies,
not replacements for first-party native verification.
