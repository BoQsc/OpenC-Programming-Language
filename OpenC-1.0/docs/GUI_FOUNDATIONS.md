# GUI foundations: small contracts before a framework

Start with the [full reference](REFERENCE.md), then choose a lesson below.
These are six narrow, executable Windows x64 examples, not six different GUI
frameworks. Every generated lesson uses one shared host and a small configuration.
The host uses public script-evaluator scalar FFI and Windows system control classes;
it does not copy the workbench's compiler-private callback machinery.

| Lesson / Reference topic | Contract | What to change first |
| --- | --- | --- |
| [`example.gui-idle`](sh29_examples/gui-idle/README.md) | Block in GetMessage when no work is queued | Initial title and text |
| [`example.gui-bulk-text`](sh29_examples/gui-bulk-text/README.md) | Allocate once; publish 8192 rows once | Bounded data preparation |
| [`example.gui-event-batch`](sh29_examples/gui-event-batch/README.md) | Preserve event order; at most eight messages per batch and 32 pending application events | Small event handlers |
| [`example.gui-dirty-state`](sh29_examples/gui-dirty-state/README.md) | Read a dirty bit after posted input, not the entire document | Status publication on state changes |
| [`example.gui-layout`](sh29_examples/gui-layout/README.md) | Calculate first; move controls with intermediate redraw disabled; repaint once | Pure dimension calculations |
| [`example.gui-lifetime`](sh29_examples/gui-lifetime/README.md) | Normally destroy 128 hidden windows; release on early return too | Resource ownership and error paths |

In F1 Reference, find a topic, choose **Open example**, and then **Run (F5)**.
The separate lesson window stays open until closed. F6 toggles its layout.
F5 acknowledges changes, or requests a new event batch in the event lesson.
F5 never saves a file here. Automated execution must pass `--hidden` explicitly.
No lesson uses a timer, idle polling, forced foreground activation, or an automatic
close timer. Native EDIT handles ordinary text editing and scrolling.

## One source of truth

- Author `docs/sh29_examples/gui-foundations/host.p.in` and `catalog.json`.
- Run `python scripts/refresh_reference.py` to generate the standalone lessons,
  export manifest, reference topics, search index and embedded resources.
- Run `python scripts/refresh_reference.py --check` to reject stale resources.
- Run `python compiler/selfhost/verify_gui_foundations.py --executable BUILD/openc.exe --embedded --output FRESH_DIR`
  to verify exact-source behavior and measure the named binary.

The exported `task.p` is self-contained. Its README records canonical host and
source hashes; the repository also keeps a machine-readable provenance record.
Editing generated copies is not maintenance.
The regular shared-example gate also executes every hidden manifest case.

## Evidence is narrower than a design claim

Generation establishes source consistency, not runtime correctness. A hidden
case establishes normal creation, text publication, event ordering and destruction;
it does not establish visible frame quality. The private-desktop verifier adds
real native input, layout, idle CPU, memory, process USER/GDI resource observations
and normal Close behavior, without switching the user's desktop or moving input.
Its report identifies compiler, source and verifier hashes and keeps raw metrics.

The edit field's sent Win32 operations can execute while GetMessage is waiting
without returning a queued message. Consequently dirty-state publication in this
callback-free host is checked after **posted input**, not promised for every
out-of-band API mutation. A complete framework must handle native notifications
through a supported callback ABI rather than conceal this boundary with polling.

This suite is not the final reusable editor host. It does **not** qualify custom
callbacks, native linking of arbitrary Win32 externals, interactive frame resizing,
Night-mode consistency, DPI transitions, asynchronous workers, or flash-free
minimize/maximize/restore. General first-class callbacks are not currently a
publicly promised OpenC 1.0 capability. The editor's unresolved transition gate
must not be relabeled as passed by these lessons.

## Promotion to a reusable GUI base

Keep one state model, one layout calculation, one presentation mechanism and one
clear cleanup owner. Native paint handlers must not rearrange controls or start
application work. Add supported callback dispatch before generalizing this host.
Next qualify DPI/theme changes, large documents, worker cancellation and the full
window lifecycle using representative controls rather than an empty window.

Only promote a shared production host after actual frame recordings in both
themes, unchanged interaction budgets, resource bounds, and the complete same-build
matrix pass. The final compiler bundle must remain under 12 MiB. Keep physical
capture identity, OS/display settings and executable hash with that evidence.
Hosted functional CI is not evidence about every physical display refresh.
