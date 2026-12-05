"""Run the complete UI/CLI regression matrix serially on one frozen executable."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

from verify_sh28_final import source_inventory

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
CHECKS = (
    ('tooltips', 'verify_sh31_tooltips.py'),
    ('night-chrome', 'verify_sh31_night_chrome.py'),
    ('gui-ux', 'verify_sh28_gui_ux.py'),
    ('night-lifecycle', 'verify_sh31_night_lifecycle.py'),
    ('easy-run', 'verify_sh28_easy_run.py'),
    ('design', 'verify_sh31_ui.py'),
    ('commands', 'verify_sh31_commands.py'),
    ('repaint', 'verify_sh31_repaint.py'),
    ('examples', 'verify_sh30_examples.py'),
    ('gui-foundations', 'verify_gui_foundations.py'),
    ('night', 'verify_sh31_night.py'),
    ('scroll', 'verify_sh31_scroll.py'),
    ('reference', 'verify_sh29_gui.py'),
    ('launch', 'verify_sh28_launch.py'),
    ('tab-files', 'verify_sh31_tab_files.py'),
    ('headless', 'verify_sh28_workbench_ci.py'),
    ('reference-design', 'verify_sh32_reference.py'),
    ('reference-instance', 'verify_sh32_reference_instance.py'),
    ('console-session', 'verify_sh33_console.py'),
    ('window-transitions', 'verify_sh36_transitions.py'),
    ('windows-manifest', 'verify_sh36_manifest.py'),
    ('first-visible-startup', 'verify_sh34_startup.py'),
    ('full-launch', 'verify_sh35_launch.py'),
    ('ui-responsiveness', 'verify_sh34_ui_responsiveness.py'),
    ('typing', 'verify_sh31_typing.py'),
)
PRIVATE_WRAPPER = {'gui-ux', 'easy-run', 'reference', 'launch', 'headless'}


def recording_metadata(directory, expected_sha, kind):
    metadata = json.loads((directory / 'recording.json').read_text())
    assert metadata['status'] == 'RECORDED' and metadata['sha256'] == expected_sha and metadata['kind'] == kind, 'Recording identity mismatch'
    assert metadata['recorder_sha256'] == hashlib.sha256((HERE / 'record_sh36_desktop.py').read_bytes()).hexdigest(), 'Capture producer changed'
    with (directory / 'desktop-lossless.mkv').open('rb') as movie:
        assert metadata['recording_sha256'] == hashlib.file_digest(movie, 'sha256').hexdigest(), 'Capture bytes changed'
    return metadata


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--executable', type=Path, required=True)
    parser.add_argument('--source-project', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--record-desktop', action='store_true', help='Explicitly show owned test windows for two actual-monitor recordings')
    parser.add_argument('--wait-for-capture-ready', action='store_true', help='After quiet checks, wait for OUTPUT/capture.ready before showing test windows')
    parser.add_argument('--capture-first', action='store_true', help='Validate physical frames first, then run all quiet checks only if both audits pass')
    parser.add_argument('--capture-method', choices=['ddagrab', 'wgc'], default='ddagrab')
    parser.add_argument('--recordings', type=Path, help='Re-audit an existing exact-build capture pair, including any explicit native-animation review')
    arguments = parser.parse_args()
    if arguments.capture_first and not (arguments.record_desktop or arguments.recordings):
        parser.error('--capture-first requires --record-desktop or --recordings')
    if arguments.recordings and (arguments.record_desktop or arguments.wait_for_capture_ready):
        parser.error('--recordings cannot show new windows or wait for capture readiness')
    executable = arguments.executable.resolve(strict=True)
    project = arguments.source_project.resolve(strict=True)
    output = arguments.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    assert executable.stat().st_size <= 12 * 1048576, 'Single binary exceeds 12 MiB'
    frozen = source_inventory(ROOT)
    (output / 'source-freeze.json').write_text(json.dumps(frozen, indent=2) + '\n')
    rows = []

    def run(name, commands, extend=False):
        begin = time.monotonic()
        code = 0
        with (output / (name + '.log')).open('ab' if extend else 'wb') as stream:
            for command in commands:
                try:
                    result = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                            timeout=600, creationflags=subprocess.CREATE_NO_WINDOW)
                    code = result.returncode
                except subprocess.TimeoutExpired:
                    code = 124
                if code:
                    break
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest, 'Candidate changed during matrix'
        row = {'name': name, 'exit_code': code, 'seconds': round(time.monotonic() - begin, 3), 'commands': commands}
        if extend:
            previous = next(item for item in rows if item['name'] == name)
            previous['exit_code'] = code
            previous['seconds'] = round(previous['seconds'] + row['seconds'], 3)
            previous['commands'].extend(commands)
            row = previous
        else:
            rows.append(row)
        print(json.dumps(row), flush=True)
        return code

    def quiet_checks():
        for name, script in CHECKS:
            command = [sys.executable, str(HERE / script), '--executable', str(executable), '--output', str(output / name)]
            if name == 'launch':
                command[2] = '--compiler'
                command.extend(['--source-project', str(project)])
            if name == 'gui-foundations':
                command.append('--embedded')
            if name in PRIVATE_WRAPPER:
                command = [sys.executable, str(HERE / 'gui_test_desktop.py'), '--output', str(output / (name + '-desktop')),
                           '--timeout', '420', '--', *command]
            run(name, [command])

    ready = not arguments.wait_for_capture_ready

    def desktop_checks():
        nonlocal ready
        if not (arguments.record_desktop or arguments.recordings) or any(row['exit_code'] for row in rows):
            return
        if arguments.wait_for_capture_ready:
            signal = output / 'capture.ready'
            print(json.dumps({'awaiting_capture_ready': str(signal), 'visible_recordings': 2}), flush=True)
            deadline = time.monotonic() + 300
            while time.monotonic() < deadline and not signal.is_file():
                time.sleep(.05)
            ready = signal.is_file()
        if not ready:
            return
        captured = []
        for kind in ('editor', 'reader'):
            name = 'desktop-' + kind
            directory = str(output / name)
            if arguments.recordings:
                original = arguments.recordings.resolve(strict=True) / name
                recording_metadata(original, digest, kind)
                Path(directory).mkdir()
                for filename in ('recording.json', 'desktop-lossless.mkv', 'native-animation-review.json'):
                    if (original / filename).is_file():
                        shutil.copyfile(original / filename, Path(directory) / filename)
                code = 0
            else:
                code = run(name, [[sys.executable, str(HERE / 'record_sh36_desktop.py'), '--executable', str(executable),
                                  '--output', directory, '--kind', kind, '--capture', arguments.capture_method]])
            if code:
                break
            captured.append((name, directory))
        for name, directory in captured:
            command = [sys.executable, str(HERE / 'verify_sh36_frames.py'), '--recording', directory]
            review = Path(directory) / 'native-animation-review.json'
            if review.is_file():
                command.extend(['--review', str(review)])
            run(name, [command], extend=not bool(arguments.recordings))
    if arguments.capture_first:
        desktop_checks()
        if len(rows) == 2 and all(row['exit_code'] == 0 for row in rows):
            quiet_checks()
    else:
        quiet_checks()
        desktop_checks()
    snapshot = project.parent / 'snapshot/compiler/selfhost/source'
    assert snapshot.is_dir(), 'Missing compiler snapshot for candidate'
    mismatches = [path.name for path in snapshot.glob('*.p') if path.read_bytes() != (HERE / 'source' / path.name).read_bytes()]
    unchanged = frozen == source_inventory(ROOT)
    manifest_path=json.loads(project.read_text()).get('windows_manifest')
    manifest_matches=bool(manifest_path) and (project.parent/manifest_path).read_bytes()==(HERE/'openc.windows.manifest').read_bytes()
    expected_names = {name for name, script in CHECKS} | {'desktop-editor', 'desktop-reader'}
    report = {'status': 'PASS' if len(rows) == len(expected_names) and {row['name'] for row in rows} == expected_names and all(row['exit_code'] == 0 for row in rows) and unchanged and not mismatches and manifest_matches else 'FAIL',
              'sha256': digest, 'bytes': executable.stat().st_size, 'MiB': executable.stat().st_size / 1048576,
              'under_12_MiB': executable.stat().st_size <= 12 * 1048576, 'source_unchanged': unchanged,
              'source_fingerprint': frozen['fingerprint'], 'snapshot_mismatches': mismatches,
              'snapshot_manifest_matches':manifest_matches,
              'checks': rows, 'all_checks_serial': True, 'performance_checks_exclusive': True,
              'capture_ready_received': ready,
              'capture_first': arguments.capture_first,
              'recordings_imported': str(arguments.recordings.resolve()) if arguments.recordings else None,
              'scope': 'UI/CLI regressions and physical desktop samples; not strict bootstrap release qualification',
              'release_qualified': False}
    (output / 'regression-summary.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({key: value for key, value in report.items() if key != 'checks'}, indent=2))
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
