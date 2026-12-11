# SH-38 directory data report

Public, safe OpenC APIs only. Lists regular, non-reparse files in one directory
and emits a strict JSON object with `count` and `files` members. No recursion,
shell command, private FFI, text-built JSON, or Python implementation is used.
File order is the directory enumeration order, not a sorting guarantee.

```powershell
openc run --project=programs/SH38_DATA_REPORT/openc.project.json -- "C:\some folder"
openc build --project=programs/SH38_DATA_REPORT/openc.project.json --output=data-report.exe
```

The source-authored `system.data` module is explicitly registered by this local
project; embedding and global library registration are separate integration
work. The compiler's GUI-subsystem executable may require explicit shell waiting
as documented in the main CLI reference.

Exit codes: `0` success, `2` wrong arguments, `3` operation failure, `4` report
capacity exceeded. Errors go to stderr. Success emits one JSON line on stdout.
Limits: 4,093 files, 1 MiB stored filename bytes, 4,096 JSON nodes, depth eight,
and 1 MiB serialized UTF-8 output. JSON escaping can make serialized output larger
than the stored names; that condition fails rather than truncating the report.

The example demonstrates `TextList`, owned `JsonDocument`, typed array edits,
exact number lexemes, revision-safe reacquisition, serialization, and explicit
no-fail scope cleanup. Every successful JSON edit invalidates all prior node
handles; the array is reacquired from the current root before the next edit.
