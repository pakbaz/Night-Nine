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


if __name__ == '__main__':
    unittest.main()
