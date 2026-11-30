#!/usr/bin/env python3
"""Verify the last wind on Veyr: wind, rising engines, and quiet silence in one take."""
import hashlib
import json
import unittest
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = json.loads((ROOT / "game/assets/audio/soundscape-manifest.json").read_text())
PROVENANCE = ROOT / "game/assets/audio/sources/veyr-wind/veyr-wind.json"
CAMPAIGN = json.loads((ROOT / "game/content/campaign.json").read_text())


def rms_db(samples: np.ndarray, rate: int, start_s: float, end_s: float) -> float:
    seg = samples[int(start_s * rate):int(end_s * rate)]
    return 20.0 * np.log10(max(1e-9, float(np.sqrt(np.mean(seg ** 2)))))


class VeyrWindTests(unittest.TestCase):
    def test_provenance_and_manifest_match_built_take(self):
        entry = MANIFEST["veyr_wind"]
        self.assertEqual(entry["provenance"], "game/assets/audio/sources/veyr-wind/veyr-wind.json")
        audio_path = ROOT / "game" / entry["file"].removeprefix("res://")
        self.assertTrue(audio_path.is_file())
        self.assertEqual(hashlib.sha256(audio_path.read_bytes()).hexdigest(), entry["sha256"])

        meta = json.loads(PROVENANCE.read_text())
        for name, spec in meta["masters"].items():
            stem_path = PROVENANCE.parent / name
            self.assertTrue(stem_path.is_file(), name)
            self.assertEqual(hashlib.sha256(stem_path.read_bytes()).hexdigest(), spec["sha256"], name)

    def test_take_has_wind_rising_engines_and_quiet_tail(self):
        entry = MANIFEST["veyr_wind"]
        audio_path = ROOT / "game" / entry["file"].removeprefix("res://")
        samples, rate = sf.read(audio_path, always_2d=True)
        mono = samples.mean(axis=1)
        duration = len(mono) / rate
        self.assertGreaterEqual(duration, 15.0)
        self.assertLessEqual(duration, 19.0, "fits comfortably inside the live broadcast desk wait")

        peak_db = 20.0 * np.log10(max(1e-9, float(np.abs(samples).max())))
        self.assertLess(peak_db, -1.0, "leaves clean headroom without clipping")

        wind_db = rms_db(mono, rate, 1.0, 5.5)
        engines_db = rms_db(mono, rate, 7.5, 10.5)
        tail_db = rms_db(mono, rate, duration - 2.5, duration)

        self.assertGreater(engines_db, wind_db + 6.0, "departure engines rise well above the wind")
        self.assertLess(tail_db, wind_db - 20.0, "ends in deep quiet after the ships depart")
        self.assertLess(tail_db, engines_db - 30.0, "silence tail drops far below the engines")

    def test_both_interlude_and_chapter_ten_play_veyr_wind(self):
        scenes = {scene["id"]: scene for scene in CAMPAIGN["scenes"]}
        p_veyr_record = next(task for task in scenes["p_veyr"]["tasks"] if task["id"] == "p_veyr.record")
        self.assertIn("effect.veyr_wind", p_veyr_record["sounds"])
        self.assertEqual(CAMPAIGN["lines"]["p_veyr.record.01"].get("cue"), "veyr_wind")

        c10_third = next(task for task in scenes["c10_live"]["tasks"] if task["id"] == "c10_live.third")
        cue_sounds = [cue.get("sound") for cue in c10_third["puzzle"]["cues"]]
        self.assertIn("effect.veyr_wind", cue_sounds)


if __name__ == "__main__":
    unittest.main()
