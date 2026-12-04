# OpenC runtime implementation

The released Windows x86-64 Hosted compiler emits its runtime support through
OpenC's first-party x64/PE32+ backend. Normal native builds do not require the
C runtime sources in this directory, a C provider DLL, TinyCC, D, Python, an
external assembler/linker or a Microsoft CRT. Windows system DLLs still provide
the operating-system services used by generated programs.

Start with the [developer reference](../docs/REFERENCE.md) and
[capability map](../docs/CAPABILITIES.md) for the released baseline, current
preview and target limits. The [SH28 qualification runbook](../docs/SH28_QUALIFICATION.md)
describes verification of a particular compiler revision; this README is not a
new qualification report.

## Current implementation references

- [Native runtime emission](../compiler/selfhost/source/backend_native_runtime.p)
  implements the generated Windows runtime boundary.
- [Native runtime dispatch](../compiler/selfhost/source/backend_native_runtime_part2b.p)
  and [PE image emission](../compiler/selfhost/source/backend_native_image.p)
  connect language operations, Windows services and generated executable layout.
- [Hosted library sources](../standard_library/openc.project.json) define the
  public `system.*` surface. The [Windows module reference](../standard_library/WINDOWS_MODULES.md)
  describes the separate, bounded `windows.*` wrappers.

These implementation mechanisms implement the
[Core language rules](../standard/core/OpenC_Core_Current.md); they do not define
an alternative set of language semantics.

## Retained providers and historical reproduction

| Source area | Role |
| --- | --- |
| [common/source](common/source/) and [windows](windows/) | C ABI/runtime and Windows provider sources retained for earlier generated-C/bootstrap and differential-audit paths. They are not required providers for the normal released native compiler. |
| [source/openc/runtime](source/openc/runtime/) | Retained D bootstrap/reference runtime. |
| [linux](linux/), [freestanding](freestanding/), [providers](providers/) | Additional authored provider/target material; presence in the repository does not establish a supported or qualified release target. |

Earlier C/D runtime build results belong to their corresponding historical
milestones and matching source snapshots. See the [common runtime notes](common/README.md).
Windows x86-64 Hosted remains the supported reference-implementation target;
Linux and freestanding sources do not enlarge that claim.
