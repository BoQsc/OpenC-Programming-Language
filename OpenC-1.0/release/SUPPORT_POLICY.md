# Support policy

Start with the [developer reference](../docs/REFERENCE.md) and
[capabilities and availability](../docs/CAPABILITIES.md) for the current language,
library, execution-mode and platform boundaries.

## Current supported release

OpenC **1.1.0** is the published compiler/workbench release. OpenC Core remains
at language level **1.0**; the tooling version does not rename the Core standard.
The supported release target is **Windows x86-64 Hosted**. The complete workbench
baseline is Windows 10 version 1809 or later, or Windows 11.

The published single `openc.exe` includes native compilation, bounded scripting
and expression evaluation, a persistent REPL, starter projects, a terminal
workbench and a graphical workbench. These facilities are released features,
not blanket future work. Their mode-specific limits remain part of the support
boundary. See [publication status](PUBLICATION_STATUS.md) for the exact immutable
binary and qualification record, and [standalone use](STANDALONE_WINDOWS_README.md)
for delivery instructions.

Native Windows code generation is part of this Hosted release. That does not
qualify every separately authored Native interface/provider, Linux,
freestanding or ARM64 target, or Concurrent proposal. Repository source and
metadata alone do not establish another supported target.

## Previews and historical versions

Later local workbench integration previews, including desktop startup changes,
automatic scratch saves, Explorer actions and file-association controls, are
not the public 1.1.0 binary. Component or GUI test results do not establish full
release qualification for those previews. The capability map identifies the
current distinction.

Published 1.0.x assets and their evidence remain immutable historical records.
Corrections require a new artifact/version; documentation updates do not alter
an existing release's bytes, identity or qualification scope.

## Service and maintenance terms

OpenC is provided without warranty under its applicable licenses. Support is
best-effort. Compatibility, maintenance duration, response time, backports and
binary availability are not guaranteed. Security and errata handling follow
[SECURITY.md](../SECURITY.md) and [the errata policy](ERRATA_POLICY.md).
