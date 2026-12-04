# OpenC compiler implementation

The canonical compiler is authored in OpenC `.p` under
[selfhost/source](selfhost/source/), with its module list in
[selfhost/openc.project.json](selfhost/openc.project.json). A previous OpenC
compiler builds the next Windows x86-64 compiler. Normal compilation uses the
first-party native x64/PE32+ backend, not the retained D driver or historical
Python bootstrap frontend.

Start with the [developer reference](../docs/REFERENCE.md),
[capability map](../docs/CAPABILITIES.md) and
[self-hosting entry point](selfhost/README.md). For exact source freeze,
bootstrap and final-matrix procedures, use the
[current SH-29 qualification contract](../docs/SH29_QUALIFICATION.md).
SH-29 is complete in published [1.2.0](../release/PUBLICATION_STATUS.md); the
[qualification record](../VERIFICATION_STATUS.md) binds all ten passing gates
to source `3b1f3f4` (tree-identical merge `6138b56`) and the exact binary.
Later documentation edits do not inherit that qualification.

| Directory | Role |
| --- | --- |
| [selfhost/source](selfhost/source/) | Active OpenC compiler, unified CLI, language service, native backend and workbench implementation. |
| [selfhost](selfhost/) | Canonical compiler project, qualification tools, current external verifiers and retained historical evidence/reproduction tools. |
| [source](source/) | Legacy D compiler implementation retained as reference/audit material, not the active `.p` compiler tree. |
| [bootstrap](bootstrap/) | Explicit bootstrap paths and historical material. |
| [backends](backends/), [targets](targets/) | Backend/target contracts and platform integration material. Their presence does not qualify every target. |
| [design](design/), [matrices](matrices/) | Implementation design and rule/grammar work records; historical status statements must be read in their milestone context. |

The compiler implements the [current language standard](../standard/core/OpenC_Core_Current.md)
and reports specification defects; implementation files cannot silently redefine
OpenC. Historical reproduction instructions remain available in the self-hosting
notes, separately from current native-build instructions.
