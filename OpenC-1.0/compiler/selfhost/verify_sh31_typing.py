"""Measure paced large-document input and paint acknowledgement on private desktops."""
import argparse
import ctypes
from ctypes import wintypes
import hashlib
import json
from pathlib import Path
import statistics
import threading
import time

from gui_test_desktop import GuiDesktop
from verify_sh29_reference import isolated_environment
from verify_sh28_workbench_gui import native_range_color


def percentile(values, ratio):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int((len(ordered) - 1) * ratio + .5))]


def scenario(executable, output, size, position, night, cadence=.025, dense=False):
    output.mkdir(parents=True)
    line = '// large document: Unicode π 世界 🙂 and ordinary identifier_names 0123456789\n'
    if dense:
        line = 'i32 ordinary_identifier = 123456; // Unicode π 世界 🙂\n'
    body = line * (size // len(line.encode('utf-8'))) + '// tail '
    insertion = 0 if position == 'start' else len(body)
    if position == 'middle':
        insertion = body.find('\n', len(body) // 2) + 1
        insertion = body.find(' and ', insertion)
    payload = 'quick_typing_0123456789ab'
    expected = body[:insertion] + payload + body[insertion:]
    source = output / 'typing.p'
    source.write_text(body, encoding='utf-8')
    environment = isolated_environment(output / 'state')
    ini = Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini'
    ini.parent.mkdir(parents=True, exist_ok=True)
    ini.write_text('[DesignV1]\nnight=' + str(int(night)) + '\n', encoding='utf-8')
    result = {'source_bytes': len(body.encode('utf-8')), 'position': position, 'night': night, 'structure': 'dense code' if dense else 'comments'}
    with GuiDesktop() as desktop, desktop.process([executable, 'edit', '--new-window', source], output,
            environment, output / 'owner') as owner:
        native = desktop.windows(owner)
        window = native.wait(lambda: next(iter(native.find(False)), None), 'typing editor', timeout=20)['hwnd']
        editor = native.control(window, 200)
        native.wait(lambda: native.text(native.control(window, 204)) == 'Opened', 'source ready', timeout=20)
        units = len(body[:insertion].encode('utf-16-le')) // 2
        native.message(editor, 177, units, units)
        native.message(editor, 183)
        time.sleep(.5)
        native.user.GetUpdateRect.argtypes = [wintypes.HWND, ctypes.c_void_p, wintypes.BOOL]
        native.user.GetPropW.argtypes = [wintypes.HWND, wintypes.LPCWSTR]
        native.user.GetPropW.restype = ctypes.c_void_p
        baseline = native.message(editor, 14)
        sent = [None] * len(payload)
        acknowledged = [None] * len(payload)
        errors = []
        stop = threading.Event()

        def type_keys():
            previous = desktop.user.GetThreadDesktop(desktop.kernel.GetCurrentThreadId())
            try:
                assert desktop.user.SetThreadDesktop(desktop.handle)
                deadline = time.perf_counter()
                for index, character in enumerate(payload):
                    if stop.wait(max(0, deadline - time.perf_counter())):
                        break
                    sent[index] = time.perf_counter()
                    native.post(editor, 258, ord(character))
                    deadline += cadence
            except BaseException as error:
                errors.append(repr(error))
            finally:
                desktop.user.SetThreadDesktop(previous)

        sender = threading.Thread(target=type_keys, daemon=True)
        sender.start()
        deadline = time.perf_counter() + 15
        try:
            while time.perf_counter() < deadline and acknowledged[-1] is None:
                length = native.message(editor, 14)
                if not native.user.GetUpdateRect(editor, None, False) and not native.user.GetPropW(editor, 'SysSetRedraw'):
                    now = time.perf_counter()
                    for index in range(min(len(payload), max(0, length - baseline))):
                        if sent[index] is not None and acknowledged[index] is None:
                            acknowledged[index] = now
                time.sleep(.001)
            assert not errors and all(value is not None for value in acknowledged), (errors, acknowledged)
        finally:
            stop.set()
            sender.join(5)
        assert not sender.is_alive()
        latency = [(finished - started) * 1000 for started, finished in zip(sent, acknowledged)]
        result.update(median_ms=statistics.median(latency), p95_ms=percentile(latency, .95),
                      max_ms=max(latency), samples_ms=latency, cadence_ms=cadence * 1000)
        (output / 'timing.json').write_text(json.dumps(result, indent=2) + '\n')
        assert native.text(editor) == expected, 'paced input lost or reordered characters'
        before_caret = body[:insertion] + payload
        expected_details = 'Ln ' + str(before_caret.count('\n') + 1) + ', Col ' + str(len(before_caret.rsplit('\n', 1)[-1]) + 1)
        native.wait(lambda: native.text(native.control(window, 223)).startswith(expected_details + ' '), 'Unicode line/column after typing')
        native.action(window, 102)
        try:
            native.wait(lambda: native.text(native.control(window, 204)) == 'Saved', 'save completed after input', timeout=15)
            assert source.read_text(encoding='utf-8') == expected, 'exact UTF-8 save after input'
            assert source.read_bytes() == expected.encode('utf-8'), 'saved source must retain normalized UTF-8/LF bytes'
        except AssertionError:
            result['save_failure'] = {'title': native.text(window), 'status': native.text(native.control(window, 204)),
                                      'modified': native.message(editor, 184), 'disk_bytes': source.stat().st_size}
            (output / 'timing.json').write_text(json.dumps(result, indent=2) + '\n')
            raise
        native.action(window, 103)
        native.wait(lambda: native.text(editor) != expected, 'typing Undo', timeout=15)
        undone = native.text(editor)
        assert any(undone == body[:insertion] + payload[:count] + body[insertion:] for count in range(len(payload))), 'Undo damaged surrounding Unicode source'
        native.action(window, 104)
        native.wait(lambda: native.text(editor) == expected, 'typing Redo', timeout=15)
        native.post(window, 16)
        assert owner.wait(15) == 0
        result['correctness'] = 'ordered characters, exact UTF-8 save, Unicode surroundings and Undo/Redo verified'
    return result


def syntax_checkpoint(executable, output, night):
    output.mkdir(parents=True)
    prefix = '// checkpoint π🙂 filler\n' * 7000
    body = prefix + 'import system.io;\n'
    source = output / 'checkpoint.p'
    source.write_text(body, encoding='utf-8')
    environment = isolated_environment(output / 'state')
    ini = Path(environment['LOCALAPPDATA']) / 'OpenC/workbench-v1.ini'
    ini.parent.mkdir(parents=True, exist_ok=True)
    ini.write_text('[DesignV1]\nnight=' + str(int(night)) + '\n', encoding='utf-8')
    keyword = 0xea92c7 if night else 0xb5007a
    comment = 0x8ac68b if night else 0x216622
    units = len(prefix.encode('utf-16-le')) // 2
    with GuiDesktop() as desktop, desktop.process([executable, 'edit', '--new-window', source], output,
            environment, output / 'owner') as owner:
        native = desktop.windows(owner)
        window = native.wait(lambda: next(iter(native.find(False)), None), 'checkpoint editor')['hwnd']
        editor = native.control(window, 200)
        native.message(editor, 177, units, units)
        native.message(editor, 183)
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'initial distant syntax')
        letter = ctypes.create_unicode_buffer('s')
        empty = ctypes.create_unicode_buffer('')
        native.message(editor, 177, units + 6, units + 6)
        native.message(editor, 194, 1, ctypes.addressof(letter))
        plain = 0xf0e8e3 if night else 0x292017
        native.wait(lambda: native_range_color(editor, units, units + 7)['COLORREF'] == plain, 'local edit clears obsolete keyword color')
        native.message(editor, 177, units + 6, units + 7)
        native.message(editor, 194, 1, ctypes.addressof(empty))
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'local edit restores keyword color')
        native.message(editor, 177, units + 6, units + 6)
        native.message(editor, 194, 1, ctypes.addressof(letter))
        native.wait(lambda: native.message(editor, 184) == 0, 'first local edit synchronized')
        leading = ctypes.create_unicode_buffer('x')
        native.message(editor, 177, units, units)
        native.message(editor, 194, 1, ctypes.addressof(leading))
        native.wait(lambda: native_range_color(editor, units, units + 8)['COLORREF'] == plain, 'merged local edits shift their dirty range')
        restored = ctypes.create_unicode_buffer('import')
        native.message(editor, 177, units, units + 8)
        native.message(editor, 194, 1, ctypes.addressof(restored))
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'merged local edit restoration')
        opening = ctypes.create_unicode_buffer('/*')
        native.message(editor, 177, 0, 0)
        native.message(editor, 194, 1, ctypes.addressof(opening))
        native.message(editor, 177, units + 2, units + 2)
        native.message(editor, 183)
        native.wait(lambda: native_range_color(editor, units + 2, units + 8)['COLORREF'] == comment, 'prefix edit invalidates cached lexical context')
        native.message(editor, 177, 0, 2)
        native.message(editor, 194, 1, ctypes.addressof(empty))
        native.message(editor, 177, units, units)
        native.message(editor, 183)
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'restored prefix reparses distant syntax')
        native.set_text(editor, body.replace('system.io', 'system.ix'))
        native.message(editor, 177, units, units)
        native.message(editor, 183)
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'whole replacement restores untouched keyword styling')
        native.set_text(editor, body)
        native.message(editor, 177, units, units)
        native.message(editor, 183)
        native.wait(lambda: native_range_color(editor, units, units + 6)['COLORREF'] == keyword, 'original styling restored')
        assert native.text(editor) == body
        native.wait(lambda: not native.text(window).endswith(' *'), 'checkpoint source returned to clean state')
        native.post(window, 16)
        assert owner.wait(15) == 0
    return {'night': night, 'prefix_edit_invalidation': True, 'multiline_comment_state': True,
            'local_keyword_invalidation': True, 'merged_local_edits': True, 'whole_replacement_styles': True}


def verify(executable, output, baseline):
    output.mkdir(parents=True, exist_ok=False)
    report = {'status': 'FAIL', 'sha256': hashlib.sha256(executable.read_bytes()).hexdigest(),
              'private_desktop': True, 'desktop_switched': False, 'cursor_moved': False,
              'scope': 'posted WM_CHAR to native text length plus completed native paint; not physical-display compositor timing',
              'budget': {'p95_ms': 50, 'max_ms': 150}, 'cases': [], 'baseline': baseline}
    try:
        combinations = [(512 * 1024, 'end', False, .025, False)] if baseline else [
            (size, position, night, .025, False) for size in (512 * 1024, 900 * 1024)
            for position in ('start', 'middle', 'end') for night in (False, True)]
        if not baseline:
            combinations += [(900 * 1024, 'end', night, .125, dense) for dense in (False, True) for night in (False, True)]
        for index, (size, position, night, cadence, dense) in enumerate(combinations):
            result = scenario(executable, output / ('case-' + str(index)), size, position, night, cadence, dense)
            report['cases'].append(result)
            print(json.dumps({key: value for key, value in result.items() if key != 'samples_ms'}), flush=True)
        report['latency_pass'] = all(case['p95_ms'] <= 50 and case['max_ms'] <= 150 for case in report['cases'])
        if not baseline:
            assert report['latency_pass'], 'large-file typing latency budget exceeded'
            report['syntax_checkpoint_checks'] = [syntax_checkpoint(executable, output / ('syntax-' + str(int(night))), night) for night in (False, True)]
        report['status'] = 'BASELINE_OBSERVED' if baseline else 'PASS'
    finally:
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--baseline', action='store_true')
    arguments = parser.parse_args()
    verify(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.baseline)


if __name__ == '__main__':
    main()
