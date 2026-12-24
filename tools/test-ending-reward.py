import copy
import json
import unittest
from pathlib import Path

from ending_reward import apply_music, SCENE_BARS

ROOT = Path(__file__).resolve().parents[1]


class EndingRewardTests(unittest.TestCase):
    def test_take_two_scores_credits_and_keeps_the_original_epilogue_in_play(self):
        music = json.loads((ROOT / 'tools/script_v2/base/music.json').read_text())
        original = copy.deepcopy(music['chapters']['Epilogue']['bgm'])
        apply_music(music)
        self.assertEqual(music['credits']['file'], 'res://assets/audio/music/credits-mysterious.mp3')
        self.assertFalse(music['credits']['loop'])
        self.assertEqual(music['credits']['entry_seconds'], 0.0)
        for section in ('scene_music', 'departures'):
            self.assertTrue(all(cue['file'] != music['credits']['file'] for cue in music[section].values()))
        self.assertEqual(music['scene_music']['epilogue']['file'], original['file'])
        self.assertEqual(music['chapters']['Epilogue']['bgm']['file'], original['file'])
        self.assertEqual(music['finale']['file'], 'res://assets/audio/music/epilogue-theme.mp3')

    def test_repeated_generation_keeps_the_same_reward(self):
        music = json.loads((ROOT / 'tools/script_v2/base/music.json').read_text())
        apply_music(music)
        once = copy.deepcopy(music)
        apply_music(music)
        self.assertEqual(music, once)

    def test_scene_entrances_match_the_recorded_bar_grid(self):
        music = json.loads((ROOT / 'game/content/music.json').read_text())
        for scene, bar in SCENE_BARS.items():
            with self.subTest(scene=scene):
                cue = music['scene_music'][scene]
                self.assertAlmostEqual(cue['entry_seconds'], cue['beat'] + bar * 240 / cue['bpm'], delta=.00051)
                self.assertGreater(max(cue['bar_loudness'][bar:bar + 2]), cue['lufs'] - 9)
        self.assertEqual(music['scene_music']['one_year']['file'], music['scene_music']['c1_flat']['file'])
        self.assertEqual(music['scene_music']['p_meeting'], music['scene_music']['p_veyr'])


if __name__ == '__main__':
    unittest.main()
