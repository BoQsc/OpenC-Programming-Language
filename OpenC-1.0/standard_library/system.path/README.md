
# `system.path`

Status: **CANONICAL OPENC SOURCE AUTHORED; 1.1.0 FINAL QUALIFICATION PENDING**

Implementation source:

```text
standard_library/system.path/source/path.p
```

The authored contract covers explicit path values, joins, names, parents, and target separators. The normative Hosted specification remains authoritative when implementation behavior differs.

OpenC 1.1.0 adds the ordinary source export:

```c
export text normalize(text value);
```

It performs lexical Windows path normalization without accessing the filesystem.
It accepts `/` and `\` separators and emits `/`, removes `.` components, and
resolves `..` against preceding ordinary components. Leading parents remain in
relative paths; rooted paths cannot ascend above their root. UNC server/share
components are preserved. Drive-relative paths remain drive-relative, and UTF-8
component bytes are preserved. A trailing separator is removed except at a root.

| Input | Result |
| --- | --- |
| empty text | `.` |
| `alpha/../beta` | `beta` |
| `../../alpha` | `../../alpha` |
| `alpha\./beta\..\世界` | `alpha/世界` |
| `C:/alpha/../beta` | `C:/beta` |
| `C:alpha/../beta` | `C:beta` |
| `//server/share/../alpha` | `//server/share/alpha` |

The implementation returns empty text if allocation or UTF-8 decoding fails.
It does not check whether a path exists or resolves through filesystem links.
Native and evaluator execution use the same OpenC body and typed IR; no PathCch
or other new OS normalization dependency is required.

This is an additive Hosted library export for the 1.1.0 candidate, making the
previously accepted compiler builtin spelling available through an explicit
`import system.path`. It does not change Core grammar or replace the existing
Hosted 1.0 minimum contract. Full same-binary qualification remains required;
earlier component observations are not a release claim. Historical D provider
source remains optional comparison material under
`standard_library/source/openc/std/system_path.d`.
