# Rationale

SH-28 established script entries and retained sessions without replay; SH-37
qualified source-local imports, public typed libraries and everyday programs.
SH-38 should build on those rather than turn the evaluator into another
language or bypass Core rules through convenient spellings.

`text(...)` says what it constructs and supports explicit primitive formatting.
`print("Hello, ", name)` and `write(path, "Hello, ", name)` need no temporary
text value. Commas remain ordinary argument separators. One canonical name
avoids permanent alias proliferation. Existing `text.concat` remains a
compatible detailed API, not the required beginner-facing path.

The hard parts are shared semantics, cleanup and stable data ownership, not
printing aliases. A terminated script boundary must release owned resources;
EOF cannot become a plausible empty line; a cancelled transfer cannot masquerade
as a complete file. Native and persistent execution must share those answers.

Typed completion operations make high concurrency possible without prematurely
specifying closures, cross-thread borrowing or general asynchronous syntax.
Independent active-traffic tests prevent marketing idle sockets as capacity.
Document revisions similarly allow useful live work without a rendering engine
or unsafe arbitrary code replacement.

Earlier authority consulted: `maintenance/SH28_SCRIPT_SESSION_PROPOSAL.md`,
`compiler/design/COMPILER_ARCHITECTURE.md`,
`standard/tooling/OpenC_Tooling_Current.md`,
`standard/core/security/OpenC_Core_Security_Model.md`,
`standard/native/OpenC_Native_Current.md`, `docs/SH37_QUALIFICATION.md` and the
preserved `proposals/0001-concurrent-foundation` research. The separate historical
archive is not claimed to have been reviewed here. Research is not an implemented
contract and an internal native callback is not a public callback language feature.
