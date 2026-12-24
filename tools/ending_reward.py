"""Apply the same scene entrances and ending cues in both content generators."""
import copy

# Zero-based bars. Keep the opening of each storybook intact. These entrances
# apply when entering a room on a new recording or loading straight into it.
SCENE_BARS = {
    'c1_dinner': 7,  # Revisit the morning motif as the family gathers.
    'i1_archive': 10,
    'p_veyr': 1, 'p_meeting': 1,  # The two memories share a downbeat.
    'c5_station': 1,
    'c7_swap': 2,
    'c8_rig': 10,
    'c9_gallery': 1, 'c9_wake': 1,
    'c9_choir': 1,
    'c10_town': 1,
    'epilogue': 8,
    'one_year': 7,  # One bar before the full Chapter 1 arrangement.
}


def apply_music(music):
    chapters = music['chapters']
    extras = music.setdefault('extras', {})
    if 'ending_reward' not in extras:
        extras['ending_reward'] = copy.deepcopy(chapters['Epilogue']['bgm'])
    music['credits'] = {
        'file': 'res://assets/audio/music/credits-mysterious.mp3',
        'lufs': -16.87,
        'entry_seconds': 0.0,
        'loop': False,
    }
    chapters['Epilogue']['bgm'] = copy.deepcopy(extras['ending_reward'])
    for scene, chapter in (('epilogue', 'Epilogue'), ('one_year', 'Chapter 1')):
        replacement = copy.deepcopy(chapters[chapter]['bgm'])
        replacement.update(role='bgm')
        music['scene_music'][scene] = replacement
    for scene, bar in SCENE_BARS.items():
        cue = music['scene_music'].get(scene)
        if cue:
            cue['entry_seconds'] = round(cue['beat'] + bar * 240 / cue['bpm'], 3)
