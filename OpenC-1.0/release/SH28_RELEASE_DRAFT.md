# OpenC 1.1.0 SH-28 release draft

**Historical pre-publication draft, retained for the SH-28 qualification trail.**

Version 1.1.0 has since been published; see [current publication status](PUBLICATION_STATUS.md)
for the exact released binary and qualification link. The future-tense and
pending statements below describe the draft checkpoint, not today's publication
status. Later source-tree previews require their own qualification.

The candidate adds a single Windows x86-64 compiler/workbench executable with
native compilation, script execution, expression evaluation, persistent REPL,
project templates, a terminal workbench and native graphical workbench. Required
library content, templates and offline help are embedded. The planned complete
workbench baseline is Windows 10 1809+ and Windows 11. Generated native programs
remain independent executables. OpenC Core retains its 1.0 authority.

The complete executable target is 10 MiB and its hard ceiling is 12 MiB. File
size, features and resource evidence must identify one final SHA-256 and frozen
source fingerprint. Earlier SH-28 component successes are not release evidence.

Migration: `openc` with no arguments opens the terminal workbench when attached
to a terminal; redirected startup prints CLI help. Use `openc repl` for plain
persistent input, `openc tui` for the terminal view and `openc gui` for the native
window. Existing project build/check/run/fmt/test/info/LSP commands retain their
contract. Scripts and session commands are described in `docs/WORKBENCH.md`.
The tooling compatibility and acceptance record is
`maintenance/SH28_SCRIPT_SESSION_PROPOSAL.md`.

The 1.1.0 Hosted library adds `system.path.normalize(text) -> text` as an
ordinary OpenC export. It lexically normalizes Windows separators, dot/parent
components, drive paths and UNC roots while preserving UTF-8 names, without
filesystem access or a new OS dependency. Explicit source imports, native
programs and evaluator execution use the same body. See
`standard_library/system.path/README.md` for the boundary and failure behavior.
The six canonical Hosted modules currently expose 36 distinct module-qualified
function names and 47 signatures, counting overloads separately and excluding
resource type declarations. `io.print` has 12 signatures. These are authored API
inventory counts, not a claim that final overload/branch qualification passed.

Before release, retain passing final-source twenty-generation closure under
unchanged native memory guards; 278-fixture native conformance; Core and six
Hosted-module differential coverage; output ABI, cache and Windows regressions;
both complete interactive UI/terminal scenarios; bounded worker/parent/tree
resources and latency; copied-alone offline behavior; reproducible source and
EXE packages. Two independent clean hosted jobs must pass the same consolidated
matrix. Close all P0/P1 findings and reconcile metadata with actual evidence.

Publication and download-back verification are still required. No tag, release
URL, artifact digest, authorization timestamp, clean-run result or independent
review is invented in this draft. Published 1.0.0/1.0.1 assets remain immutable.
The qualification scripts do not commit, push, tag or publish.
