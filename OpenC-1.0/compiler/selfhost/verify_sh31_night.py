"""Exercise the persisted Settings Night mode using owned, private GUI windows."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh28_workbench_gui import native_range_color
from verify_sh31_commands import identifier_selection


def settings(native, window, change=False):
    native.action(window, 215)
    popup = native.wait(lambda: next((row['hwnd'] for row in native.windows()
        if row['class'] == '#32768'), None), 'Settings popup')
    menu = native.message(popup, 481)
    assert menu
    native.user.GetMenuState.argtypes = [wintypes.HMENU, wintypes.UINT, wintypes.UINT]
    native.user.GetMenuState.restype = wintypes.UINT
    native.user.GetMenuItemCount.argtypes = [wintypes.HMENU]
    native.user.GetMenuItemID.argtypes = [wintypes.HMENU, ctypes.c_int]
    native.user.GetMenuItemID.restype = wintypes.UINT
    state = native.user.GetMenuState(menu, 6250, 0)
    assert state != 0xffffffff, 'Night mode missing from Settings'
    if change:
        steps = 0
        for index in range(native.user.GetMenuItemCount(menu)):
            command = native.user.GetMenuItemID(menu, index)
            if command not in (0, 0xffffffff):
                steps += 1
            if command == 6250:
                break
        else:
            raise AssertionError('Night mode command not found')
        for key in [40] * steps + [13]:
            native.post(window, 256, key)
    else:
        native.post(window, 256, 27)
    native.wait(lambda: not any(row['class'] == '#32768' for row in native.windows()), 'Settings dismissed')
    return bool(state & 8)


def rendered(desktop, native, window, path, night, extra=()):
    from PIL import Image
    time.sleep(.15)
    desktop.capture(native, window, path)
    outer = wintypes.RECT()
    assert native.user.GetWindowRect(window, ctypes.byref(outer))
    with Image.open(path) as capture:
        image = capture.convert('RGB')
    colors = {'paper': (21, 25, 34), 'chrome': (32, 36, 44)} if night else {
        'paper': (255, 255, 255), 'chrome': (246, 247, 251)}
    counts = {}
    for control, role in ((200, 'paper'), (203, 'paper'), (215, 'chrome'),
                          (213, 'chrome'), (223, 'chrome'), (207, 'paper'), *extra):
        bounds = wintypes.RECT()
        assert native.user.GetWindowRect(native.control(window, control), ctypes.byref(bounds))
        region = image.crop((bounds.left - outer.left, bounds.top - outer.top,
                             bounds.right - outer.left, bounds.bottom - outer.top))
        pixels = list(region.getdata())
        count = pixels.count(colors[role])
        assert count >= 20, (control, role, count)
        if night and control == 207:
            light = sum(min(pixel) > 180 for pixel in pixels)
            assert light < len(pixels) // 5, 'unused tab strip still has a light background'
        counts[str(control)] = count
    return counts


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'private_desktop': True, 'desktop_switched': False, 'cursor_moved': False, 'checks': []}
    source = output / 'night.p'
    body = 'import system.io;\n// Night mode: 世界 🙂\ni32 main() {\n    io.println("NIGHT-RUN");\n    return 0;\n}\n' + '// Scroll preservation\n' * 100
    source.write_text(body, encoding='utf-8')
    environment = isolated_environment(output / 'state')
    try:
        with GuiDesktop() as desktop:
            for phase in ('toggle-on', 'restart-night', 'restart-light'):
                with desktop.process([executable, 'edit', '--new-window', source], output,
                                     environment, output / phase) as owner:
                    native = desktop.windows(owner)
                    window = native.wait(lambda: next(iter(native.find(False)), None), 'editor window')['hwnd']
                    editor = native.control(window, 200)
                    status = native.control(window, 204)
                    native.wait(lambda: native.text(status) == 'Opened', 'editor ready')
                    night = phase == 'restart-night'
                    native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == (
                        0xea92c7 if night else 0xb5007a), 'persisted syntax palette')
                    assert settings(native, window) == night
                    if phase == 'toggle-on':
                        native.message(editor, 177, 7, 12)
                        assert not settings(native, window, True)
                        native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == 0xea92c7, 'night syntax')
                        report['night_surfaces'] = rendered(desktop, native, window, output / 'night.png', True)
                        assert native.text(editor) == body and source.read_text(encoding='utf-8') == body
                        assert native.message(editor, 184) == 0, 'theme marked source modified'
                        assert native.message(editor, 176) == (12 << 16) | 7, 'theme moved selection'
                        comment = body.index('//')
                        assert native_range_color(editor, comment, comment + 2)['COLORREF'] == 0x8ac68b
                        for sample, color in (('i32', 0xffcf82), ('NIGHT-RUN', 0xa7b5ff), ('io.println', 0xf0e8e3)):
                            begin = len(body[:body.index(sample)].encode('utf-16-le')) // 2
                            assert native_range_color(editor, begin, begin + len(sample))['COLORREF'] == color, sample
                        native.action(window, 105)
                        native.wait(lambda: native.user.IsWindowVisible(native.control(window, 211)), 'night Find input')
                        native.set_text(native.control(window, 211), 'main')
                        report['find_surfaces'] = rendered(desktop, native, window, output / 'night-find.png', True, ((211, 'paper'),))
                        native.post(native.control(window, 211), 256, 27)
                        native.action(window, 107)
                        native.wait(lambda: native.text(status) == 'Run finished successfully', 'Run in night mode', timeout=30)
                        assert 'NIGHT-RUN' in native.text(native.control(window, 201))
                        native.action(window, 217)
                        native.wait(lambda: native.user.IsWindowVisible(native.control(window, 202)), 'night REPL input')
                        native.wait(lambda: not native.text(native.control(window, 201)).strip(), 'REPL panel rendered')
                        report['repl_surfaces'] = rendered(desktop, native, window, output / 'night-repl.png', True, ((202, 'paper'),))
                        assert settings(native, window)
                        native.action(window, 216)
                        native.message(editor, 182, 0, 10)
                        first_line = native.message(editor, 206)
                        native.user.GetGuiResources.argtypes = [wintypes.HANDLE, wintypes.DWORD]
                        native.user.GetGuiResources.restype = wintypes.DWORD
                        before = native.user.GetGuiResources(owner.handle, 0)
                        for cycle in range(3):
                            assert settings(native, window, True)
                            native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == 0xb5007a, 'light cycle')
                            assert not settings(native, window, True)
                            native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == 0xea92c7, 'night cycle')
                            assert native.message(editor, 206) == first_line, 'theme moved scroll position'
                        after = native.user.GetGuiResources(owner.handle, 0)
                        assert after <= before + 4, ('GDI resources grew across toggles', before, after)
                        report['gdi_resources'] = {'before': before, 'after': after}
                        changed = body + '// Retain model Undo across theme changes\n'
                        native.set_text(editor, changed)
                        native.message(editor, 185, 1)
                        native.wait(lambda: native.text(window).endswith(' *'), 'edited source')
                        assert settings(native, window, True)
                        assert not settings(native, window, True)
                        assert native.text(editor) == changed and source.read_text(encoding='utf-8') == body
                        native.action(window, 103)
                        native.wait(lambda: native.text(editor) == body, 'model Undo after theme switch')
                        native.action(window, 104)
                        native.wait(lambda: native.text(editor) == changed, 'model Redo after theme switch')
                        native.action(window, 103)
                        native.wait(lambda: native.text(editor) == body, 'restore source')
                        native.action(window, 102)
                        native.wait(lambda: not native.text(window).endswith(' *'), 'saved original source')
                        report['checks'].append('real checked Settings toggle, syntax and rendered surfaces change immediately without source or selection changes; Run works')
                        report['checks'].append('repeated switches preserve scrolling, model Undo/Redo and plain-text files without growing GDI resources')
                    elif phase == 'restart-night':
                        report['identifier_selection'] = identifier_selection(native, editor)
                        native.set_text(editor, body)
                        native.wait(lambda: native.text(editor) == body, 'source restored after Night identifier selection')
                        report['persisted_night'] = rendered(desktop, native, window, output / 'night-restart.png', True)
                        assert settings(native, window, True)
                        native.wait(lambda: native_range_color(editor, 0, 6)['COLORREF'] == 0xb5007a, 'light syntax restored')
                        report['light_surfaces'] = rendered(desktop, native, window, output / 'light-restored.png', False)
                        assert not settings(native, window)
                        assert native.text(editor) == body
                        report['checks'].append('night preference survives restart; unchecking restores light colors and original source')
                    else:
                        report['checks'].append('disabled night preference also survives restart')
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
    args = parser.parse_args()
    print(json.dumps(verify(args.executable.resolve(strict=True), args.output.resolve()), indent=2))


if __name__ == '__main__':
    main()
