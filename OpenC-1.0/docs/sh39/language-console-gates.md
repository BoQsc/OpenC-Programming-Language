# Retained language and console runners

These embedded OpenC ports are implementation work, not a qualification
certificate. Legacy authorities remain hash-bound inputs, not executed or
relabeled as independent oracles.

## Language

`sh39_language37_gate` retains all 23 cases from
`compiler/selfhost/verify_sh37_language.py`, in both module orders. Every case
uses public check, native build and script execution; the 20 accepted native
programs are also executed with their original exit oracle. The complete run
therefore requires 46 case rows and 158 actual process observations.

The LF and CRLF diagnostic cases retain Unicode byte-offset-to-line/column
checks in both check and build stderr. Failed builds must not publish an
executable. Generated source and both project descriptors are bound separately;
writing the script descriptor does not overwrite the native input descriptor.

## Console

`sh39_console37_gate` retains both native and script console-input cases from
`compiler/selfhost/verify_sh37_console.py`: `Ada 世界🙂`, an empty line and
`last`, with exact saved UTF-8 output. It does not replace console input with a
redirected file. Each callback runs inside the same candidate executable and
creates its own hidden console, verifies its sole owner and hidden state, then
writes Unicode key records only into that console's `CONIN$` buffer.

The existing capture path is unchanged by default. An explicit hidden-console
entry selects `CREATE_NEW_CONSOLE`, `STARTF_USESHOWWINDOW` and `SW_HIDE`, while
retaining suspended launch, pre-resume Job limits, sampled memory enforcement,
timeout and owned-tree cleanup. The tested child inherits that console and also
receives a bounded kill-on-close Job. No Python relay, global keyboard input,
visible console or user-process termination is used.

Platform contracts: [console creation](https://learn.microsoft.com/en-us/windows/console/creation-of-a-console),
[Unicode console input](https://learn.microsoft.com/en-us/windows/console/writeconsoleinput),
and [input-record layout](https://learn.microsoft.com/en-us/windows/console/input-record-str).

Actual complete-run observations are required before enabling either runner
for final qualification. Source presence or successful parsing is insufficient.
