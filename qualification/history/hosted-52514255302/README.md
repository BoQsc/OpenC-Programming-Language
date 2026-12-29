# Hosted SH-39 attempt 52514255302: failed qualification

This is the byte-preserved diagnostic evidence from
[the hosted run](https://github.com/BoQsc/OpenC-Programming-Language/actions/runs/52514255302)
at commit `dc31cb7a57670013823503c05ae8d7e7259722ef`, attempt 1.
It is **not a passing qualification certificate or publication authorization**.

The native bootstrap completed twenty byte-identical generations of SHA-256
`bdcb20e2ec6e53616bdad5e064087324bb21ab89b93b17becef805fa4c23a067`,
12,548,608 bytes. The complete matrix executed all 87 entries and passed 85.
`sh39-dependency-closure` and `sh39-ci-controller` failed. No timeout or resource
limit was waived and no passing local/component row is imported into this run.

The dependency audit reports launcher content/SHA drift for
`.github/scripts/sh26_release.py`. The CI controller reports failed retained
release evidence, local archive and publication-set contracts. Comparing the
native hosted and local frozen manifests identifies fourteen repository-CI
inputs changed by LF-to-CRLF checkout conversion, including the pinned
historical qualification JSON. All 8,907 input paths are present, and every
project input matches the locally qualified corpus. The executable itself is
unchanged. Correcting checkout attributes is not a new compiler build or a
passing replacement for this failed run.

These thirteen reports are copied unchanged from GitHub artifact
`18153397595`, 30,124,139 bytes, ZIP SHA-256
`5d35855d667bdb428c54b3560a94b24850bacf3b645f8babe69cbf8c09819964`.
They retain their native absolute hosted paths. This README is bookkeeping,
not an independent verifier. The twenty identical executables are not copied
again; their exact bytes already reside in the admitted bootstrap image.

- `source-freeze.json`: hosted input identities.
- `bootstrap.json`: twenty-generation observations.
- `workflow.json`, `qualification.json`: complete failed workflow/matrix.
- `dependency-closure.json`, `dependency-audit.json`: launcher drift.
- `ci-controller.json`, `release-contracts.json`: failed CI contract family.
- `release-evidence-contracts.json`, `release-local-contracts.json`,
  `release-set-contracts.json`: retained failing release-contract observations.
- `qualification.stdout.txt`, `qualification.stderr.txt`: bounded native summary.

The original passing local q48 certificate and all historical certificates
remain unchanged. A future corrected hosted result must be recorded separately
and must pass the complete matrix before publication.
