# SH-39 exact-image evidence

This is the completed native q48 run, not a combination of earlier component
passes. The OpenC-produced workflow, twenty-generation bootstrap and complete
87-gate qualification reports all pass on the same SHA-256
`bdcb20e2ec6e53616bdad5e064087324bb21ab89b93b17becef805fa4c23a067`.
The image is 12,548,608 bytes, 34,304 bytes below the 12 MiB goal.

`evidence-index.json` maps the reports' original absolute paths to portable
repository paths, byte lengths and SHA-256 digests. It is bookkeeping, not a
replacement verifier. Raw native reports have not been edited. Each ordinary
gate has its fresh family report, component receipt and execution measurement
under `gates/NAME/`; fast-lane reports are preserved too. The three direct
controller proofs reside in the complete `qualification.json` itself.

All twenty generated executables were byte-identical. Their index aliases
therefore resolve to the one retained qualified image at
`.github/bootstrap/openc-sh39-bootstrap.exe`, rather than retaining twenty
duplicate images. Original build records are under `bootstrap/`.

The administrator isolation audit's create, verify and removal reports are
under `administrator/`; all pass. Historical certificates and limits are not
rewritten. Comparative timing uses the agreed advisory policy; all five
retention workloads also met their historical timing targets in this run.
Dormant research remains explicitly deferred and old wrapper CLI compatibility
is not claimed. Git is an independent repository/release-check dependency,
not a compiler or ordinary script/runtime dependency.

The code and qualified bootstrap images are committed in
`7ce84df7abdf8af05acc36ab21f3df307d28b67e`. These source-addressed records are
outside the frozen compiler/project/CI input scope. The native frozen-source
recheck after copying evidence reproduced the original source-freeze digest.

The initial Git delivery omitted ignored files already present in that frozen
corpus. `qualification/SH39_DELIVERY.json` records their byte-identical delivery
in commit `e9a8cf7e310b9ec791a3a69db5c2136de5c4c3be`, and
`delivered-inputs.json` lists the added paths, lengths and original hashes.
The original certificate, evidence index and native reports remain unchanged;
the addendum corrects only the Git-source binding, not any execution result.

Byte-preserved historical CRLF workflows and generated end-of-file blank
lines retain their reviewed bytes; Git's whitespace checker diagnoses those
forms. No formatting pass was substituted for native qualification. GUI
requalification, stable-release qualification and publication are not claimed.
