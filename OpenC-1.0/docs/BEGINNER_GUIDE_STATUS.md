# Beginner guide status

The [progressive developer guide](DEVELOPER_GUIDE.md) and
[canonical runnable examples](sh29_examples/README.md) are now authored. The
guide leads from a complete native program through arguments, Unicode,
recoverable failure, a two-module report tool, scope cleanup, scripts/eval,
and a bounded Windows UI lifetime.

Reference remains the primary lookup entry point: begin with the
[developer reference](REFERENCE.md), [capability map](CAPABILITIES.md), and
[public declaration catalog](reference/API_CATALOG.md) when inspecting a
facility or checking its precise contract. Lessons do not replace those rules.

The [example manifest](sh29_examples/manifest.json) defines eight examples and
20 expected-result cases. Local development checks built all five native
projects and exercised all cases against Association-Toggle-Preview-04,
compiler SHA-256
`b454dbd1477063daa4ea1b128143cf7504480811894d8a1dbd356b6fbb18f733`.
Checks compared exact UTF-8 streams, exit codes, expected file bytes and absent
outputs, including expected failures. The UI script created and destroyed its
own hidden HWND and exited normally. No compiler rebuild was used for this
development proof.

This completes the authored progressive path and its development execution
proof. It does **not** declare the whole SH-29 milestone, offline extraction,
final-candidate qualification, or a new release complete. Those gates require
the shared reference generation, freshness checks, same-binary example rerun,
and copied-alone UI qualification described in the
[documentation work order](DEVELOPER_REFERENCE_PLAN.md). Native and evaluator
examples retain explicit mode boundaries throughout.
