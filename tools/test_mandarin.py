"""Run with python3 tools/test_mandarin.py. No model weights needed."""

import unittest
from mandarin import guide_pronunciation, jobs, say_zh
from pace_mandarin import analyze, tempo_for
from script import compose
from voices import inventory, say


class RecordingTests(unittest.TestCase):
    def test_shared_cues_without_a_track(self):
        self.assertEqual(say("host", "Your turn.")["lang"], "en")
        self.assertEqual(say("f", "안녕하세요.")["lang"], "ko")

    def test_every_spoken_and_reference_line_has_a_recording(self):
        for track in ('zh1', 'zh2'):
            with self.subTest(track=track):
                self.check_track(track)

    def check_track(self, track):
        takes = jobs(track)
        keys = {j["key"] + "-" + kind for j in takes for kind in j["targets"]}
        expected = set()
        for n in range(1, 31):
            for entries in (inventory(track, n), compose(track, n, 15)):
                expected.update(e["key"] for e in entries if e["lang"] == "zh")
        self.assertEqual(keys, expected)
        self.assertTrue(all(j["py"] for j in takes))

    def test_dialogue_and_practice_share_the_take_but_have_separate_masters(self):
        variants = [say_zh(r, "量一下。") for r in ("g", "G", "word-g")]
        self.assertEqual(len({v["key"].split("-")[0] for v in variants}), 1)
        self.assertEqual(len({v["key"] for v in variants}), 3)
        self.assertEqual(len({v["voice"] for v in variants}), 1)
        self.assertNotEqual(variants[0]["key"], say_zh("f", "量一下。")["key"])

    def test_english_name_aids_are_private_to_the_shanghai_guide(self):
        text = "Lin Yue's friend Wang Lei is near Jing'an Temple."
        guided = say("host", text, "zh1")
        self.assertEqual(guided["text"], text)
        self.assertEqual(guided["spoken"], guide_pronunciation(text))
        self.assertNotEqual(guided["spoken"], text)
        self.assertEqual(say("host", text, "ja1")["spoken"], text)

    def test_timing_excludes_hesitations_and_outer_silence(self):
        tone = b"\xc0\x0b" * 240
        quiet = bytes(480)
        a, b, span, sounding, gaps = analyze(
            quiet * 12 + tone * 60 + quiet * 55 + tone * 40 + quiet * 8
        )
        self.assertEqual((a, b), (12, 167))
        self.assertEqual(gaps, [(72, 127)])
        self.assertAlmostEqual(span, 1.55)
        self.assertAlmostEqual(sounding, 1.10)
        with self.assertRaises(ValueError):
            analyze(quiet * 60)

    def test_fast_questions_slow_more_than_clear_replies(self):
        for n in range(1, 19):
            fast = tempo_for(n, n / 6, "dialogue")
            careful = tempo_for(n, n / 6, "study")
            relaxed = tempo_for(n, n / 2.5, "dialogue")
            self.assertLess(careful, fast)
            self.assertLessEqual(fast * 6, 4.35)
            self.assertEqual(relaxed, 1.0)


if __name__ == "__main__":
    unittest.main()
