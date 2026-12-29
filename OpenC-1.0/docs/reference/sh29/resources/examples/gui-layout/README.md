# GUI foundation: calculate layout, then place controls

F6 switches between full-width and split layouts. Calculate dimensions before moving controls, suppress intermediate movement redraws, then request one descendant repaint. This is not a transition-frame qualification claim.

## Run

Open `example.gui-layout` in Reference, choose **Open example**, then **Run (F5)**.
The separate, fixed-size window stays open until you close it. Type in the editor;
F6 changes its layout. F5 acknowledges changes, or queues events in the event lesson.
Opening the source does not run it. The window does not request foreground activation.

```powershell
openc script task.p
openc script task.p -- --hidden
```

The explicit hidden mode creates real native controls, checks 1 text rows,
processes 32 ordered application events in batches of at most eight, and normally
destroys its windows. Success prints `gui-layout result=0`. A nonzero printed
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

Source SHA-256: `2c7750c1454fd941781952f7910d51a25444404919fe7710d1d2c9d97db9bbc6`.
Shared host SHA-256: `d46e121ea8a993ed830b6c1c2acef622595566578f78eb081264cacf01e471dd`.
The repository also keeps `provenance.json`; export needs only this README and `task.p`.
