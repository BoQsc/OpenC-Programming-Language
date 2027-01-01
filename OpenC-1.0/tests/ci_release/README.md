# Native qualified-artifact checks

Run from the repository root using the newly integrated controller:

```
openc.exe tool ci-release-check OpenC-1.0/tests/ci_release/check.json
openc.exe tool ci-release OpenC-1.0/tests/ci_release/inspect-historical.json
openc.exe tool ci-release OpenC-1.0/tests/ci_release/publish-missing-before-credentials.json
```

The first two commands should succeed when the selected historical fixture is
present. The third must fail before credential acquisition, network access,
output-directory creation, or publication. Unknown/duplicate request inputs must
exit 64. Use fresh output directories for each run.

`check-nested-output.json` must succeed without precreating any of its output
parents. Existing final output directories still fail closed.

The check request has exactly `schema`, `output`, `release_tag`, and boolean
`publication_required`. Its schema is `openc.ci_release_check.v1`. Empty tags
are accepted only when publication is not required; malformed nonempty tags
and missing publication tags fail before contracts, output creation, or full
qualification.

The historical fixture contains only stage20, four unchanged core reports, and
the three hash-referenced members for each ordinary gate. Thirteen gate rows
carry those references in `parallel_worker_row`; compiler/source identities stay
on the parent row. Three controller gates are proofs inside the core report.

Offline inspection checks source-byte identities but cannot authenticate a Git
commit label absent hosted provenance. `source_commit` is caller-expected there;
publication authenticates it against the current Actions run/attempt and artifact
metadata. Inspection neither reads the current source tree nor regenerates it.

Publication requires the trusted owner repository, an RC tag push or master
workflow_dispatch, same-run artifact metadata, an artifact name ending in
`-<run_id>-<run_attempt>`, and all five expected core SHA-256 values. Credentials
are transient; downloads use the existing token-free redirect implementation.
GitHub/WinHTTP and Windows hashing/file APIs are operating-system/network
dependencies, not extracted first-party tools. No interpreter, rebuild, resource
generation, or legacy v1.0.1 policy change is involved.
