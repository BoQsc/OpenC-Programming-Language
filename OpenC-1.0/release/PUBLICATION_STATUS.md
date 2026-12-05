# OpenC publication status

Current release: **1.2.0 PUBLISHED; SH-29 OFFLINE DEVELOPER REFERENCE**.

This canonical block describes the latest **stable** release. The separately
published 1.3.0-rc.1 prerelease is recorded below and does not replace it.

Checked against GitHub release metadata on 2026-12-04. The published release
is [v1.2.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.2.0),
published at `2026-12-04T11:02:14Z`, with one asset:

- Release commit: `6138b56a1a7d71c7ed77789f7dd6df48db28165c`
- Asset: [`openc.exe`](https://github.com/BoQsc/OpenC-Programming-Language/releases/download/v1.2.0/openc.exe)
- Bytes: `9,698,816`
- SHA-256: `fd86e0e84c90b962bb767c3e07211cfe209b8a07525672b01baf19a8452b717f`
- [Qualification workflow](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/47318807845)
- [Release metadata API](https://api.github.com/repos/BoQsc/OpenC-Programming-Language/releases/tags/v1.2.0)

All ten SH-29 gates passed on the exact released binary. The merge commit has
the same file tree as qualified source `3b1f3f4125d7bddf996e1f7d26a33f335f1faee0`.
The uploaded asset and its anonymous public download were verified byte for
byte; public-download smoke checks passed. The owner authorization and durable
publication record are in repository `.github/release-evidence/v1.2.0/`.

The executable is 9.25 MiB, below the 10 MiB aim and 12 MiB hard limit. Its
built-in `--version` still reports `OpenC 1.1.0`; its embedded publication page
retains the preceding v1.1.0 snapshot. These labels were retained to publish the
qualified executable without rewriting or rebuilding it. Use the release tag
and SHA-256 above to identify v1.2.0.

This status identifies the immutable published binary. Later source and
documentation edits do not change that asset or inherit its qualification.
See [the capability map](../docs/CAPABILITIES.md) for mode, platform and
library-bundling distinctions. Core remains at language level 1.0. Independent
external review is not claimed.

## Published 1.3.0-rc.1 prerelease

The owner authorized [v1.3.0-rc.1](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.3.0-rc.1)
as a **prerelease**, published at `2026-12-05T06:55:04Z`. Its sole executable is
[`openc.exe`](https://github.com/BoQsc/OpenC-Programming-Language/releases/download/v1.3.0-rc.1/openc.exe),
**10,906,624 bytes (10.401367 MiB)**, below the 12 MiB hard ceiling.
SHA-256: `7dd406a886cd6eb661e947f945408425c492912ed740ca90afae4950519e839b`.
The release/tag points at master merge `ac6c8be1e87092b874568269cb216c65cad8e358`,
tree-identical to locally verified source `87bee5aaf56a0f23f6bd8545e0fd5e1de0d777ac`.
The exact binary was uploaded without rebuilding or rewriting its 1.1.0 label
or embedded pre-publication snapshot. All 22 local UI/CLI groups passed; draft
and anonymous public downloads match, and launch/startup checks pass again on
the public download. Earlier release metadata, asset identities/digests and tags
were checked unchanged; v1.2.0 remains GitHub's latest stable release.

This does not claim SH-30 stable qualification or all-master-CI-green. Hosted
SH-29/SH-30 qualification of the verified source fails at the pinned bootstrap's
first current-source native link (unresolved relocation); runtime qualification
is skipped. The separate 64 MiB bootstrap working-set gate remains open, and
96 MiB local diagnostic builds do not satisfy it. Publication evidence and the
owner's explicit prerelease selection are in repository
`.github/release-evidence/v1.3.0-rc.1/`. Later documentation/resource refreshes
do not change this immutable binary or inherit its local qualification.

## Post-merge verification follow-up

The later automatic run [47320931973](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/47320931973)
rebuilt the same released hash. Attempt 1 timed out waiting for the first-run
Save As dialog; attempt 2 failed the workbench cancellation assertion. These
failures remain unresolved. The earlier complete passing release qualification
is retained separately; all-master-CI-green is not claimed. See
[verification status](../VERIFICATION_STATUS.md) and repository
`.github/release-evidence/v1.2.0/ci-followup.json`. The public asset is unchanged.

## Immutable 1.1.0 publication history

Version [v1.1.0](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.1.0)
published the SH-28 single-binary workbench at `2026-12-03T18:51:03Z`.
Release commit: `21b0df6b49202f632e17fdd40959ab8766a9e0e3`.
Its one `openc.exe` asset remains unchanged: `8,506,880` bytes,
SHA-256 `9e45c42a66b7c533c503ab117b42cba273811a98a7a1894e184574446d711b6d`.
[Qualification workflow](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/47171005020).

## Immutable 1.0.1 publication history

Status: **OWNER AUTHORIZED, TAGGED, PUBLISHED; SH-27 COMPLETE**.

The owner authorized candidate artifact `13174846904` from run `41512757985`
at `2026-11-02T20:41:04Z`. Publication occurred at `2026-11-02T20:46:07Z`.
All 16 public assets (121,829,675 bytes) match their approved SHA-256 digests.
Both the local release-ID completion and hosted publication workflow independently
downloaded and verified them. The immutable 1.0.0 tag and all 15 assets were
verified before and after publication.

- Release/tag: [v1.0.1](https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.0.1)
- Release commit: `06cdba3e0e4ba5e2539e45bd7f7d142d532347b4`
- Compiler SHA-256: `7c6f7bbaa5b9ed737a23c5779c560e54e0954d51f8756c412aad7f5ab05d42f5`
- Release-record SHA-256: `e6e0b1fbdd07941d3999080a09595e15acf9d62b968a6748f41bdd5474c1b4df`
- Standalone SHA-256: `7f4a786b5b9b84ab34f912f5df42d9aa246e31afad82f39be0afb2d9f8ab6d3f`
- Source SHA-256: `15b0905884fd4e0da0060b814fa20b01e205d865320d1e0b244cd5bd80cc27f4`
- VSIX SHA-256: `fe156d1f1b3bb98f9901eb4198f234a990481ee3863af0dc09b5ae61652e63a5`
- Publication audit: [41521487125, attempt 2](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/41521487125/attempts/2)
- Durable evidence: repository `.github/release-evidence/v1.0.1/publication.json`
  and its authenticated verification ZIP.

The first publication job created the draft but its tag lookup returned 404
for an unpublished draft. Completion used the release-ID API with the owner's
existing authorization, verified every draft byte before publishing, and
verified every public byte afterwards. The workflow's independent audit then
passed. The draft-lookup fix is a later source commit; release payloads and
tags remain unchanged. Independent review remains invited and unclaimed.

## Immutable 1.0.0 publication history

Status: **OWNER AUTHORIZED; TAGGED; PUBLISHED; 15/15 ASSETS VERIFIED**

The project owner authorized final publication at `2026-09-13T16:29:48Z`.
The hash-locked GitHub Actions workflow rebuilt the compiler to its exact
OpenC fixed point, passed the 19/19 native workflow and 278/278 conformance
corpus, reproduced the release set twice, and published the final release.

## Final published release

- source commit: `d0f77f6268154ac06f4206c01cd349b226b53c1b`
- annotated tag: `v1.0.0`
- published: `2026-09-13T17:08:01Z`
- release-record SHA-256:
  `0b7cdd6620bb9155651da8ab0e07f2eeae510295f7e7a40eed8f4a4f835a6467`
- standalone SHA-256:
  `f1f07b1e5c34d8a5fbbf70f89b8f117e6d2d1a20fae5d3c200a018d3e4e11f01`
- source archive SHA-256:
  `cd5a3dea4642e9587fa3a403ad07214915853e2916386698d2b4e344db4a69db`
- VSIX SHA-256:
  `081ff8dd6de0960b1981620b3151fbaf74bb12ce73f17afc78e32d38777c3828`
- release:
  `https://github.com/BoQsc/OpenC-Programming-Language/releases/tag/v1.0.0`
- workflow:
  `https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/34770148453`
- remote audit: 15/15 assets downloaded with matching byte counts and SHA-256
  digests

The workflow uses a pinned previous OpenC compiler only to rebuild the current
compiler. D, TinyCC, generated C, an assembler, and an external linker are not
invoked. Detached signatures remain optional because no public signing key has
been established.

The immutable RC8 and RC9 release-candidate records remain historical releases
and are not rewritten or relabelled. Independent review remains invited and
none is claimed. Linux and freestanding remain optional future targets.
