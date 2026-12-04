# SH-30 — practical guide and full reference

SH-30 provides two reading paths with the **Full Reference first**. The
Practical Guide teaches useful tasks with short explanations and complete
programs. Language Foundations and Engineering Practices explain the same
code's contracts, failure paths, ownership and target/mode boundaries. Both
paths use correct code; type qualification is independent of execution mode.

## Content and shared authority

Authored templates live in `docs/sh30/authoring/`. The generator
`scripts/generate_sh30_guides.py` includes canonical allowlisted source files
and expected cases from `docs/sh29_examples/manifest.json`; it never invents
an execution pass. Edit those sources, not generated Markdown or packed data.
The generated manifest `docs/reference/sh30_guides.json` binds each inclusion
and expected case to its source hash and document. All eight examples and
twenty cases are represented in the Practical Guide; deeper reference pages
reuse the same sources. Actual candidate execution is checked separately.

The public library and normative Core/Native rules remain authoritative.
SH-30 does not introduce new import/name-resolution semantics or broaden the
supported platform/evaluator scope. Short `File` declarations in the samples
must build and execute under the same checks as their other resource code.

## Complete single-candidate gate

Freeze authored inputs and generated outputs. Bootstrap through pinned history
and at least three native generations; require a byte-identical fixed point.
The complete PE file must be at most **12 MiB**, with a 10 MiB aim. Native build
memory remains bounded by 256 MiB private / 64 MiB working set. Every runtime
gate must bind the same final executable SHA-256 and frozen source fingerprint.

The SH-30 final runner retains all ten SH-29 gates: generated reference,
reference links, SH-29 negative generation probes, source registration and
inventory, strict copied-alone offline reference/examples, graphical/terminal
reference workflows, workbench regressions, first-run GUI and Windows
integration. It adds SH-30 generation/drift probes, GUI harness regression
checks, shared-example execution bindings, and both-path navigation with the
Full Reference first: fourteen required gates in total. A failed or
partial matrix cannot be replaced by component successes or another binary.

The shared-example gate consumes the same candidate's complete offline example
report, verifies source/manifest identities, and checks every declared case's
actual stdout/stderr/exit/file assertions. Authored expected results alone are
not execution evidence. Generation checks reject missing/unknown/escaping
includes, stale source/result text and incomplete path coverage.

## Quiet development and hosted UI checks

Local test windows start minimized without activation wherever possible;
console children remain hidden. Use only owned window/control messages, never
move the pointer or activate foreground windows. Checks requiring actual
visible layout, native file dialogs or Explorer should run on the disposable
hosted Windows desktop rather than disturb the current computer user. Do not
relax the assertions to count minimized/hidden content as a visual pass.

The `example.window` GUI regression follows Reference → Open example → Run,
then F5 in the same editor. Each run must expose a separate visible,
non-minimized window, remain open beyond the old 1.2-second timer, and finish
successfully after a normal Close message. A further Run/Stop checks window
cleanup and preservation of the source editor. The shared unattended manifest
case passes `--hidden` explicitly and still requires exact output and normal
exit. These interactive and hidden paths use the same embedded example source.

The GUI gate also checks native horizontal tabs, per-file dirty text and undo,
caret/selection/scroll restoration, duplicate/case/hard-link file identity,
failed opens, close Cancel/Discard, saves and save collisions, and a running
program's source/Stop ownership across tab switches. Six simultaneous cold
file opens must converge on one GUI with all six tabs. The Windows integration
gate opens `.p` files through the actual registered Shell verb, requires the
short-lived launchers to exit successfully and the known GUI PID/HWND to be
reused, then reopens a dirty file without reloading or duplicating its tab.

## Reproduce

From `OpenC-1.0`, choose a fresh evidence directory:

```powershell
python scripts/refresh_reference.py --check
python compiler/selfhost/register_sh29_sources.py --check
python compiler/selfhost/verify_sh30_final.py --freeze-source --output build-output/sh30/proof/freeze
python compiler/selfhost/bootstrap_sh28.py --generations 3 --output build-output/sh30/proof/bootstrap
python compiler/selfhost/verify_sh30_final.py --compiler build-output/sh30/proof/bootstrap/candidate/stage3/openc.exe --bootstrap-report build-output/sh30/proof/bootstrap/bootstrap-result.json --source-freeze build-output/sh30/proof/freeze/source-freeze.json --output build-output/sh30/proof/matrix
```

Strict firewall isolation needs administrator rights on the qualification host;
ordinary product use does not. CI runs on commits/PRs and manual dispatch, keeps
the exact candidate and evidence, and never publishes a release. Commit/push
and publication are distinct actions. Mark SH-30 complete only after the whole
matrix passes together. Later source changes require their own qualification.
