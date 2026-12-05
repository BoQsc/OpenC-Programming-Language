"""Verify pane dragging and tab routing with isolated clipboard/Shell providers."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import re
import struct

from gui_test_desktop import DesktopProcess, GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_ui import tab_rectangle
from build_sh28 import make_project
from windows_process_measure import run_measured


def build_fixture(compiler, output, report):
    root = Path(__file__).resolve().parents[2]
    project = make_project(root, output / 'fixture/input')
    changes = []
    for filename, function in (('sh28_gui.p', 'sh28_gui_copy_path'),
                               ('sh28_shell.p', 'sh28_shell_reveal'),
                               ('sh28_shell_view.p', 'sh28_shell_view_select')):
        source = project.parent / 'snapshot/compiler/selfhost/source' / filename
        content = source.read_text(encoding='utf-8')
        marker = 'unsafe bool ' + function + '('
        assert content.count(marker) == 1
        source.write_text(content.replace(marker, 'unsafe bool ' + function + '_native_boundary('), encoding='utf-8')
        changes.append({'source': filename, 'function': function})
    provider = 'import system.file;\n'
    for function, parameters, filename in (
            ('sh28_gui_copy_path', 'ref Sh28Host host,ref Sh28Gui gui,text path', 'copied-path.txt'),
            ('sh28_shell_reveal', 'text path', 'revealed-path.txt'),
            ('sh28_shell_view_select', 'text path', 'selected-path.txt')):
        destination = json.dumps(str(output / filename), ensure_ascii=False)
        provider += 'unsafe bool ' + function + '(' + parameters + ') {status written=file.write_text(' + destination + ',path);return written.ok;}\n'
    (project.parent / 'provider.p').write_text(provider, encoding='utf-8')
    manifest = json.loads(project.read_text(encoding='utf-8'))
    manifest['modules']['openc.selfhost.main'].append('provider.p')
    project.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    executable = output / 'fixture/openc.exe'
    measured = run_measured([str(compiler), 'build', '--project=' + str(project), '--output=' + str(executable), '--no-cache'],
                           cwd=root, sample_interval=.01, max_private_bytes=256*1048576,
                           max_working_set_bytes=96*1048576, max_captured_output_bytes=4*1048576, timeout_seconds=180)
    report['fixture_build'] = measured
    assert measured['exit_code'] == 0 and not any(measured[key] for key in ('memory_limit_exceeded', 'timed_out', 'stdout_truncated', 'stderr_truncated')), measured
    report['fixture_sha256'] = hashlib.sha256(executable.read_bytes()).hexdigest()
    report['instrumented_boundaries'] = changes
    report['fixture_budget_scope'] = 'test machinery; shipping build uses its unchanged bootstrap budgets'
    return executable


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'compiler_sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'checks': [], 'clipboard_scope': 'private test-file provider, not the user clipboard',
              'desktop_switched': False, 'cursor_moved': False, 'real_explorer_launched': False}
    environment = isolated_environment(output / 'state')
    try:
        fixture = build_fixture(executable, output, report)
        with GuiDesktop() as desktop:
            def launch(label):
                return DesktopProcess([fixture, 'edit', '--new-window'], output, environment,
                                      output / label, desktop.name)

            with launch('owner') as owner:
                native = desktop.windows(owner)
                window = native.wait(lambda: next(iter(native.find(False)), None), 'private station editor')['hwnd']
                editor = native.control(window, 200)
                status = native.control(window, 204)
                tabs = native.control(window, 207)
                splitter = native.control(window, 224)
                native.wait(lambda: 'Ready' in native.text(status), 'new editor ready')
                assert all(not native.user.IsWindowVisible(native.control(window, control)) for control in (111, 112))

                def bounds(control):
                    rectangle = wintypes.RECT()
                    assert native.user.GetWindowRect(control, ctypes.byref(rectangle))
                    native.user.MapWindowPoints.argtypes = [wintypes.HWND, wintypes.HWND, ctypes.c_void_p, wintypes.UINT]
                    native.user.MapWindowPoints(None, window, ctypes.byref(rectangle), 2)
                    return rectangle

                before = bounds(editor).left
                split = bounds(splitter)
                header = bounds(native.control(window, 214))
                assert split.top <= header.top and split.bottom > header.bottom
                local = max(1, (split.right - split.left) // 2)
                native.user.ChildWindowFromPointEx.argtypes = [wintypes.HWND, wintypes.POINT, wintypes.UINT]
                native.user.ChildWindowFromPointEx.restype = wintypes.HWND
                parent=native.user.GetDlgItem(window,299) or window
                assert native.user.ChildWindowFromPointEx(parent, wintypes.POINT(split.left + local, split.top + 12), 1) == splitter
                native.post(splitter, 513, 1, (12 << 16) | local)
                native.post(window, 512, 1, ((split.top + 12) << 16) | (split.left + local + 110))
                native.wait(lambda: bounds(editor).left > before + 50, 'horizontal project drag')
                native.post(window, 514, 0)
                moved = bounds(editor).left
                split = bounds(splitter)
                native.post(splitter, 513, 1, (12 << 16) | local)
                native.post(window, 512, 1, ((split.top + 12) << 16) | 65500)
                native.wait(lambda: bounds(editor).left < moved, 'negative drag clamps to minimum')
                native.post(window, 31)
                stopped = bounds(editor).left
                native.post(window, 512, 1, (200 << 16) | 500)
                assert bounds(editor).left == stopped, 'capture cancellation must end dragging'
                split = bounds(splitter)
                native.post(splitter, 513, 1, (12 << 16) | local)
                native.post(window, 512, 1, ((split.top + 12) << 16) | 360)
                native.post(window, 514, 0)
                native.wait(lambda: bounds(editor).left > stopped + 50, 'final project width')
                persisted_width = bounds(splitter).left
                report['checks'].append('full-height divider drags horizontally, clamps, ends on capture cancellation and persists width')

                initial = native.tab_items(tabs)[0]
                assert re.fullmatch(r'untitled-1-\d+-\d+\.p', initial), initial
                first_body = 'io.println("first untitled 世界");\n'
                native.set_text(editor, first_body)
                native.message(editor, 185, 1)
                native.wait(lambda: native.tab_items(tabs)[0].endswith(' *'), 'first document dirty')
                native.action(window, 221)
                native.wait(lambda: native.message(tabs, 4868) == 2 and native.text(editor) == '', 'second new tab')
                second_name = native.tab_items(tabs)[1]
                assert re.fullmatch(r'untitled-2-\d+-\d+\.p', second_name), second_name
                second_body = 'io.println("second untitled 🙂");\n'
                native.set_text(editor, second_body)
                native.message(editor, 185, 1)
                native.wait(lambda: native.text(window).endswith(' *'), 'second document dirty')

                user = native.user
                def clipboard():
                    captured = output / 'copied-path.txt'
                    return captured.read_text(encoding='utf-8') if captured.exists() else ''

                def menu(index, command):
                    rectangle = tab_rectangle(native, tabs, index)
                    point = (((rectangle[1] + rectangle[3]) // 2) << 16) | (rectangle[0] + 30)
                    native.post(tabs, 516, 2, point)
                    native.post(tabs, 517, 0, point)
                    popup = native.wait(lambda: next((row['hwnd'] for row in native.windows() if row['class'] == '#32768'), None), 'tab file menu')
                    user.GetMenuBarInfo.argtypes = [wintypes.HWND, ctypes.c_long, ctypes.c_long, ctypes.c_void_p]
                    user.GetMenuItemID.argtypes = [wintypes.HMENU, ctypes.c_int]
                    info = ctypes.create_string_buffer(48)
                    struct.pack_into('<I', info, 0, len(info))
                    assert user.GetMenuBarInfo(popup, -4, 0, info)
                    handle = struct.unpack_from('<Q', info, 24)[0]
                    assert [user.GetMenuItemID(handle, position) for position in range(2)] == [7201, 7202]
                    native.action(window, command)
                    native.post(window, 31)

                menu(0, 7202)
                native.wait(lambda: Path(clipboard()).name == initial, 'inactive Copy Path')
                first_path = Path(clipboard())
                assert first_path.read_text(encoding='utf-8') == first_body
                assert native.message(tabs, 4875) == 1 and native.text(editor) == second_body
                assert native.tab_items(tabs) == [initial, second_name + ' *']
                menu(0, 7201)
                selected = output / 'selected-path.txt'
                native.wait(lambda: selected.exists() and selected.read_text(encoding='utf-8') == str(first_path), 'inactive Explorer selection routes to the clicked file')
                assert native.message(tabs, 4875) == 1 and native.text(editor) == second_body
                menu(1, 7202)
                native.wait(lambda: Path(clipboard()).name == second_name, 'active Copy Path')
                second_path = Path(clipboard())
                assert second_path.read_text(encoding='utf-8') == second_body
                native.wait(lambda: native.tab_items(tabs) == [initial, second_name], 'saved untitled labels unchanged')
                menu(1, 7202)
                native.wait(lambda: clipboard() == str(second_path), 'repeat Copy Path keeps filename')
                assert sorted(path.name for path in first_path.parent.glob('*.p')) == sorted([initial, second_name])
                assert 'Scratch (autosaved)' not in native.text(window)
                report['checks'].append('active/inactive tab Copy Path autosaves exact Unicode source under the original integer-suffixed untitled name without switching active documents')
                report['untitled_files'] = [str(first_path), str(second_path)]

                native.message(tabs, 4876, 0)
                native.wait(lambda: native.text(editor) == first_body, 'edit named first tab')
                native.set_text(editor, first_body + 'io.println("not saved yet");\n')
                native.message(editor, 185, 1)
                native.wait(lambda: native.tab_items(tabs)[0].endswith(' *'), 'named file has unsaved changes')
                native.message(tabs, 4876, 1)
                native.wait(lambda: native.text(editor) == second_body, 'named dirty tab inactive')
                menu(0, 7202)
                native.wait(lambda: clipboard() == str(first_path), 'dirty inactive file Copy Path')
                assert first_path.read_text(encoding='utf-8') == first_body
                assert native.tab_items(tabs)[0] == initial + ' *' and native.text(editor) == second_body
                native.message(tabs, 4876, 0)
                native.wait(lambda: native.text(editor) != second_body, 'discard named dirty fixture')
                native.action(window, 208)
                dialog = native.wait(lambda: next((row['hwnd'] for row in native.windows() if row['class'] == '#32770'), None), 'discard named edits', allow_dialog=True)
                native.action(dialog, 7)
                native.wait(lambda: native.message(tabs, 4868) == 1 and native.text(editor) == second_body, 'named tab closed without saving')
                report['checks'].append('Copy Path on an existing dirty background file neither saves its edits nor changes the active document')

                native.action(window, 221)
                native.wait(lambda: native.message(tabs, 4868) == 2 and native.text(editor) == '', 'collision fixture tab')
                collision_name = native.tab_items(tabs)[1]
                collision_path = first_path.parent / collision_name
                collision_path.write_text('keep existing file', encoding='utf-8')
                native.set_text(editor, 'io.println("must not overwrite");\n')
                native.message(editor, 185, 1)
                menu(1, 7202)
                native.wait(lambda: 'Could not save your recovery file' in native.text(status), 'reserved-name collision rejected')
                assert collision_path.read_text(encoding='utf-8') == 'keep existing file'
                assert native.tab_items(tabs)[1] == collision_name + ' *'
                native.action(window, 208)
                dialog = native.wait(lambda: next((row['hwnd'] for row in native.windows() if row['class'] == '#32770'), None), 'discard collision document', allow_dialog=True)
                native.action(dialog, 7)
                native.wait(lambda: native.message(tabs, 4868) == 1, 'collision tab discarded')
                report['checks'].append('a reserved-name collision never overwrites an existing file or silently renames the untitled document')
                native.post(window, 16)
                assert owner.wait(10) == 0

            with launch('reopened') as reopened:
                native = desktop.windows(reopened)
                window = native.wait(lambda: next(iter(native.find(False)), None), 'reopened editor')['hwnd']
                native.wait(lambda: 'Ready' in native.text(native.control(window, 204)), 'reopened ready')
                reopened_width = bounds(native.control(window, 224)).left
                report['persisted_divider'] = {'before_restart': persisted_width, 'after_restart': reopened_width,
                    'settings': (Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini').read_text(encoding='utf-8-sig')}
                assert reopened_width == persisted_width, report['persisted_divider']
                native.post(window, 16)
                assert reopened.wait(10) == 0
        report['status'] = 'PASS'
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    arguments = parser.parse_args()
    print(json.dumps(verify(arguments.executable.resolve(strict=True), arguments.output.resolve()), indent=2))


if __name__ == '__main__':
    main()
