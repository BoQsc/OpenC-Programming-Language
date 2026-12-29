# GUI foundation: track changes without copying the document

Ask the native edit control for its dirty bit, not its complete text, after each bounded batch. Update status only when the bit changes. F5 acknowledges changes; it does not save a file.

## Run

Open `example.gui-dirty-state` in Reference, choose **Open example**, then **Run (F5)**.
The separate, fixed-size window stays open until you close it. Type in the editor;
F6 changes its layout. F5 acknowledges changes, or queues events in the event lesson.
Opening the source does not run it. The window does not request foreground activation.

```powershell
openc script task.p
openc script task.p -- --hidden
```

The explicit hidden mode creates real native controls, checks 1 text rows,
processes 32 ordered application events in batches of at most eight, and normally
destroys its windows. Success prints `gui-dirty-state result=0`. A nonzero printed
result is a failed lesson even if the script command itself exits zero.
Do not treat terminating the process as successful cleanup.

## Scope and authority

This is a Windows x64 **script-evaluator scalar FFI** lesson using system window
classes. It does not depend on compiler-private callback hooks. It is not a native
linker, arbitrary callback, resizable-editor framework, Night-mode, or flash-free
transition qualification. Those remain separate engineering gates.
No timer, Sleep polling, automatic close, registry change, or file save is used.
One bounded UTF-16 allocation is published once. Application code does not read or
copy the entire document per keystroke; native EDIT manages its own text storage.
The native EDIT control manages editing and scrolling. Fonts/colors are Windows defaults.

The canonical host is `docs/sh29_examples/gui-foundations/host.p.in`; the lesson
configuration is `catalog.json` beside it. `openc tool reference --phase=foundations`
generates this self-contained source and README. Edit the canonical inputs, not
generated copies. Generation is not execution evidence. The verifier records the
exact compiler/source hashes, behavior, CPU time, memory and USER/GDI counts.
Physical-frame evidence is explicitly not supplied by private-desktop tests.

Source SHA-256: `52c300bdf5e214f279ef91e5f68563d7a34046032e49107eb353d6502f8d08f4`.
Shared host SHA-256: `d46e121ea8a993ed830b6c1c2acef622595566578f78eb081264cacf01e471dd`.
The repository also keeps `provenance.json`; export needs only this README and `task.p`.
