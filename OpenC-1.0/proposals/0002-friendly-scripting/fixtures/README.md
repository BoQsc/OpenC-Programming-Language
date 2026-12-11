# Fixture obligations

`scripting.json` is authored expected behavior, not an output snapshot. The
scripting verifier consumes it without rewriting expected values. Every case
runs in eval, script and native-script mode unless its explicit scope is Core.
Negative cases and missing features fail normally; there is no skip/pending
pass switch. REPL observations additionally check retained state and no replay.

`network-load-profile.json` is the committed base budget and driver contract.
The full qualifier additionally requires a machine-specific resolved profile
created before testing, bound to this base's hash, the exact driver and frozen
source. Reference desktop hardware must not be reported as CI hardware. Do not
edit targets after a failed measurement to manufacture a pass.

Project override cases run in the configured file contexts (script and native
script). Plain eval has no project configuration interface and is covered by
the unchanged default cases. A replacement `system.script` retains ordinary
fixed signatures and behavior; only immutable SDK source or a byte-identical
copy receives the closed-family lowering. The copy/mutated-copy pair shares
the same declarations and differs by an added newline, not shadowing rules.

Core float-provider observations additionally run the independent 35-vector
raw-IEEE oracle through a minimal manifest containing no SDK modules. Both PE
and module-COFF outputs are copied alone and executed; these are two required
scripting rows, not another top-level gate.

Native convenience-failure fixtures require a `called from` frame with the
actual original user filename, exact expression line/UTF-8 byte column and
source excerpt. A location in SDK code alone is insufficient. Cleanup order and
absence of partial output remain independent assertions. The native tooling
provenance route rejects missing/duplicate markers, mismatched source paths and
invalid/forged expansion maps; a same-named ordinary Core function never gains
tooling privileges. A separate cross-mode fixture requires an explicit unsafe
region even in a real script entry.

The seven maintained acceptance programs belong under `programs/`, not here.
Their integration verifier must emit success/failure observations for each
program using this same compiler hash. Missing source/project/README or an
unimplemented verifier is a qualification failure.

Additional required negative fixtures belong with their owning track: JSON
precision/depth/UTF-8; HTTPS invalid certificate/hostname/redirect; partial
download/timeout; HTTP malformed/slow/disconnected clients; cancellation races;
stale document revisions/invalid Unicode ranges; truncated/overflowed PE/COFF.
Use independent expected values and an external network client/driver, not an
OpenC server validating its own replies with the same parser.
