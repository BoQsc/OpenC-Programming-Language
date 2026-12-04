# Workbench Design v1

The owner-supplied light design is the visual target. Artwork is CC0-1.0;
software remains 0BSD. The single Windows x64 executable has a 12 MiB hard
ceiling. Native Windows components supply drawing, controls and fonts.

Implementation order:

1. Regenerate individual transparent icons, retain masters and final prompts,
   and deterministically generate embedded pixel resources with drift checks.
2. Freeze the preceding Classic UI source and exact executable before editing
   its presentation. Retain checksums and its qualification record.
3. Implement the native light shell: icon toolbar, menus, closable document
   tabs, expandable project tree, splitters and the combined status bar.
4. Add a plain-text-safe formatted editor with syntax colors, line gutter,
   Unicode selection, per-tab view state, undo and line/column indicators.
5. Add working Output, REPL and Program views, search, settings and contextual
   actions while retaining Run/Stop, autosave, reference and Explorer behavior.
6. Exercise real controls and file opens on an isolated Windows desktop,
   inspect rendered captures, verify size and complete the regression matrix
   on one final executable. Local tests must not activate the user's desktop.

Historical preservation is a source snapshot and checksummed Classic binary;
the maintained executable advances to Design v1. The source remains compatible
with the existing compiler pipeline; no language or ABI changes are required.

## Density

Compact is the default desktop density; Comfortable retains the larger chrome.
UI font/icon sizes are 13/16 logical units in Compact versus 16/20 in Comfortable.
Main toolbar, integration row and tabs use 40/30/30 units versus 56/42/42.
Project rows use 22 versus 26; status bars use 22 versus 26. Search width and
button padding are bounded so large windows do not magnify empty controls.
Tab close glyphs are 7/9 logical units, half their former size, while the 22/26-unit
close hit targets remain easy to click. Splitters and tree imagery use density
metrics. Windows DPI scaling remains enabled. Editor text defaults to 14 units
for new profiles and is configured independently; saved font choices survive
density changes and restart. Settings marks the active font and density.

## Rebuild and verify

Pane frames, the editor gutter, toolbar sections, output header and status bar
use shared DPI-scaled blue-gray rules. Flat output/search frames replace the
legacy inset border. Splitter hit regions sit between frames, not on their
visible edges. Status indicators are centered within their slots; all status
labels share vertical centering with a small optical inset for Segoe UI's ink
baseline. Hover outlines do not displace or surround the decorative status mark.
Rendered-capture checks verify the border colors and actual status-icon/text
ink alignment in Compact, Comfortable and narrow-window layouts.

Install the authoring-only dependency in `scripts/requirements-workbench.txt`.
Run `python scripts/refresh_reference.py` after editing assets or documentation;
`--check` is read-only and rejects drift. After changing command/keyboard source,
explicitly register it with `scripts/generate_sh29_reference.py --refresh-commands`
before refreshing. The 27 PNG masters, exact prompts and generated manifest live
under `icons/design-v1/`. Their compact premultiplied resources are compiled into
the executable; the program never reads external icon files.

Build with `compiler/selfhost/build_sh28.py --bootstrap PATH --generations 3
--output FRESH_DIRECTORY`. All generations must pass the complete-file 12 MiB
gate; compare stage 2/3 hashes for the native fixed point. Do not qualify a
different binary from the one copied into a preview or distributed to users.
Shipping self-bootstrap retains its 256 MiB private / 64 MiB working-set guards.
The launch-dispatch verifier separately builds a modified, instrumented compiler
fixture; its report explicitly uses a 256/96 MiB fixture budget. That fixture
is not distributed and is not evidence that the shipping 64 MiB guard passed.

`compiler/selfhost/verify_sh31_ui.py --executable PATH --output FRESH_DIRECTORY`
copies the executable alone, launches it on an isolated noninteractive Windows
desktop, exercises the real controls and captures wide/narrow rendered windows.
No desktop switch, foreground activation or cursor movement is used. Python and
Pillow are test/authoring tools only. The regression matrix includes this check.

`compiler/selfhost/verify_sh31_repaint.py --executable PATH --output FRESH_DIRECTORY`
samples owned live GDI surfaces through repeated Run/Stop and resize operations
on the same isolated desktop. It does not use PrintWindow or inject repaint
messages: those would conceal transient background wipes. The report retains
sample counts, invalid pixels and changed colors, not just a final screenshot.
It also checks retained GDI object counts after repeated paints. This is a
backing-surface regression probe, not a recording of visible compositor frames:
intermediate terminal colors while geometry is moving are reported separately.
Layout skips unchanged rectangles and captions, suppresses intermediate movement
paints and requests one buffered descendant repaint after placement. Parent
clipping and owner-drawn button erase handling keep child surfaces intact.
Owner-drawn controls compose into a temporary bitmap and copy the finished
control in one operation; every paint releases its bitmap and device context.
Output/Program switches share geometry and do not trigger a full relayout.

To run other message-driven GUI verifiers without disturbing a local user, wrap
their full command in `compiler/selfhost/gui_test_desktop.py --output FRESH_DIR
-- COMMAND ARGUMENTS`. Physical foreground/mouse and Explorer integration gates
belong on the hosted Windows desktop, not the user's active desktop.

The editor caches a bounded colored region (4,096 UTF-16 units), with 1,024 units
of backward prefetch. Scrolling inside it does not reapply formatting. A newly
exposed region is colored after 150 ms of scroll inactivity and never while
the editor owns mouse capture. Lexical context is retained from preceding source.
Wheel fractions are retained separately for vertical, horizontal and terminal
scrolling; zero-delta events do nothing. Normal Windows wheel line/character
settings are read without changing them. Ctrl/Shift wheel gestures stay native.
`verify_sh31_scroll.py` replays precision wheel and scrollbar messages on a private
desktop, including reversals, idle anchors, source preservation and terminal history.
It does not claim to emulate or certify a particular physical touchpad driver.
Its source/undo ownership stays in the shared plain-text document model. The
tree lazily loads at most 2,048 entries. Panel terminal grids/scrollback retain
the existing bounds. Window chrome and native dialogs follow the installed
Windows version; they are not bitmap replicas of the supplied illustration.
