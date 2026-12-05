"""Audit every captured desktop frame against complete pre/post-transition surfaces."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from PIL import Image, ImageChops, ImageDraw


def changed_fraction(first, second, masks=()):
    difference = ImageChops.difference(first, second)
    if masks:
        drawing = ImageDraw.Draw(difference)
        for rectangle in masks:
            drawing.rectangle(rectangle, fill=0)
    channels = difference.split()
    largest = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
    histogram = largest.histogram()
    return sum(histogram[9:]) / (first.width * first.height)


def stage_of(frame):
    red, green, blue = frame.getpixel((24, frame.height - 18))
    assert green > 20 and .45 < blue / green < .7, ('Invalid capture marker', red, green, blue)
    stage = round((red / green * 160 - 32) / 17)
    assert 0 <= stage <= 9, stage
    return stage


def frames(directory, size):
    width, height = size
    command = [shutil.which('ffmpeg'), '-v', 'error', '-i', str(directory / 'desktop-lossless.mkv'),
               '-vf', 'format=rgb24,setpts=N/60/TB', '-fps_mode', 'passthrough', '-f', 'rawvideo', '-']
    with (directory / 'decode.log').open('wb') as errors:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=errors, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            while True:
                raw = bytearray()
                while len(raw) < width * height * 3:
                    chunk = process.stdout.read(width * height * 3 - len(raw))
                    if not chunk:
                        break
                    raw.extend(chunk)
                if not raw:
                    break
                assert len(raw) == width * height * 3, 'Truncated decoded frame'
                yield Image.frombytes('RGB', size, bytes(raw))
            assert process.wait(15) == 0, 'Decoder failed; see decode.log'
        finally:
            process.stdout.close()
            if process.poll() is None:
                process.kill()
            process.wait(15)


def load_review(path, recording, movie_sha):
    review = json.loads(path.read_text())
    assert review['schema'] == 'openc.sh36.native_animation_review.v1'
    assert review['sha256'] == recording['sha256'] and review['recording_sha256'] == movie_sha, 'Review belongs to different footage or executable'
    assert recording.get('native_transition_windows') == [True, True] and recording.get('system_minimize_animations') is True, 'Animation review requires restored native transitions'
    assert review['reviewer'] and len(review['notes']) >= 20
    entries = {}
    for entry in review['frames']:
        assert entry['classification'] == 'coherent_native_transition', 'Glitched frames cannot be approved'
        assert entry['frame'] not in entries and len(entry['frame_sha256']) == 64
        entries[entry['frame']] = entry
    return entries


def audit(directory, review_path=None):
    recording = json.loads((directory / 'recording.json').read_text())
    assert recording['status'] == 'RECORDED'
    with (directory / 'desktop-lossless.mkv').open('rb') as movie:
        movie_sha = hashlib.file_digest(movie, 'sha256').hexdigest()
    reviews = load_review(review_path, recording, movie_sha) if review_path else {}
    reviewed = []
    size = tuple(recording['physical_size'])
    probe = subprocess.run([shutil.which('ffprobe'), '-v', 'error', '-select_streams', 'v:0',
                            '-show_entries', 'frame=best_effort_timestamp_time', '-of', 'json',
                            str(directory / 'desktop-lossless.mkv')], capture_output=True, check=True,
                           creationflags=subprocess.CREATE_NO_WINDOW)
    timestamps = [float(row['best_effort_timestamp_time']) for row in json.loads(probe.stdout)['frames']]
    references = {}
    crop = (0, 0, size[0], size[1] - 48)
    for frame in frames(directory, size):
        references[stage_of(frame)] = frame.crop(crop)
    assert set(references) == set(range(10)), 'All Light/Night states must be recorded'
    neutral = Image.new('RGB', references[3].size, references[3].getpixel((0, 0)))
    for stage, reference in references.items():
        painted = changed_fraction(reference, neutral)
        assert (painted < .005) if recording['stage_shapes'][str(stage)]['minimized'] else (painted > .02), ('Invalid settled surface', stage, painted)
    for stage, reference in references.items():
        reference.resize((960, (size[1] - 48) // 2)).save(directory / f'reference-stage-{stage}.png')
    masks = {}
    for stage, shape in recording['stage_shapes'].items():
        masks[int(stage)] = []
        if not shape['minimized']:
            left, top, right, bottom = shape['bounds']
            masks[int(stage)].append((max(0, left), max(0, top), min(size[0] - 1, right), shape['client_origin'][1] - 1))
    predecessors = {1: 0, 2: 1, 3: 2, 4: 3, 6: 5, 7: 6, 8: 7, 9: 8}
    starts = {}
    completed = {}
    rows = []
    failures = []
    comparisons = {}
    for index, frame in enumerate(frames(directory, size)):
        stage = stage_of(frame)
        if stage not in predecessors:
            continue
        starts.setdefault(stage, timestamps[index])
        image = frame.crop(crop)
        key = (stage, hashlib.sha256(image.tobytes()).digest())
        if key not in comparisons:
            comparisons[key] = (changed_fraction(image, references[stage], masks[stage]),
                                changed_fraction(image, references[predecessors[stage]], masks[predecessors[stage]]))
        target, previous = comparisons[key]
        complete = target <= .0025
        valid = complete or (stage not in completed and previous <= .0025)
        frame_sha = key[1].hex()
        approved = False
        if not valid and index in reviews:
            assert reviews[index]['frame_sha256'] == frame_sha, 'Reviewed frame bytes changed'
            assert not (stage in completed and previous <= .0025), 'A completed transition must not bounce back to the old scene'
            valid = True
            approved = True
            reviewed.append(index)
        if complete:
            completed.setdefault(stage, timestamps[index])
        if not valid:
            failures.append(index)
            image.resize((960, (size[1] - 48) // 2)).save(directory / f'rejected-{index:04}.png', compress_level=1)
            image.save(directory / f'review-frame-{index:04}.png', compress_level=1)
        rows.append({'frame': index, 'pts': timestamps[index], 'stage': stage,
                     'target_changed_fraction': target, 'previous_changed_fraction': previous, 'valid': valid,
                     'frame_sha256': frame_sha, 'native_animation_visually_reviewed': approved})
    assert index + 1 == len(timestamps), 'Frame/timestamp count mismatch'
    latencies = {stage: round((completed.get(stage, timestamps[-1]) - starts[stage]) * 1000, 3) for stage in predecessors}
    gaps = [(second - first) * 1000 for first, second in zip(timestamps, timestamps[1:])]
    assert set(reviewed) == set(reviews), 'Review includes missing or non-exception frames'
    animation_limit = 500 if recording.get('native_transition_windows') == [True, True] and recording.get('system_minimize_animations') is True else 150
    report = {'status': 'PASS' if not failures and set(completed) == set(predecessors) and max(latencies.values()) <= animation_limit else 'FAIL',
              'sha256': recording['sha256'], 'recording_sha256': movie_sha,
              'frames': len(timestamps), 'audited_transition_frames': len(rows), 'rejected_frames': failures,
              'transition_latency_ms': latencies, 'largest_capture_gap_ms': round(max(gaps), 3),
              'capture_limit': 'Actual sampled desktop frames, not proof of every display refresh',
              'pixel_tolerance': 8, 'changed_pixel_fraction_limit': .0025, 'caption_only_masks': masks, 'rows': rows}
    report.update(native_animation_visually_reviewed=reviewed, animation_completion_limit_ms=animation_limit,
                  manual_review_sha256=hashlib.sha256(review_path.read_bytes()).hexdigest() if review_path else None,
                  method='Exact settled-frame comparison; explicit footage-bound visual review for native animation exceptions')
    (directory / 'frame-audit.json').write_text(json.dumps(report, indent=2) + '\n')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--recording', type=Path, required=True)
    parser.add_argument('--review', type=Path, help='Explicit per-frame visual review of coherent native Windows animations; never automatic acceptance')
    arguments = parser.parse_args()
    result = audit(arguments.recording.resolve(strict=True), arguments.review.resolve(strict=True) if arguments.review else None)
    print(json.dumps({key: value for key, value in result.items() if key != 'rows'}, indent=2))
    raise SystemExit(0 if result['status'] == 'PASS' else 1)
