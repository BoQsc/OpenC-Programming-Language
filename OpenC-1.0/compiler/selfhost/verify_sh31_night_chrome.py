"""Check dark native-control chrome and owned scrollbar interaction privately."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import struct
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh31_night import settings
from verify_sh28_workbench_gui import native_range_color


class ScrollInfo(ctypes.Structure):
    _fields_ = [('size', wintypes.UINT), ('mask', wintypes.UINT), ('minimum', ctypes.c_int),
                ('maximum', ctypes.c_int), ('page', wintypes.UINT), ('position', ctypes.c_int), ('track', ctypes.c_int)]


def scroll_info(native, window, axis=2):
    native.user.GetScrollInfo.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.POINTER(ScrollInfo)]
    result = ScrollInfo(size=ctypes.sizeof(ScrollInfo), mask=23)
    assert native.user.GetScrollInfo(window, axis, ctypes.byref(result))
    return result


def bounds(native, control):
    value = wintypes.RECT()
    assert native.user.GetWindowRect(control, ctypes.byref(value))
    return value.left, value.top, value.right, value.bottom


def capture_window(native, control):
    native.user.GetGUIThreadInfo.argtypes = [wintypes.DWORD, ctypes.c_void_p]
    data = ctypes.create_string_buffer(72)
    struct.pack_into('<I', data, 0, 72)
    process = wintypes.DWORD()
    thread = native.user.GetWindowThreadProcessId(control, ctypes.byref(process))
    assert native.user.GetGUIThreadInfo(thread, data)
    return struct.unpack_from('<Q', data, 24)[0]


def geometry(native, control, axis):
    left, top, right, bottom = bounds(native, control)
    length, breadth = (right - left, bottom - top) if axis == 0 else (bottom - top, right - left)
    state = scroll_info(native, control)
    track = length - 2 * breadth
    last = max(state.minimum, state.maximum - max(0, state.page - 1))
    thumb = min(track, max(8, track * state.page // (state.maximum - state.minimum + 1)))
    start = breadth + (state.position - state.minimum) * (track - thumb) // max(1, last - state.minimum)
    return length, breadth, start, thumb, state


def point(axis, along, cross):
    return (cross << 16) | along if axis == 0 else (along << 16) | cross


def capture_chrome(desktop, native, window, path):
    from PIL import Image
    time.sleep(.15)
    desktop.capture(native, window, path)
    outer = bounds(native, window)
    with Image.open(path) as capture:
        image = capture.convert('RGB')
    report = {}
    for identifier in range(230, 239):
        control = native.control(window, identifier)
        assert native.user.IsWindowVisible(control), ('missing dark scroll surface', identifier)
        left, top, right, bottom = bounds(native, control)
        pixels = list(image.crop((left - outer[0], top - outer[1], right - outer[0], bottom - outer[1])).getdata())
        dark = pixels.count((32, 36, 44))
        bright = sum(min(pixel) > 180 for pixel in pixels)
        assert dark > len(pixels) // 3 and bright < len(pixels) // 7, (identifier, dark, bright, len(pixels))
        report[str(identifier)] = {'dark_pixels': dark, 'bright_pixels': bright, 'pixels': len(pixels)}
    tree = native.control(window, 203)
    left, top, right, bottom = bounds(native, tree)
    tree_pixels = list(image.crop((left - outer[0], top - outer[1], right - outer[0], bottom - outer[1])).getdata())
    assert tree_pixels.count((44, 102, 104)) > 30, 'selected Project row has no dark selection color'
    left, top, right, bottom = bounds(native, native.control(window, 207))
    borders = [image.getpixel((column - outer[0], row - outer[1]))
               for row in (top, bottom - 1) for column in range(left, right)]
    assert sum(min(pixel) > 160 for pixel in borders) < 10, 'tab strip retains a light beveled border'
    left, top, right, bottom = bounds(native, native.control(window, 201))
    edge = [image.getpixel((left - outer[0], row - outer[1])) for row in range(top + 2, bottom - 24)]
    assert sum(min(pixel) > 110 for pixel in edge) < len(edge) // 5, 'output control retains its light nonclient bevel'
    return report


def verify(executable, output):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'private_desktop': True, 'desktop_switched': False, 'cursor_moved': False,
              'physical_mouse_drag_tested': False, 'checks': []}
    source = output / 'chrome.p'
    body = 'import system.io;\ni32 main() {io.println("CHROME");return 0;}\n'
    body += ('// ' + 'wide line ' * 90 + '\n') * 30 + '// Scroll preservation\n' * 6000
    source.write_text(body, encoding='utf-8')
    for index in range(90):
        (output / ('sample-' + str(index).zfill(3) + '.p')).write_text('io.println("not executed");\n', encoding='utf-8')
    environment = isolated_environment(output / 'state')
    ini = Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini'
    ini.parent.mkdir(parents=True, exist_ok=True)
    ini.write_text('[DesignV1]\nnight=1\n', encoding='utf-8')
    try:
        with GuiDesktop() as desktop, desktop.process([executable, 'edit', '--new-window', source], output,
                environment, output / 'owner') as owner:
            native = desktop.windows(owner)
            window = native.wait(lambda: next(iter(native.find(False)), None), 'editor')['hwnd']
            editor = native.control(window, 200)
            tree = native.control(window, 203)
            native.wait(lambda: native.text(native.control(window, 204)) == 'Opened', 'source ready')
            native.wait(lambda: all(native.user.IsWindowVisible(native.control(window, identifier)) for identifier in range(230, 236)), 'six dark scrollbars')
            root = native.message(tree, 4362, 0)
            assert root and native.message(tree, 4363, 9, root)
            native.wait(lambda: native_range_color(editor, 5000, 5010)['COLORREF'] == 0x8ac68b, 'long visible lines highlighted past 4096 units')
            report['surfaces'] = capture_chrome(desktop, native, window, output / 'night-chrome.png')
            for identifier, target, axis in ((230, editor, 0), (231, editor, 1), (234, tree, 0), (235, tree, 1)):
                control = native.control(window, identifier)
                length, breadth, start, thumb, state = geometry(native, control, axis)
                native.message(control, 513, 1, point(axis, start + thumb // 2, breadth // 2))
                assert capture_window(native, control) == control
                native.message(control, 512, 1, point(axis, length - 2 * breadth, breadth // 2))
                native.wait(lambda: scroll_info(native, target, axis).position > state.position, 'thumb drag ' + str(identifier))
                if identifier == 231:
                    native.wait(lambda: scroll_info(native, editor, 1).position > 65535, '32-bit vertical position')
                native.message(control, 514, 0, point(axis, length - 2 * breadth, breadth // 2))
                assert capture_window(native, control) != control
                native.post(control, 256, 36)
                native.wait(lambda: scroll_info(native, target, axis).position == state.minimum, 'Home restores scroll origin')
            report['checks'].append('horizontal/vertical editor and Project thumb drags update the backing controls, including positions beyond 65535; capture releases and Home works')
            vertical = native.control(window, 231)
            native.post(vertical, 522, ((-120) & 65535) << 16)
            native.wait(lambda: scroll_info(native, editor, 1).position > 0, 'wheel forwarded from scrollbar to source')
            native.post(vertical, 256, 36)
            native.wait(lambda: scroll_info(native, editor, 1).position == 0, 'origin after scrollbar wheel')
            length, breadth, start, thumb, state = geometry(native, vertical, 1)
            native.message(vertical, 513, 1, point(1, length - 2, breadth // 2))
            native.wait(lambda: scroll_info(native, editor, 1).position > 0, 'arrow click')
            initial = scroll_info(native, editor, 1).position
            native.wait(lambda: scroll_info(native, editor, 1).position > initial, 'held-arrow repeat')
            native.message(vertical, 31)
            assert capture_window(native, vertical) != vertical
            native.post(vertical, 256, 36)
            native.wait(lambda: scroll_info(native, editor, 1).position == 0, 'origin after capture cancellation')
            native.post(vertical, 256, 34)
            native.wait(lambda: scroll_info(native, editor, 1).position > 0, 'Page Down')
            native.post(vertical, 256, 36)
            native.wait(lambda: scroll_info(native, editor, 1).position == 0, 'origin after Page Down')
            native.user.SetWindowPos.argtypes = [wintypes.HWND, wintypes.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, wintypes.UINT]
            assert native.user.SetWindowPos(window, None, 0, 0, 1000, 700, 22)
            native.wait(lambda: bounds(native, window)[2] - bounds(native, window)[0] == 1000, 'resized frame')
            report['resized_surfaces'] = capture_chrome(desktop, native, window, output / 'night-resized.png')
            assert settings(native, window, True)
            native.wait(lambda: all(not native.user.IsWindowVisible(native.control(window, identifier)) for identifier in range(230, 239)), 'light mode restores native scrollbars')
            assert not settings(native, window, True)
            native.wait(lambda: native.user.IsWindowVisible(vertical), 'night scrollbars return')
            report['restored_surfaces'] = capture_chrome(desktop, native, window, output / 'night-restored.png')
            assert native.text(editor) == body and source.read_text(encoding='utf-8') == body
            assert native.message(editor, 184) == 0
            report['checks'].append('arrow repeat, Page Down, cancellation, resize, light/night restoration and long-line rendering preserve plain-text source')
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
