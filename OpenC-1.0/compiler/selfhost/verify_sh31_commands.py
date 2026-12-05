"""Exercise explicit startup and native editor commands on a private desktop."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import subprocess
import struct
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment


def identifier_selection(native, editor):
    fixture = '// Привіт 世界 🧪\n  somename1_somename2 + _leading_name + trailing_name_ + many__parts_42 + plain + left.right\nend_of_document'
    native.set_text(editor, fixture)
    modified = native.message(editor, 184)
    can_undo = native.message(editor, 198)
    results = []
    kernel = native.owner.kernel
    kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
    kernel.VirtualAllocEx.restype = ctypes.c_void_p
    kernel.VirtualFreeEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD]
    kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
    remote = kernel.VirtualAllocEx(native.owner.handle, None, 4096, 0x3000, 4)
    assert remote
    try:
        for token in ('somename1_somename2', '_leading_name', 'trailing_name_', 'many__parts_42', 'plain', 'left', 'right', 'end_of_document'):
            start = fixture.index(token)
            begin = len(fixture[:start].encode('utf-16-le')) // 2
            native.message(editor, 177, begin, begin)
            native.message(editor, 183)
            for attempt in range(len(token) * 2):
                offset = attempt // 2
                pixel_offset = 2 if attempt % 2 == 0 else 6
                coordinate = ctypes.create_string_buffer(8)
                transferred = ctypes.c_size_t()
                native.message(editor, 1062, remote, begin + offset)
                assert kernel.ReadProcessMemory(native.owner.handle, remote, coordinate, 8, ctypes.byref(transferred)) and transferred.value == 8
                horizontal, vertical = struct.unpack('<ii', coordinate)
                assert horizontal >= 0 and vertical >= 0, (token, offset, horizontal, vertical)
                point = ((vertical + 4) << 16) | (horizontal + pixel_offset)
                native.message(editor, 513, 1, point)
                native.message(editor, 514, 0, point)
                native.message(editor, 515, 1, point)
                native.message(editor, 514, 0, point)
                time.sleep(.015)
                native.message(editor, 1076, 0, remote)
                assert kernel.ReadProcessMemory(native.owner.handle, remote, coordinate, 8, ctypes.byref(transferred)) and transferred.value == 8
                actual = struct.unpack('<ii', coordinate)
                assert actual == (begin, begin + len(token)), (token, offset, pixel_offset, actual, begin)
                results.append({'token': token, 'clicked_offset': offset, 'pixel_offset': pixel_offset, 'selection': actual})
    finally:
        assert kernel.VirtualFreeEx(native.owner.handle, remote, 0, 0x8000)
    assert native.text(editor) == fixture
    assert native.message(editor, 184) == modified and native.message(editor, 198) == can_undo
    return results


def modified_key(desktop, native, window, target, key, modifier, completed):
    user = native.user
    kernel = native.owner.kernel
    user.AttachThreadInput.argtypes = [wintypes.DWORD, wintypes.DWORD, wintypes.BOOL]
    user.AttachThreadInput.restype = wintypes.BOOL
    user.GetKeyboardState.argtypes = [ctypes.c_void_p]
    user.SetKeyboardState.argtypes = [ctypes.c_void_p]
    kernel.GetCurrentThreadId.restype = wintypes.DWORD
    caller = kernel.GetCurrentThreadId()
    thread = user.GetWindowThreadProcessId(window, None)
    assert desktop.user.GetThreadDesktop(caller) == desktop.handle
    assert native.owns(window) and any(row['hwnd'] == window for row in native.windows())
    message = ctypes.create_string_buffer(48)
    user.PeekMessageW(message, None, 0, 0, 0)
    assert user.AttachThreadInput(caller, thread, True)
    state = (ctypes.c_ubyte * 256)()
    restored = False
    try:
        assert user.GetKeyboardState(state)
        pressed = (ctypes.c_ubyte * 256).from_buffer_copy(state)
        pressed[modifier] = 128
        assert user.SetKeyboardState(pressed)
        native.post(target, 256, key)
        native.wait(completed, 'owned-thread modified key', timeout=20)
    finally:
        try:
            restored = bool(user.SetKeyboardState(state))
        finally:
            detached = bool(user.AttachThreadInput(caller, thread, False))
        assert restored and detached


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'checks': [], 'private_desktop': True, 'desktop_switched': False,
              'global_input_injected': False, 'clipboard_modified': False}
    try:
        no_args = subprocess.run([executable], capture_output=True, timeout=15, check=True)
        help_result = subprocess.run([executable, '--help'], capture_output=True, timeout=15, check=True)
        assert no_args.stdout == help_result.stdout and not no_args.stderr
        version = (Path(__file__).resolve().parents[2] / 'VERSION').read_text().strip()
        assert ('OpenC ' + version + ' - compiler, scripting and editor').encode() in no_args.stdout
        assert b'openc edit [--gui|--tui]' in no_args.stdout
        for arguments in (['edit', '--unknown'], ['edit', '--gui', '--tui'],
                          ['edit', '--tui', '--new-window'], ['edit', 'one.p', 'two.p']):
            result = subprocess.run([executable, *arguments], capture_output=True, timeout=10)
            assert result.returncode == 64 and b'usage: openc edit' in result.stderr
        report['checks'].append('redirected no-argument header/help and strict explicit edit argument validation')
        source = output / 'commands.p'
        body = 'import system.io;\ni32 main() { io.println("EDITOR-COMMAND-RUN"); while true {} return 0; }\n'
        source.write_text(body, encoding='utf-8')
        second = output / 'second.p'
        second.write_text('io.println("DO-NOT-EXECUTE-ON-OPEN");\n', encoding='utf-8')
        environment = isolated_environment(output / 'state')
        with GuiDesktop() as desktop, desktop.process([executable, 'edit', '--new-window', source], output,
                environment, output / 'owner') as owner:
            native = desktop.windows(owner)
            window = native.wait(lambda: next(iter(native.find(False)), None), 'explicit editor')['hwnd']
            editor = native.control(window, 200)
            terminal = native.control(window, 201)
            status = native.control(window, 204)
            run = native.control(window, 107)
            tabs = native.control(window, 207)
            search = native.control(window, 211)
            hint = native.control(window, 226)
            native.wait(lambda: native.text(status) == 'Opened', 'source ready')
            assert native.text(editor) == body and 'EDITOR-COMMAND-RUN' not in native.text(terminal)
            assert native.text(window).startswith('OpenC Editor - ')
            assert report['sha256'][:12] in native.text(window)
            assert native.user.IsWindowVisible(run) and not native.user.IsWindowVisible(native.control(window, 109))
            assert native.text(run) == 'Run (F5)'
            with desktop.process([executable, 'edit', '--gui', second], output, environment, output / 'second') as launcher:
                assert launcher.wait(10) == 0
            native.wait(lambda: native.message(tabs, 4868) == 2 and native.text(editor) == second.read_text(), 'edit reuses process as tab')
            assert len(native.find(False)) == 1 and 'DO-NOT-EXECUTE' not in native.text(terminal)
            native.action(window, 208)
            native.wait(lambda: native.text(editor) == body, 'original source restored')
            report['checks'].append('explicit edit opens GUI, identifies editor/build, reuses tabs and never executes on open')

            modified_key(desktop, native, window, editor, 13, 17, lambda: native.text(run) == 'Stop (F8)')
            native.wait(lambda: 'EDITOR-COMMAND-RUN' in native.text(terminal), 'Ctrl+Enter runs')
            assert native.text(editor) == body
            native.action(window, 107)
            native.wait(lambda: native.text(status) == 'Stopped' and native.text(run) == 'Run (F5)', 'same button stops and returns to Run')
            report['checks'].append('Ctrl+Enter runs without inserting text; one visible Run/Stop button cancels and resets')

            assert not native.user.IsWindowVisible(search) and native.user.IsWindowVisible(hint)
            native.action(window, 226)
            native.wait(lambda: native.user.IsWindowVisible(search), 'Find activated')
            native.set_text(search, 'EDITOR-COMMAND-RUN')
            native.post(search, 256, 13)
            native.wait(lambda: native.text(status) == 'Found', 'Find searches')
            native.post(editor, 513, 1, (12 << 16) | 12)
            native.post(editor, 514, 0, (12 << 16) | 12)
            native.wait(lambda: not native.user.IsWindowVisible(search) and native.user.IsWindowVisible(hint), 'outside click dismisses Find')
            assert native.text(search) == 'EDITOR-COMMAND-RUN'
            modified_key(desktop, native, window, editor, 70, 17, lambda: native.user.IsWindowVisible(search))
            assert native.text(search) == 'EDITOR-COMMAND-RUN'
            native.post(search, 256, 27)
            native.wait(lambda: not native.user.IsWindowVisible(search), 'Escape dismisses Find')
            report['checks'].append('Find input is inactive outside search, retains query and reopens with Ctrl+F')

            def popup():
                return next((row['hwnd'] for row in native.windows() if row['class'] == '#32768'), None)

            native.user.GetMenuBarInfo.argtypes = [wintypes.HWND, ctypes.c_long, ctypes.c_long, ctypes.c_void_p]
            native.user.GetMenuItemCount.argtypes = [wintypes.HMENU]
            native.user.GetMenuItemID.argtypes = [wintypes.HMENU, ctypes.c_int]
            native.user.GetMenuItemID.restype = wintypes.UINT
            native.user.GetMenuState.argtypes = [wintypes.HMENU, wintypes.UINT, wintypes.UINT]
            native.user.GetMenuState.restype = wintypes.UINT

            def choose(command):
                info = ctypes.create_string_buffer(48)
                struct.pack_into('<I', info, 0, len(info))
                native.wait(lambda: popup() and native.user.GetMenuBarInfo(popup(), -4, 0, info), 'populated context menu')
                menu = struct.unpack_from('<Q', info, 24)[0]
                entries = [(native.user.GetMenuItemID(menu, index), native.user.GetMenuState(menu, index, 1024))
                           for index in range(native.user.GetMenuItemCount(menu))]
                enabled = [identity for identity, state in entries if 7001 <= identity <= 7010 and not state & 3]
                assert command in enabled, (command, entries)
                assert {identity for identity, state in entries if 7001 <= identity <= 7010} == set(range(7001, 7011)), entries
                report.setdefault('menus', []).append({'enabled': enabled, 'requested': command,
                    'method': 'inspect live native menu, dismiss without global input, deliver standard WM_COMMAND notification'})
                native.post(window, 31)
                native.wait(lambda: popup() is None, 'context menu dismissed')
                native.action(window, command)

            native.post(editor, 516, 2, (20 << 16) | 20)
            native.post(editor, 517, 0, (20 << 16) | 20)
            native.wait(popup, 'right-click context menu')
            choose(7007)
            native.wait(lambda: native.message(editor, 176) >> 16 > 0, 'context Select All applied')
            selection = native.message(editor, 176)
            report['select_all'] = {'selection': selection, 'source_length': len(body), 'native_length': native.message(editor, 14)}
            assert (selection & 65535) == 0 and selection >> 16 >= len(body), report['select_all']
            native.post(editor, 256, 93)
            native.wait(popup, 'Menu key context menu')
            choose(7006)
            native.wait(lambda: native.text(editor) == '', 'context Delete selected source')
            native.post(editor, 256, 93)
            native.wait(popup, 'Undo context menu')
            choose(7001)
            native.wait(lambda: native.text(editor) == body, 'context Undo uses shared history')
            native.post(editor, 256, 93)
            native.wait(popup, 'Find context menu')
            choose(7008)
            native.wait(lambda: native.user.IsWindowVisible(search), 'context Find activates input')
            native.post(search, 256, 27)
            modified_key(desktop, native, window, editor, 121, 16, popup)
            choose(7009)
            native.wait(lambda: native.text(run) == 'Stop (F8)', 'context Run')
            native.wait(lambda: 'EDITOR-COMMAND-RUN' in native.text(terminal), 'context program output')
            native.post(editor, 256, 93)
            native.wait(popup, 'running context menu')
            choose(7009)
            native.wait(lambda: native.text(status) == 'Stopped' and native.text(run) == 'Run (F5)', 'context Stop')
            assert native.text(editor) == body
            report['checks'].append('right-click, Menu key and Shift+F10 menus execute Select All/Delete/Undo/Find/Run/Stop without touching clipboard')
            report['identifier_selection'] = identifier_selection(native, editor)
            report['checks'].append('double-click anywhere in an ASCII identifier selects letters, digits and underscores together, with UTF-16 offsets after Unicode text; punctuation separates identifiers')
            native.set_text(editor, body)
            native.wait(lambda: native.text(editor) == body, 'test source restored')
            native.post(window, 16)
            assert owner.wait(10) == 0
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
