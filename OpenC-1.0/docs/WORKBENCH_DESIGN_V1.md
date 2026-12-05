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
5. Add a unified Console and optional Interactive Session, search, settings and contextual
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
Choosing an editor font size always reapplies it, even when it is already checked.
It also clears temporary editor zoom, making the same menu choice a reset to the
configured size without changing source text, selection or undo availability.

## Large-document input

Native text transfer uses bounded Windows UTF-8/UTF-16 conversion rather than
per-character conversion loops. Workbench buffer clearing and overlapping moves
use the existing native memory primitives. Caret line/column calculation reads
only the current line rather than walking the whole document twice per key.
Highlighting retains a neutral-token checkpoint before the viewport; edits at or
before it invalidate that checkpoint, as do whole-buffer replacements and font
resets. Multiline lexical context is retained by restarting at a token boundary.
Adjacent equal-style tokens form one run, and already-correct native runs are
left alone rather than clearing and reapplying the entire visible palette.
Edits that cannot change quote/comment/escape boundaries update only intersecting
syntax runs and their neighbors; pending safe edits merge into an adjusted dirty
range. Structural edits, viewport changes and full replacements retain full visible
recoloring; the lexical-context and palette rules are not disabled for speed.
Model-to-editor updates apply only the changed range, avoiding whole-document
reloads for Undo/Redo and leaving unchanged text in place during navigation.
The 1 MiB source cap, UTF-8/LF saves, model Undo/Redo and syntax colors remain.

`verify_sh31_typing.py` types at the start, middle and end of 512/900 KiB Unicode
documents in both themes, including slower input that allows highlighting
between keys and dense-code fixtures. It gates posted-character/native-paint acknowledgement at 50 ms
p95 / 150 ms maximum, checks exact saved bytes, line/column reporting and
Undo/Redo, and checks lexical-cache invalidation after edits before the viewport.
These are private-desktop native timings, not physical-display compositor times.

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
paints and requests one descendant repaint after placement. Parent
clipping and owner-drawn button erase handling keep child surfaces intact.
Owner-drawn controls compose into a temporary bitmap and copy the finished
control in one operation; every paint releases its bitmap and device context.
One ordinary native child owns the complete client scene. Layout and complete
repaint run synchronously after native `WM_WINDOWPOSCHANGED` processing; no frame-window DC is held across
a geometry change. Native frame buffering is established at creation and never
toggled. A held scene DC groups complete layout/paint batches; every ordinary
paint releases its DC promptly.
Scrolling, typing and responsiveness verifiers remain mandatory.
Microsoft describes the DC-lifetime tradeoff in
[The Old New Thing](https://devblogs.microsoft.com/oldnewthing/20171018-00/?p=97245).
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
It does not claim to emulate or certify a particular physical touchpad driver
or a real mouse's native modal scrollbar drag.

Build identity is computed once from the running executable's SHA-256, not
injected from a mutable Git checkout. The GUI title shows 12 hex digits;
Settings > Copy build information and `--version` expose the complete hash and
executable path. Copying or renaming an identical executable retains its ID.
The native bootstrap's byte-exact fixed point is unchanged by this scheme.

Inactive tab close gestures intercept mouse-down before the native tab control
can select the tab and move the active close-button overlay. Mouse capture
tracks the original tab serial until release; releasing outside or losing capture
cancels. Clean inactive closes do not reload the active editor. The Design v1
verifier sends full down/up gestures, including cancellation, nonadjacent tabs,
active selection preservation and unsaved-change Cancel/Discard dialogs.
Border painting is deferred while child rectangles are being rearranged, so
reentrant native editor resize/erase callbacks cannot mix old child coordinates
with the new parent height. The final repaint draws the complete settled chrome.
Its source/undo ownership stays in the shared plain-text document model. The
tree lazily loads at most 2,048 entries. Panel terminal grids/scrollback retain
the existing bounds. Window chrome and native dialogs follow the installed
Windows version; they are not bitmap replicas of the supplied illustration.

Explorer double-click startup opens or reuses the GUI without arguments. Only
the launch's own newly allocated console is detached. No arguments in an existing
terminal or with redirected handles prints the generated versioned header/help;
`edit [FILE.p]` opens the GUI editor and `edit --tui [FILE.p]` opens the terminal
editor. `gui`, `tui` and the Shell's `--open` remain explicit compatibility routes.
The GUI title says OpenC Editor. The primary toolbar has one Run/Stop control,
driven by build/evaluator/program state, and Ctrl+Enter runs from the source pane.
Find input is hidden when dismissed and retains its query behind the Find button.
The editor context menu uses the shared document history and native Unicode
clipboard operations; it is available by right-click, Menu key and Shift+F10.
`verify_sh31_commands.py` covers these workflows on a private desktop, including
scoped keyboard modifiers on owned input queues without global input injection
or changing the user's clipboard. The final regression matrix includes it.

The Project divider is a full-height, eight-logical-pixel drag target beside the
header and tree, with a horizontal resize cursor, minimum/maximum bounds and
capture-loss cleanup. Both drag and keyboard resizing persist the same width.
Untitled tabs generate their integer-suffixed basename when created, then reuse
it on automatic save, Run, Copy Path and Show in Explorer. Recovery files still
live in the existing Scratch directory; no existing user files are renamed.
File-location buttons move from the toolbar to a tab context menu. The menu pins
the clicked tab's serial, so an inactive tab remains the target even if indexes
shift. Clipboard/Shell actions are deferred out of the native menu callback;
background-tab location resolution preserves the active editor and its edits.
`verify_sh31_tab_files.py` exercises drag/capture/persistence and file-action
routing using the current source snapshot with only the clipboard/Explorer
boundaries replaced by private test-file providers. The instrumented executable
is test machinery, not the shipping binary. It checks stable names, exact Unicode
contents, active/inactive targets and collision refusal without changing the
user's clipboard. The report records both compiler and fixture identities.
Actual Explorer selection remains a separate hosted Windows Shell integration
gate; local tab-menu tests do not launch the user's Explorer.

Buttons use native Unicode Win32 tooltips, including icon-only controls and the
reference reader. Tool descriptions include applicable shortcuts and dropdown
actions. The shared tooltip manager owns each text buffer until the tooltip
control releases it, updates Run/Stop and association text on state changes,
scales wrapping for DPI changes and destroys tooltip windows before their owner
controls. Tab-close hit targets have a close-specific hint. No icon assets,
external documentation files or extra runtime are required.

Double-clicking any letter, digit or underscore within a source identifier selects
the entire identifier, including leading, repeated and trailing underscores.
For example, either half of `somename1_somename2` selects the whole name.
Punctuation still separates identifiers; other text retains native selection
behavior. Selection uses RichEdit UTF-16 indices, including after non-ASCII text,
and does not change source or undo history. `verify_sh31_commands.py` exercises
full mouse double-click sequences at every character of representative names.
Both halves of each glyph are checked, including the final character before a
separator or the end of the document; nearest-caret hit testing is adjusted to
the character under the pointer.
The same selection fixture is reused in Night mode by `verify_sh31_night.py`.
Tool information uses the Win64 layout through `lParam` (64 bytes), compatible
with both system common-control versions rather than requiring the newer
reserved field. `verify_sh31_tooltips.py` checks every actual button, dynamic
labels, tab-close hints and native wrapped popup rendering on a private desktop.

Settings > Night mode persists the `DesignV1.night` flag alongside density,
font and pane sizes. One palette mapping covers editor syntax, labels, borders,
native control colors and owner-drawn surfaces. Dark icon strokes are tinted
from the original embedded pixels on each change, retaining alpha and colored
symbols; tree images blend against the active background rather than white.
Theme changes preserve source, undo history, selection, scroll and pane sizes.
The terminal keeps its ANSI palette. Native popups/dialogs and the separate
reference reader retain their Windows appearance; the title bar requests the
documented DWM dark-frame attribute when available. No undocumented theme API,
new icon files or runtime dependency is used. `verify_sh31_night.py` exercises
the real Settings toggle, rendering, syntax, Run, persistence and light-mode
restoration on a private desktop without activating the user's screen.

Night-mode scrollbars are standard SCROLLBAR controls with editor-owned paint
and input, positioned over the backing controls' native scrollbar rectangles.
Their range/page/position is synchronized with the original controls; accessible
scrollbar identity and state remain available. RichEdit dragging uses 32-bit
scroll coordinates rather than packing positions into 16-bit scroll messages.
The original light-mode scrollbars are retained and revealed when Night mode is
disabled. Arrow repeat, capture cancellation, wheel forwarding and keyboard
navigation are handled without private Windows theme APIs or system changes.
Tree custom draw overrides active/inactive selection colors. Night-mode tabs
paint their entire client surface with flat borders, retaining native tab layout
and hit testing. Border-style changes explicitly refresh cached nonclient frames.
Default editor colors are reapplied after text/font replacement, and highlighting
covers long visible lines rather than stopping at a fixed 4096-unit window.
`verify_sh31_night_chrome.py` inspects every scrollbar/corner, selected rows and
long-line colors, and exercises drags beyond 65535, arrows, repeat, cancellation,
keyboard navigation, resizing and light/night restoration on a private desktop.

The editor is constructed hidden, with no class background brush that can erase
the client area white. Theme, fonts, source, syntax, tab geometry and the full
window title are prepared before showing it or publishing the reusable-window
property. Scrollbar geometry is synchronized inside layout and native control
resize/text/paint callbacks, with a reentrancy guard rather than an idle-loop-only
update. A backing control's WM_SETREDRAW pause retains its dark scrollbar covers;
the temporarily cleared WS_VISIBLE flag is not mistaken for an intentional hide.
Scrollbar rectangles are mapped into editor-client coordinates before size checks,
so crossing a negative virtual-screen coordinate does not expose a light bar.
Theme changes suspend the native editor, project and output controls' repaint,
without clearing root visibility, then invalidate client and nonclient frames
together. All native control-color
fallback brushes are reapplied consistently, including button, dialog and
scrollbar color requests during restoration. DWM attributes and
SWP_FRAMECHANGED are applied on first show and theme/composition notifications;
state changes update layout without forcing another frame calculation.
Maximizing is not required to initialize a caption.
`verify_sh31_night_lifecycle.py` checks normal captions before any maximize,
synchronous scrollbar geometry and redraw-pause retention, stresses resize,
theme/composition messages, restore and Run/Stop, and samples owned GDI surfaces
for white. Show-state changes serialize with the sampler's DC reads, avoiding
sampling a window minimized between the visibility check and pixel read. Pixels
are checked between completed show-state transitions, not inside compositor
animations. Private-desktop backing samples and DWM attributes are not claimed
to be physical compositor-frame or hardware-display verification.

UI RAM observation validates process creation times along parent chains and again
after opening measurement handles. Reused PIDs cannot adopt older orphaned user
applications into the observed tool tree. This corrects ownership only; RAM and
latency thresholds are unchanged.

## F1 Reference Design v1

The offline graphical reader now uses the same native presentation and Night
palette as the editor, without a WebView, external fonts or runtime asset files.
Full reference remains first. The five navigation actions retain F1, Alt+Left,
Alt+Right, Ctrl+F/Ctrl+L and Enter; unavailable history/example actions are disabled.
Topics have compact bold identifiers, related links have their own pane, and the
current-page header returns to the index through its small close target.
The footer shows readiness and the page's actual source filename.

The read-only RichEdit page formats headings, source attribution, code and safe
internal topic links while retaining the complete canonical resource text for
copying, searching and verification. Internal links navigate in the same reader;
external addresses are not automatically launched. This is native text formatting,
not an HTML browser or a promise to interpret every Markdown extension.
Open example still creates a separate editable copy in the existing editor and
never runs it. CLI and terminal reference views retain their canonical resources.

Drag the vertical separator to resize Topics, or focus it and use Left/Right.
Drag the horizontal separator to resize Related links, or use Up/Down.
Reader pane sizes use separate INI keys and do not overwrite editor font or panes.
Topics' ellipsis menu provides search, index, pane reset and Night mode.
Night mode is shared through the editor's existing per-user setting; already-open
reader and editor processes follow changes within their bounded polling interval.
The reader shares palette, recolored embedded icons, dark scrollbar rendering and
interaction, fallback brushes and native DWM-frame initialization with the editor.

Thirteen separately regenerated transparent CC0 icon masters, exact prompts,
reference artwork and a deterministic embedding manifest live in
`icons/reference-v1/`. `generate_workbench_icons.py` embeds them alongside the
existing editor family and checks source/pixel hashes and codec round trips.
The software remains 0BSD; no new runtime dependency or license restriction is added.

## Simplified execution surface

Run/Stop is the primary execution action; every Run starts a fresh program or
script. Tools replaces the whole-document Evaluate button. Console is the single
default compiler/output/live-input surface; it does not switch between duplicated
Output and Program tabs. Ordinary logs and live VT data use one bounded terminal
model instead of duplicating every program stream into another buffer.
Program input is forwarded only while a live non-build child owns Console.
Idle Console and evaluation transcripts remain read-only and support selection/copy.

Interactive Session is optional: Tools, F6 or Ctrl+R opens its tab and OpenC-code
field without executing the document. Tools and the source context menu can
evaluate only the selected UTF-16 range, converted to canonical UTF-8 boundaries.
Its values/transcript are independent of fresh Run and Console. Clear removes the
visible transcript without dropping bindings; Reset clears the session, including
cancelling only a busy evaluator, not a concurrently waiting program. Closing the
optional view hides its controls but retains values until Reset/context change.
CLI eval/script/repl and the TUI's existing evaluation shortcut remain available.

`verify_sh33_console.py` checks default control visibility, real Tools menus,
fresh execution, persistent values, selection-only evaluation, scoped Clear/Reset,
Console compiler errors, Unicode/empty program input, Stop while waiting, an
evaluator reset beside a live program, optional-view closure and Night rendering.

`verify_sh32_reference.py` opens the reader through actual editor F1, verifies
canonical text and native formatting, clicks an inline link, navigates history,
opens an example tab, manipulates splitters and dark scroll thumbs, checks shared
Night mode in both directions and inspects rendered light/dark client surfaces.
All windows run on an owned private desktop without switching desktops, moving
the cursor, touching the clipboard or changing real file associations.
These are native backing-surface/DWM checks, not physical compositor capture.

### One reader per editor

F1, the Reference button and editor `:docs` / `:search` requests share one
reader per editor window. Repeated requests while the reader starts do not
launch additional processes. Plain F1 brings the existing reader forward,
restores it if minimized and preserves its page, history, selection, scroll
and maximized state. Explicit topic/search requests navigate that same reader.
Closing the reader allows F1 to recreate it; terminated readers are recoverable.

Each editor retains its own reader process handle and identity. Two editors
do not steal one another's readers, and independently launched `docs --gui`
windows remain independent. Discovery verifies a live process, window PID and
executable identity rather than matching a title alone. Startup discovery waits
for the fully initialized visible window. Bounded Unicode IPC only copies a
reference query; it never compiles or executes code. Requests are processed
outside the receiving callback. The editor releases its tracking handle at
shutdown without terminating the independent reader.

`verify_sh32_reference_instance.py` exercises actual F1/button startup bursts,
same-HWND/PID reuse, native thread activation, minimized/maximized restoration,
unchanged reading position, topic/search/history, two editors in the same profile,
an independent standalone reader, normal close and forced owned-child termination,
and reader survival after its editor closes. All test windows use a private desktop;
native activation is not claimed to be physical foreground-compositor capture.

## Responsive, ordered presentation

Editor and Reference layouts collect geometry and visibility changes into one
bounded native deferred-position transaction. Selected pane contents are committed
before the new controls are painted. Reference navigation replaces the page,
formatting, related links, title and history controls before releasing redraw;
ordinary navigation repaints changed surfaces rather than the whole toolbar.
Initially hidden windows remain hidden until their first layout is ready.

Both message pumps preserve FIFO ordering and yield after 128 messages or 8 ms,
so queued input cannot indefinitely starve worker feedback and presentation.
Small source buffers share one redraw per bounded pump slice, not one full repaint
per queued character. Buffers >= 64 KiB retain RichEdit's incremental painting;
disabling redraw for each character would repeatedly relayout a large document.
Large-buffer model copies coalesce until 32 ms of input idle, with a 250 ms maximum
interval during continuous typing. Native text/caret/dirty feedback is immediate;
Save, Run, tab changes, theme changes and close explicitly synchronize first.
Syntax formatting does not apply stale model ranges while this copy is pending.
Reader formatting coalesces consecutive code lines
and applies link overrides afterward, avoiding repeated per-line font reflow.
Light/Night icon pixels are decoded and tinted once per window. The reader keeps
the native DWM binding loaded instead of reopening it for each frame transition.
The reader keeps
an immutable indexed catalog and bounded color-span cache; changing its palette
preserves selection, scroll, fonts, hidden separators and link effects instead of
reparsing/reformatting the page. Hash verification of embedded resources remains
mandatory. Shared Night changes notify only matching executable/profile windows;
settings polling remains a fallback for external changes.

Reader requests have monotonically increasing sequence IDs. Duplicate/older
requests cannot replace newer content or reset the reading position. A stalled
reader costs at most a 25 ms send attempt before the editor returns to its loop;
bounded retries and asynchronous restore replace long synchronous cross-process
window operations. There is still only one reader per editor.

`verify_sh34_ui_responsiveness.py` measures settled native content/paint for pane
and file-tab switching, resize, both splitters, F1 restore, shared Night changes,
reference navigation and Run/Stop feedback. Local operations target p95 <= 50 ms;
full document/shared-theme transitions target p95 <= 100 ms, with a 150 ms maximum
for either class on the test host. Cold reader startup is measured separately
(<= 1 s); a 1503-character queued burst must preserve exact order and save bytes
within 2 s. The separate large-document typing gate retains its 50 ms p95 budget.
The test also stalls only its owned reader UI thread and checks editor response,
latest-request ordering and idempotent IPC. Performance checks run without other
qualification jobs competing for CPU. These are native backing-surface timings,
not guarantees of zero-duration compilation, disk I/O or physical display latency.

## First-visible startup

Editor and Reference acquire an application-owned DWM presentation cloak while
the top-level window is still hidden. Child controls, fonts, saved Light/Night
colors, document contents, pane geometry and initial feedback are prepared before
presentation. After showing the still-cloaked window, the host synchronously
repaints the frame and every child and flushes GDI. Only then does it mark the
native presentation ready and remove its own cloak. Startup transitions are
disabled until this first presentation, without changing global Windows animation
settings. Root-level redraw is never suspended for page or palette changes;
only child controls are suspended, so the top-level window stays visible. No sleeps,
timed snapshot overlays or delayed Night-mode repair are used. A failed gate
exits rather than exposing a partially initialized window. The supported Windows
GUI requires DWM; command-line modes do not acquire a presentation gate.

Windows defines application cloaking as hiding a window while DWM still composes
it: [DWMWA_CLOAK](https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute).
The ready marker is `OpenC.Presentation.Ready.v1`; it is a presentation invariant,
not an instruction to testing tools to wait before observing.

`verify_sh34_startup.py` installs its private-desktop WinEvent observer after Job
assignment but before the primary process thread resumes. SHOW events and passive
GDI pixels are collected from initial native visibility, including the cloaked
interval and the first application-uncloaked frame. Observation never sends a
paint or PrintWindow request before these samples. One passive frame-DC bitmap
copy supplies each sample's mapped control pixels. Individual child-DC reads can
race native redraw suspension and return an empty clipping region rather than a
color; the frame copy prevents such mixed-time reads without ignoring failures.
It checks caption theme,
chrome, editor, Console, Project/Topics and Reference backgrounds in Light and
Night mode, with an empty editor, a source file, a large Unicode source and the
reader. First-frame readiness and palette failures fail the gate; it does not
wait for the existing editor "ready" status. A real owned negative-control window
deliberately exposes white before setting ready, and must be detected. Settled
screenshots are captured only after passive observation has stopped. Evidence is
native first-presentation/backing-surface evidence, not physical-display video.

## Full Windows launch flow

The shipping self-host project selects PE GUI subsystem 2. CLI preparation
attaches only to an existing parent console and restores valid inherited handles;
it never allocates a console. This avoids a console appearing before application
code can hide it. Windows 10 interactive shells require explicit waiting or a
pipeline; see the tool reference. Ordinary compiled projects remain console
subsystem 3 unless their manifest explicitly requests `windows`.

`verify_sh35_launch.py` invokes the real OS `ShellExecuteExW` open/default-verb
route from a console-free helper on an owned private desktop. The candidate has
normal show state and no console-suppression creation flags. Light/Night tests
cover cold and repeated EXE opens, cold `.p` opens and warm file-tab reuse, and
the Reference reader. The `.p` route uses a unique test-owned class key without
changing the user's default association. The observer rejects visible console
windows, extra top-level editor windows and any hide/recloak after first
presentation. Real console, CMD script and PowerShell pipeline checks cover
help, Unicode output, evaluation, input streams and usage-error exit codes.
This is actual OS shell-launch and native visibility evidence, not a physical
Explorer mouse double-click or physical-display video.

GUI-subsystem executables do not automatically receive ConPTY standard handles.
Quick Run therefore starts the system-directory `cmd.exe` as an owned ConPTY
console broker, with AutoRun and delayed expansion disabled. Only the fixed
internal snippet command is brokered; native user programs still launch directly.
Executable/source paths are passed through a private, sorted Unicode environment
block and expanded once inside quotes, preserving literal `%`, `!`, `&` and
parentheses. Reserved snippet variables from the parent are removed; the editor's
environment is never changed. No helper EXE/script is extracted or shipped.
The suspended broker and its worker stay in the same kill-on-close Job. Console
input/VT output, Unicode, exit codes and Stop retain the existing terminal path.

## Native minimize, maximize and restore

This section records unqualified implementation experiments, not an authoritative
GUI base. Physical recordings still expose mixed Night-mode frames, and the
current resize responsiveness gate remains open. Use the narrow tested contracts
in [GUI foundations](GUI_FOUNDATIONS.md); do not infer production qualification
from native-state or completed-paint checks.

Transition qualification is separate from completed native paint. Passing a
private-desktop test does not establish a flash-free compositor transition.
The current native controls retain `WS_CLIPCHILDREN` between presentations,
without switching composition modes during those transitions.
The per-window forced animation opt-out is limited to startup. Once the first
complete frame is painted and uncloaked, OpenC restores normal Windows transitions
and publishes `OpenC.Transitions.Native.v1`. The system's animation preferences
remain unchanged. The editor and reference use the same presentation path.
Resize notifications update layout without recursively forcing another native
frame change. Caption refresh remains part of initial presentation and actual
theme/composition changes, not each minimize/maximize/restore step.
Root composition styles stay unchanged throughout the window's lifetime.
The native frame owns its caption, border and one complete descendant buffer
(`WS_EX_COMPOSITED`, fixed at creation). A single ordinary native
child (`OpenC.SH36.Scene.v1`, control ID 299) paints the complete client image
into the frame's native redirection surface. It is not a layered window: a
separate layered child surface left the first restore-animation client frame
blank in physical recordings. All existing
widgets are children of this scene; their HWNDs, native input, selection and
accessibility controls remain intact. Notifications are forwarded to the same
per-window model. Internal and test control lookup explicitly traverses the
scene rather than assuming every widget is an immediate frame child.

For actual size changes, `WM_WINDOWPOSCHANGING` adds `SWP_NOREDRAW |
SWP_NOCOPYBITS` to the native operation. This prevents automatic client copying
and intermediate paints from overwriting the explicit completed scene. It does
not start layout, acquire a DC, or alter the requested native geometry.
`WM_SIZE` records the new state. The presentation boundary is the return from
`DefWindowProc(WM_WINDOWPOSCHANGED)`, after native position processing and its
nested size notifications have completed. A nesting counter prevents an inner
notification from prematurely committing the outer operation. Direct `WM_SIZE`
messages outside native position processing still commit synchronously. The
editor and reader synchronously place all controls in one deferred-position batch,
apply non-redrawing RichEdit format rectangles (`EM_SETRECTNP`), synchronize
scrollbar covers and repaint the complete descendant tree once before returning.
Duplicate layout repaint requests are suppressed inside this transaction. Child
movement uses `SWP_NOREDRAW | SWP_NOCOPYBITS`, so old child pixels cannot be copied
over the new pane geometry. Frame erase never draws pane chrome: only the scene
owns client borders and background details. Complete redraw explicitly paints the
scene and its widgets instead of relying on incidental parent invalidation.
Minimize does not lay out the minimized rectangle;
restore executes the same complete synchronous transaction.

Do not start a paint transaction from `WM_WINDOWPOSCHANGING`, override
`WM_NCCALCSIZE`, defer the
resize commit to a posted message, swallow native paint messages or hold a root
DC across the native geometry operation. Those experimental paths competed with
Windows' retained frame and descendant buffering. They produced mixed old/new
panes in actual recordings even when completed-paint checks passed. The simpler
message-boundary transaction follows the foundation rules: synchronous geometry,
bounded work, no nested message pump and one owner for presentation ordering.

There is no captured bitmap, PrintWindow replay, extra top-level snapshot window,
root hide/re-show, arbitrary animation delay or compositor wait. The scene and
frame share native redirection throughout their lifetime. Native descendant
buffering is established at frame creation, never switched during a transaction.
The child scene has neither a descendant buffer nor a layered surface: otherwise
its presentation can overlap the frame's preserved old client pixels during
native window movement, producing duplicated controls in recorded frames.
The scene itself is resized without repaint before its DC
is acquired; holding a DC across that scene's geometry change left stale clipped
buffers in physical recordings. The DC is acquired before child placement and
released after the final paint, then GDI publication is flushed. Ordinary RichEdit
typing keeps incremental painting and releases every paint DC promptly, rather
than holding the ancestor DC until a timer expires.
Paint callbacks never synchronize or reposition scrollbar covers. Geometry,
theme and input/idle state updates synchronize them before painting, so drawing
does not recursively mutate the tree being composited. The line-number gutter
is invalidated for viewport or line-count changes, not each caret-column change;
its painter queries only visible rows. This prevents a plain character from
initiating multiple redundant whole-scene paint cycles. Prefix lexical scanning
yields between tokens after an 8 ms work slice and resumes from a safe token
boundary. Native bounded byte search skips line comments and the Windows UTF-8
converter counts UTF-16 units without another scalar walk through each token.
Ordinary control paints release their DCs promptly. Night-mode native paint
callbacks cannot reposition scrollbar covers while geometry is pending or
committing; the commit synchronizes those covers explicitly. Transaction counts
and maximum duration are exposed through private window properties.
The native verifier waits for complete layout and paint, checks
that the transaction ran, that no snapshot overlay exists, and that root style,
document contents, selection and window identity remain unchanged.
Negative screen coordinates and repeated no-op geometry requests are covered.
Native state/layout completion has the same 500 ms native-animation allowance
as physical-frame verification. Typing and content/interaction budgets are
unchanged; scrollbar callbacks additionally have a 150 ms maximum.

Large-file synchronization normalizes and compares UTF-8 bytes in bounded
eight-byte chunks before the existing scalar tail and Unicode-boundary checks.
It preserves the same document, newline, undo and save semantics without extending
the input debounce or synchronization deadline. The CR detector uses masked
addition rather than wrapping subtraction, so it remains valid with checked
arithmetic. The native component fixture exercises empty inputs, all-CR chunks,
Unicode and every alignment across forty prefix lengths before its host checks.

The self-host project embeds `openc.windows.manifest` via `windows_manifest`.
It declares Windows compatibility metadata. The bootstrap snapshot carries this
file, and ordinary `openc build`
preserves it. Manifest-bearing builds currently bypass the object cache; explicit
artifact builds retain their existing `--manifest` option. No manifest or helper
program is extracted at runtime. Windows describes the
[client-area preservation contract](https://learn.microsoft.com/en-us/windows/win32/winmsg/wm-nccalcsize)
and [window-positioning contract](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowpos).
Theme changes also combine the frame refresh with their final full redraw,
rather than painting the same presentation twice.
The root stays visible throughout. Gutter measurement
reuses its paint DC. Native widgets remain the
input/accessibility controls; no extra top-level window or replacement editor is created.
Callbacks reuse an immutable USER32 resolver and window-private context property;
native controls keep their own user data. Border painting rejects transient,
inverted or off-client rectangles. These changes do not by themselves establish
that the physical-frame gate passes. No replacement editor, top-level snapshot window,
animation delay or system animation setting change is used.

`verify_sh36_transitions.py` checks native states, paint completion, HWND identity,
caption palette and document/selection preservation, including restores to
negative screen coordinates, for both windows and themes
on private desktops. This is not a physical frame recording. The explicit
`record_sh36_desktop.py` tool records the active monitor with Windows Graphics
Capture or DXGI Desktop Duplication and lossless RGB FFmpeg output, behind a neutral privacy backdrop;
it briefly shows only owned test windows. Escape aborts. Never run this interactive
check as an unattended background test. FFmpeg and Pillow are test dependencies,
not extracted or shipped runtime dependencies.
The recorder waits for an idle input interval and aborts on real keyboard/mouse
activity. An interrupted or obscured recording is not valid qualification evidence.
Only its owned test windows are excluded from Aero Peek during capture; a separate
topmost stage marker stays readable even when a native control fills the monitor.
This capture-only setting is not applied to ordinary editor windows.
Hover tooltips are disabled only for the owned capture windows, so a stationary
user cursor cannot introduce a timed popup into a geometry comparison.

`verify_sh36_frames.py` examines every captured transition frame against complete
pre/post states. Only the native caption is masked; changed client pixels above
8 levels are limited to 0.25% of the frame (caret/antialiasing tolerance). Black
holes, white flashes, stale pane geometry and a return to the old surface after
completion fail. Animation-free captures require a complete target within 150 ms;
user-selected native Windows animations have a 500 ms completion allowance.
Native content/interaction responsiveness budgets are unchanged. Capture markers,
frame counts and settled surfaces are validated, and capture gaps are reported.
Recorded samples do not prove every refresh of a higher-frequency display.
Native scaling/fading cannot pixel-match a static desktop. Such exceptions do
not pass automatically: every exceptional frame must be visually inspected and
listed in an explicit `openc.sh36.native_animation_review.v1` JSON review with
its cropped RGB hash, footage hash, executable hash, reviewer and notes. The
only permitted classification is `coherent_native_transition`; actual rendering
defects must never receive it. `--review` verifies those identities, rejects
unused/mismatched entries and still rejects a bounce to the old completed scene.
Reports distinguish exact pixel comparisons from visually reviewed animation
frames. Full-resolution `review-frame-*.png` files support inspection.
Native restore can briefly show a coherent cropped source surface before the
destination layout appears; the same effect was reproduced in a normal Windows
Notepad control recording. That is distinct from mixed old/new pane fragments,
blank controls or wrong-theme fills, which must still fail visual review.
Keep raw captures local; any accidentally exposed desktop content must be
redacted before sharing. Unit tests cover black/white defects and mask scope.

The complete 27-group UI/CLI matrix, including the GUI foundation lessons, is reproduced with:

```
python compiler/selfhost/verify_sh36_matrix.py --executable BUILD/openc.exe --source-project BUILD/input/openc.project.json --output OUTPUT --record-desktop
```

Use a fresh output directory and the candidate's actual compiler source snapshot.
All checks run serially, with exclusive responsiveness/typing measurements before
the two consecutive visible recordings (Editor and Reference, Light and Night).
Frame analysis follows both recordings, so no additional windows appear during
analysis. For an interactive session, add `--wait-for-capture-ready`; after all
quiet checks pass, the runner waits up to five minutes for `OUTPUT/capture.ready`.
Create that empty signal file only when the user is ready to leave input idle
for about 30 seconds. One executable
hash and an unchanged source inventory bind the result; component passes from
different binaries cannot produce a matrix pass. The 12 MiB binary ceiling is
enforced. Omitting desktop recording intentionally cannot produce full PASS.
This matrix does not waive the separate strict bootstrap/release qualification.
During transition development, add `--capture-first` to validate both recordings
before spending time on the quiet suite. A failed physical audit then stops the
run; a passing audit still requires all 25 quiet groups on that same executable
and unchanged source inventory. Performance checks never overlap recording.
Use `--capture-method wgc` for Windows Graphics Capture. After explicit frame
review, `--recordings CAPTURE_ROOT --capture-first` re-audits an existing pair
without reopening windows, then runs all quiet checks. It copies only the raw
movies, metadata and optional review into fresh evidence, verifies executable,
producer and movie hashes, and binds the final result to unchanged sources.
