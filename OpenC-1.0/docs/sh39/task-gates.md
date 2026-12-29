# Retained SH38 tasks controller

Entry: `unsafe bool sh39_task_gate(text compiler, text root, text output,
text gate_name, ref DBuffer report)`. The accepted name is `sh38-tasks`.
Register `compiler/selfhost/source/sh39_task_gates.p`; it calls the existing
library/capture helpers without changing their signatures. Parent owns dispatch
and qualification registration. No qualification-core file is changed here.

The compiled registry pins `tests/sh39/task-gates/inventory.json`. It retains
all 14 API cases in native and CLI-script modes plus all five maintained
pipeline cases in both modes: **38 observations**, with no check-only PASS.
Sources come from the literal `verify_sh38_tasks.py` table and the actual
`programs/SH38_TASK_PIPELINE/main.p`; no Python is executed and no old report
is imported. The helper is freshly checked/built by the supplied compiler.

Retained checks include prompt output before stdin, separate exact stream
limits, child exit/EOF, timeout/cancellation/backpressure, 64 KiB stdin draining,
the memory Job, invalid launch/bounds, 128 failed launches, full structured
argv/environment/cwd, 96 early-return/pending-input cleanups, 64 loop-scope
cleanups, exact stream/error/exit assertions, and the independent file marker
proving consumer execution before producer exit. The two permitted diagnostic
line orders are compared exactly, never by dropping stderr.

The controller uses private JsonState/DBuffer/raw Win32 and existing guarded
capture; generated programs use public system.task. Runtime bounds remain
128 MiB private/Job-private, 64 MiB working set, 1 MiB combined output and
90 seconds. Compiler checks/builds retain the existing 256 MiB private/
Job-private and 64 MiB working-set guard. Processes are Job-assigned before
execution, not attached after their effects occur.

Fixture safety repairs are explicit in the inventory: an unexpectedly successful
negative constructor is closed before returning the original failure code.
Every required error code remains asserted. The structured-output status guard
is split before reading out values; its exact argv/env/cwd assertion remains.
These are cleanup/definite-initialization repairs, not new expected results.

## Executed checkpoint

- `build-output/sh39-library-gates/tasks-component.exe` builds with old pool2.
- `tasks-1/report.json`: 0/38 on the earlier ports image, blocked by missing
  embedded SDK sources. Not treated as qualification.
- `tasks-2/report.json`: **32/38** on `openc-automation.exe`, immutable inputs.
  The remaining six observations expose unexpected-success cleanup omissions
  and a compound out-status guard in the retained fixtures. These have now
  been repaired and repinned; fresh execution is required.
- `tasks-4/report.json`: **PASS 38/38**, with unchanged compiler/source. The
  controller resolves the Unicode working directory through GetFullPathNameW
  before passing it to both the task and its exact expected-output assertion;
  mixed-separator paths are not excused by loosening that assertion.
- The target image is 14,235,648 bytes: above the 12 MiB goal, below the 20 MiB
  redesign warning. A component pass cannot certify the size goal or all SH39.

The stable public Task resource accessor is covered separately by
`library-gates-task-snapshot.p` and its closed-value ownership negative.

Fresh `ports4-tasks-1/report.json` is **PASS 38/38**, with unchanged inputs,
on the exact `openc-ports4.exe` used for all four fresh library gates:
SHA-256 `cbfb46088b4983e0458b5bdaef8fbb6164ee15afce1974f51bb82249898de2e5`,
15,371,776 bytes. No earlier task observation is substituted into this result;
the image remains above the 12 MiB goal.
