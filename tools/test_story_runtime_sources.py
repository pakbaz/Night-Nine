#!/usr/bin/env python3
import json
from pathlib import Path
import tempfile
import unittest

import script_v2

CAST = Path(__file__).resolve().parents[1] / 'game/assets/illustrated/cast'


class StoryRuntimeSourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        base = json.loads((script_v2.BASE_DIR / 'campaign.json').read_text())
        cls.content = script_v2.Merge(base, script_v2.load_edits()).run()
        cls.staging = json.loads((script_v2.BASE_DIR / 'illustrated-campaign.json').read_text())
        cls.storybooks = json.loads((script_v2.BASE_DIR / 'storybook.json').read_text())['books']
        cls.books = script_v2.storybook_lines(
            json.loads((script_v2.BASE_DIR / 'storybook.json').read_text()), script_v2.load_edits())

    def test_whistle_direction_is_a_runtime_cue_in_source(self):
        lines = self.content['lines']
        self.assertEqual(lines['c1_pier.whistle.02'].get('cue'), 'nora_whistle_flat')
        self.assertEqual(lines['c1_pier.whistle.03'].get('cue'), 'steve_whistle')

    def test_every_wrong_row_can_explain_its_own_evidence(self):
        for scene in self.content['scenes']:
            for task in scene['tasks']:
                if task['type'] != 'rows':
                    continue
                for row, answer in zip(task['puzzle']['rows'], task['puzzle']['solution']):
                    for index, option in enumerate(row['options']):
                        if index == answer:
                            continue
                        with self.subTest(task=task['id'], row=row['label'], choice=option):
                            feedback = row.get('feedback', '')
                            if isinstance(feedback, dict):
                                feedback = feedback.get(str(index), '')
                            elif isinstance(feedback, list):
                                feedback = feedback[index]
                            self.assertTrue(feedback.strip())

    def test_remote_wen_is_not_painted_into_c10_town(self):
        scene = next(scene for scene in self.content['scenes'] if scene['id'] == 'c10_town')
        line_ids = scene['context'] + scene['intro'] + scene['recap'] + scene['outro']
        for task in scene['tasks']:
            line_ids += task.get('lead', []) + task.get('lines', [])
        for topic in scene.get('talk', []):
            line_ids += topic.get('lines', [])
        wen = [self.content['lines'][line_id] for line_id in line_ids
               if self.content['lines'][line_id]['speaker'] == 'wen']
        self.assertTrue(wen)
        self.assertTrue(all(line.get('delivery') == 'radio' for line in wen))
        filtered = script_v2.filter_illustrated_campaign(
            self.staging, self.content, script_v2.load_edits()['global'].get('scene_appearances'))
        self.assertNotIn('wen', filtered['c10_town']['company'])

    def test_live_exit_waits_for_stephens_last_alibi_line(self):
        self.assertEqual(self.staging['c6_iris']['leave_after']['stephen'], 'c6_iris.alibi.02')

    def test_nora_stands_only_when_she_can_move(self):
        gallery = self.staging['c9_gallery']
        self.assertEqual(gallery['reveal_after']['nora'], 'c9_gallery.link.02')
        held = next(layer for layer in gallery['layers'] if 'nora-held' in layer['file'])
        self.assertEqual(held['until'], 'c9_gallery.link.02')

    def test_authored_appearances_are_standing_portraits_the_room_can_place(self):
        appearances = {name for scene in self.staging.values() if isinstance(scene, dict)
                       for name in scene.get('appearances', {}).values()}
        self.assertTrue(appearances)
        for name in sorted(appearances):
            with self.subTest(appearance=name):
                manifest = json.loads((CAST / name / 'sprite.json').read_text())
                self.assertTrue((CAST / name / manifest['base']).is_file())
                width, height = manifest['size']
                foot_x, foot_y = manifest['foot_anchor']
                self.assertTrue(0 < foot_x < width and 0 < foot_y <= height)
                self.assertEqual(len(manifest.get('eye_centers', [])), 2)

    def test_detail_shots_reference_current_live_lines(self):
        for scene_id, scene in self.staging.items():
            for line_id in scene.get('detail_shots', {}):
                self.assertIn(line_id, self.content['lines'], f'{scene_id}: {line_id}')
                self.assertEqual(self.content['lines'][line_id].get('delivery', 'live'), 'live', line_id)
        self.assertIn('c1_pier.in.01', self.staging['c1_pier']['detail_shots'])
        self.assertNotIn('c1_pier.whistle.01', self.staging['c1_pier']['detail_shots'])

    def test_aftermath_caption_times_are_unique_and_leave_room_for_narration(self):
        lines = [line for panel in self.storybooks['aftermath']['panels'] for line in panel['lines']]
        bars = [float(line['bar']) for line in lines]
        self.assertEqual(len(bars), len(set(bars)))
        seconds_per_bar = 3.2
        for current, following in zip(lines, lines[1:]):
            available = (float(following['bar']) - float(current['bar'])) * seconds_per_bar
            self.assertGreaterEqual(available, float(current.get('seconds', 0.0)) + .1,
                                    f"{current['text']} overlaps {following['text']}")

    def written_story(self, folder):
        script_v2.write_story(self.content, self.books, folder)
        return script_v2.story_files(self.content)

    def test_story_docs_hold_every_line_and_caption_in_play_order(self):
        lines = self.content['lines']

        def shown(line_id):
            return lines[line_id].get('display_text') or lines[line_id]['text']

        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder)
            files = self.written_story(out)
            index = (out / 'README.md').read_text()
            for name in files.values():
                self.assertIn(f'({name})', index)
            for scene in self.content['scenes']:
                text = (out / files[scene['chapter']]).read_text()
                position = text.index(f"\n## {scene['title']}\n")
                spoken = scene['context'] + scene['intro']
                for task in scene['tasks']:
                    spoken += task.get('optional_playback', {}).get('lines', [])
                    spoken += task.get('lead', []) + task['lines'] + ([task['finding']] if task.get('finding') else [])
                spoken += scene['recap'] + scene['outro']
                for line_id in spoken:
                    with self.subTest(line=line_id):
                        found = text.find(shown(line_id), position)
                        self.assertGreaterEqual(found, 0)
                        position = found
                for topic in scene.get('talk', []):
                    for line_id in topic['lines']:
                        with self.subTest(line=line_id):
                            self.assertIn(shown(line_id), text)
            for name, book in self.books.items():
                scene = next(scene for scene in self.content['scenes'] if scene['id'] == book['before'])
                text = (out / files[scene['chapter']]).read_text()
                for panel in book['panels']:
                    for caption in panel['lines']:
                        with self.subTest(book=name, caption=caption):
                            self.assertIn(caption, text)

    def test_committed_story_docs_match_the_applied_script(self):
        committed = script_v2.ROOT / 'docs/story'
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder)
            self.written_story(out)
            self.assertEqual(sorted(path.name for path in out.iterdir()),
                             sorted(path.name for path in committed.glob('*.md')))
            for path in out.iterdir():
                self.assertEqual(path.read_text(), (committed / path.name).read_text(),
                                 f'Run python3 tools/script_v2.py --apply to refresh docs/story/{path.name}')

    def test_round2_story_and_dialogue_consistency(self):
        lines = self.content['lines']
        scenes = {scene['id']: scene for scene in self.content['scenes']}
        tasks = {task['id']: task for scene in self.content['scenes'] for task in scene['tasks']}
        talk = {topic['id']: topic for scene in self.content['scenes'] for topic in scene.get('talk', [])}

        # R1: Lyle and Dale hold the aisle now; no "newly awake" before anyone else wakes.
        self.assertNotIn('newly awake', lines['c9_wake.ctx.02']['text'].lower())
        self.assertIn('are keeping', lines['c9_wake.in.01']['text'].lower())
        self.assertIn('are holding', lines['c9_wake.talk.nora.1.01']['text'].lower())

        # R2: Slot B works from the watched bed because every Gallery terminal shares the intercom.
        self.assertIn('shares the same intercom', lines['i2_nora.out.10']['text'].lower())
        self.assertIn('Gallery intercom', tasks['i2_nora.message']['options'][1])

        # R3: Stephen leaves the KBWR booth before appearing on the pier.
        self.assertIn('ran out the door', lines['c10_live.out.07']['text'].lower())

        # R4: Chapter 7 clock moves forward from 11:54 to 11:55.
        self.assertIn('eleven fifty-five', lines['c7_swap.ctx.03']['text'].lower())
        self.assertIn('11:54', scenes['c7_swap']['when'])

        # R5 & R6: Puzzle feedback matches the story rules.
        self.assertNotIn('only Orchard has its radio on', tasks['c10_live.first']['puzzle']['cues'][0]['wrong'])
        self.assertNotIn('Dad cut', tasks['c1_flat.compare']['puzzle']['rows'][0]['feedback'])

        # R7: Epilogue Iris aligns with choosing her own face.
        self.assertIn('let me choose a face', lines['epilogue.in.02']['text'].lower())

        # R8, R9, R10, R21: Story movement and timing consistency.
        self.assertNotIn('followed you up the path', lines['c5_station.out.09']['text'].lower())
        self.assertNotIn('before we left', lines['c8_rig.talk.iris.1.01']['text'].lower())
        self.assertIn('Wednesday night', lines['c9_gallery.talk.calder.3.02']['text'])
        self.assertIn('In the confusion', lines['c7_swap.out.06']['text'])

        # R11: Small-talk topics wait for their reveal and close when obsolete.
        self.assertEqual(talk['c7_swap.talk.stephen.1']['after'], 'c7_swap.map.lead.01')
        self.assertEqual(talk['c3_house.talk.calder.4']['after'], 'c3_house.out.01')
        self.assertEqual(talk['c1_pier.talk.lyle_copy.1']['after'], 'c1_pier.door.01')
        self.assertEqual(talk['c1_pier.talk.iris.3'].get('until'), 'c1_pier.whistle')
        for tid in ('c4_safe.talk.rook_copy.1', 'c4_safe.talk.rook_copy.2', 'c4_safe.talk.calder.3'):
            self.assertEqual(talk[tid].get('until'), 'c4_safe.match', tid)
        for tid in ('c3_house.talk.carmen.1', 'c3_house.talk.carmen.2', 'c3_house.talk.carmen.3'):
            self.assertEqual(talk[tid].get('until'), 'c3_house.crossword', tid)
        for tid in ('c3_house.talk.pell.1', 'c3_house.talk.pell.2'):
            self.assertEqual(talk[tid]['after'], 'c3_house.mail.lead.01', tid)
        self.assertEqual(talk['c7_gate.talk.stephen.2']['after'], 'c7_gate.badge')
        self.assertEqual(talk['c9_gallery.talk.calder.1']['after'], 'c9_gallery.antenna.lead.02')
        self.assertEqual(talk['epilogue.talk.gus.1']['after'], 'epilogue.neighbors')

        # R12, R13, R14, R15, R17a, R18a, R19, R20: On-screen text, staging, and style.
        notebook_gd = (script_v2.ROOT / 'game/ui/hypothesis_notebook.gd').read_text()
        self.assertIn('On the pier, Agnes caught me', notebook_gd)
        self.assertNotIn('At the booth, Agnes', notebook_gd)
        self.assertNotIn('share one console', tasks['c10_town.console']['background'])
        self.assertNotIn('IRIS', tasks['c6_iris.takes']['puzzle']['workbench_title'])
        self.assertIn('c10_report.out.03', self.staging['c10_report']['cutaway']['lines'])
        shown_talk03 = lines['c9_gallery.talk.03'].get('display_text') or lines['c9_gallery.talk.03']['text']
        self.assertNotIn('—', shown_talk03)
        self.assertEqual(scenes['c9_wake']['place'], 'The Gallery, deeper rows')
        self.assertEqual(scenes['epilogue']['place'], 'Bellwether, the next morning')
        self.assertNotIn('thumbprint', tasks['c1_escape.power']['puzzle']['rows'][0]['feedback'])
        self.assertIn('ready light', tasks['c1_escape.power']['puzzle']['rows'][1]['feedback'])
        self.assertIn('recorder', tasks['c1_flat.control']['background'])

    def test_assets_consolidated_and_unused_media_removed(self):
        root = script_v2.ROOT
        self.assertFalse((root / 'assets').exists(), 'Top-level assets/ folder must be removed')
        self.assertFalse((root / 'audio').exists(), 'Top-level audio/ folder must be consolidated into game/assets/audio/sources/')
        self.assertTrue((root / 'art/concepts/characters').is_dir(), 'Concept art belongs under art/concepts/')
        self.assertTrue((root / 'art/environments/veyr/veyr-sunset.png').is_file())
        self.assertTrue((root / 'art/night-nine.jpg').is_file())
        self.assertFalse((root / 'art/cover/night-nine.jpg').exists(), 'Do not keep a duplicate cover JPG')
        sources = root / 'game/assets/audio/sources'
        self.assertTrue((sources / '.gdignore').is_file(), 'Godot must ignore game/assets/audio/sources/')
        self.assertTrue((sources / 'elevenlabs-v4-script-v2/approved-overlay.json').is_file())
        self.assertTrue((sources / 'elevenlabs-v4-additions/approved-additions.json').is_file())
        self.assertEqual(list(sources.glob('lipsync-*')), [], 'Retired lip-sync folders must be deleted')
        self.assertFalse((root / 'game/content/lipsync-manifest.json').exists())
        self.assertFalse((root / 'tools/script_v2/base/lipsync-manifest.json').exists())
        self.assertFalse((root / 'tools/generate-lipsync.py').exists())
        self.assertFalse((root / 'game/assets/audio/ambience').exists(), 'Legacy synthetic ambience WAVs are unused')
        self.assertEqual(list((root / 'game/assets/audio/voices').glob('*.wav')), [],
                         'Legacy pre-ElevenLabs fallback WAVs must be deleted')
        # Cast face atlases keep only blink frames; no unused mouth sprites or lip-sync cue maps.
        import hashlib
        for sprite_json in sorted(CAST.glob('*/sprite.json')):
            data = json.loads(sprite_json.read_text())
            frames = data.get('frames', {})
            self.assertFalse(any(k.startswith('mouth_') for k in frames), f'Unused mouth frame in {sprite_json}')
            self.assertNotIn('cue_frames', data, f'Unused cue_frames in {sprite_json}')
            self.assertNotIn('mouth_center', data, f'Unused mouth_center in {sprite_json}')
            if 'atlas' in data:
                self.assertEqual(set(frames), {'blink_half', 'blink_closed'}, f'Unexpected frames in {sprite_json}')
                atlas_path = sprite_json.parent / data['atlas']
                self.assertTrue(atlas_path.is_file())
                if 'sha256' in data and data['atlas'] in data['sha256']:
                    self.assertEqual(hashlib.sha256(atlas_path.read_bytes()).hexdigest(), data['sha256'][data['atlas']])


if __name__ == '__main__':
    unittest.main()
