import unittest
import re
from pathlib import Path
import json
import tempfile

from PIL import Image, ImageDraw

from verify_sh36_frames import changed_fraction, load_review, stage_of


class FrameOracleTests(unittest.TestCase):
    def test_animation_review_is_bound_to_footage_and_native_mode(self):
        recording={'sha256':'a'*64,'native_transition_windows':[True,True],'system_minimize_animations':True}
        review={'schema':'openc.sh36.native_animation_review.v1','sha256':'a'*64,'recording_sha256':'b'*64,
                'reviewer':'test reviewer','notes':'All listed animation frames inspected individually.',
                'frames':[{'frame':7,'frame_sha256':'c'*64,'classification':'coherent_native_transition'}]}
        with tempfile.TemporaryDirectory() as temporary:
            path=Path(temporary)/'review.json';path.write_text(json.dumps(review))
            self.assertEqual(set(load_review(path,recording,'b'*64)),{7})
            with self.assertRaises(AssertionError):load_review(path,recording,'d'*64)
            with self.assertRaises(AssertionError):load_review(path,{**recording,'sha256':'e'*64},'b'*64)
            with self.assertRaises(AssertionError):load_review(path,{**recording,'native_transition_windows':[False,False]},'b'*64)
            review['frames'][0]['classification']='glitch';path.write_text(json.dumps(review))
            with self.assertRaises(AssertionError):load_review(path,recording,'b'*64)

    def test_animation_optout_is_limited_to_first_presentation(self):
        source=(Path(__file__).resolve().parent/'source/sh34_presentation.p').read_text(encoding='utf-8')
        present=source.split('unsafe bool sh34_startup_present(',1)[1].split('unsafe ptr Sh34Placement',1)[0]
        self.assertIn('sh28_os(host,210,gui.window,3,sh28_address(disabled),4,0,0)',present)
        self.assertIn('OpenC.Transitions.Native.v1',present)

    def test_api_slots_have_one_meaning(self):
        meanings = {}
        folder = Path(__file__).resolve().parent / 'source'
        for path in folder.glob('*.p'):
            source = path.read_text(encoding='utf-8')
            bindings = [(int(number), library.lower(), symbol) for number, library, symbol in re.findall(
                r'sh28_host_bind\(\s*\w+\s*,\s*(\d+)\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"', source)]
            for library, entries in re.findall(r'sh31_api_group\(\s*\w+\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"', source):
                bindings.extend((int(entry[:2], 16), library.lower(), entry[2:]) for entry in entries.split('|') if entry)
            for number, library, symbol in bindings:
                self.assertLess(number, 256, (path.name, number))
                identity = (library, symbol)
                self.assertEqual(meanings.setdefault(number, identity), identity, (number, meanings[number], identity, path.name))

    def test_complete_frame(self):
        image = Image.new('RGB', (400, 300), '#dde4ec')
        self.assertEqual(changed_fraction(image, image), 0)

    def test_black_unpainted_editor(self):
        image = Image.new('RGB', (400, 300), '#dde4ec')
        broken = image.copy()
        ImageDraw.Draw(broken).rectangle((90, 60, 390, 230), fill=0)
        self.assertGreater(changed_fraction(broken, image), .0025)

    def test_white_flash_in_night(self):
        image = Image.new('RGB', (400, 300), '#151a23')
        broken = image.copy()
        ImageDraw.Draw(broken).rectangle((0, 40, 399, 80), fill='white')
        self.assertGreater(changed_fraction(broken, image), .0025)

    def test_caption_mask_does_not_hide_client(self):
        image = Image.new('RGB', (400, 300), '#151a23')
        changed = image.copy()
        ImageDraw.Draw(changed).rectangle((0, 0, 399, 29), fill='white')
        self.assertEqual(changed_fraction(changed, image, [(0, 0, 399, 29)]), 0)
        ImageDraw.Draw(changed).rectangle((0, 30, 399, 60), fill='white')
        self.assertGreater(changed_fraction(changed, image, [(0, 0, 399, 29)]), .0025)

    def test_dimmed_capture_markers(self):
        for stage in range(10):
            image = Image.new('RGB', (100, 100))
            image.putpixel((24, 82), tuple(round(value * .55) for value in (32 + 17 * stage, 160, 91)))
            self.assertEqual(stage_of(image), stage)


if __name__ == '__main__':
    unittest.main()
