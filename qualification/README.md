# OpenC source-addressed qualification outputs

This directory records completed qualification results and admitted exact
executables. It is an output location, not compiler/tool implementation input.
The frozen input scope remains the complete OpenC-1.0 project and adjacent
non-binary .github CI/actions/scripts/publishing inputs and repository checkout
attributes when present, with their original
explicit generated-output exclusions. No freeze exclusion is widened here.

`SH39_QUALIFICATION.json` may be written only after twenty actual generations,
the complete 87-gate matrix and required administrator audit pass on the same
exact executable. It must identify actual size, binary SHA-256, source-freeze
SHA-256, bootstrap/report digests and evidence locations. Component passes,
warnings, an old certificate or a missing report are not milestone closure.

`SH39_ADMISSION.json` records that verified image's CI admission. Workflows
obtain it from the separately registered immutable input commit. Keep the
controller's actual hash in `OPENC_SH39_CONTROLLER_SHA256`; keep that input
commit in `OPENC_SH39_INPUTS_COMMIT`. Until registration exists, CI fails closed.
This README alone asserts no qualification, admission or release.

The completed SH-39 record is `SH39_QUALIFICATION.json`, with byte-exact native
reports and a portable index under `sh39/bdcb20e2ec6e5361/`. That original
certificate and its native reports are preserved unchanged.

`SH39_DELIVERY.json` corrects its initial Git-source-commit binding: Git-ignore
rules had omitted frozen qualification inputs that existed in the tested local
tree. Commit `e9a8cf7e310b9ec791a3a69db5c2136de5c4c3be` delivers the complete
8907-input corpus with the same input bytes, executable and frozen digest. It
does not claim another qualification run or import component passes. Current
`SH39_ADMISSION.json` names this corrected source commit; the original admission
is retained byte-for-byte under `history/`.

Keep future scratch work under `OpenC-1.0/build-output/`, not the registered
source corpus. Before source delivery, every input in the native frozen-source
manifest must be present in Git, including inputs matched by ignore rules.
