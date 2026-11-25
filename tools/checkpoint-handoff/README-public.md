# Night Nine

<img src="game/icon.svg" width="96" height="96" alt="Night Nine N9 logo">

![Night Nine illustrated cover](art/night-nine.jpg)

A painted point-and-click mystery set in Bellwether. Steve Mercer hears the same greeting twice, with the same breath and hesitation. He sets out to learn how two mornings could sound exactly alike.

## Play

Play in a desktop browser with WebGL 2. There is no installer. To edit or test the source, open `game/project.godot` in Godot 4.7.2, wait for import, then press F5.

Select **New game**. Click an object to investigate or a person to talk. Press **I** for the keyboard-accessible list of objects and people. In rooms with a walkable floor, click a spot or use WASD to move. Open the notebook to review evidence, case theories and the transcript. After initial setup, you can play the full story offline.

At a case board, read the case notes, choose an evidence piece, then choose its destination. You can also drag pieces or use Tab and Enter. Swap two pieces by choosing their occupied positions in turn. Your placements and confirmed stages are saved as you work. Use **Hint** for another clue.

We estimate **3.5 to 5 hours for a first playthrough**. We budgeted 2 to 2½ minutes for each of the 84 stages across 32 case boards, or 168 to 210 minutes. We allowed another 42 to 90 minutes for conversations, movement, other puzzles and films. We have yet to measure first-time players.

Resources are cached for repeat visits and offline play after the first complete load. Updates can require another download. Saves use IndexedDB on the same browser and site address; they do not sync between devices. **Menu → Browser storage** can request persistent storage and export/import checksummed save backups. Browsers can deny persistent storage, and clearing site data still removes saves and cached files. [Build or host the browser edition](PUBLISHING.md)

In the soundtrack edition, you can hear the title music and a background piece and theme for each chapter, interlude, the prologue and the epilogue. You can find the original MP3s in `game/assets/audio/music/` and edit their cues in `game/content/music.json`.

## Chapter checkpoints

To play the prologue or one of ten cumulative chapters with this edition’s puzzles, films and music, choose a `chapters-@@VERSION@@/*` tag. For example, run `git worktree add --detach ../Night-Nine-chapter-04 chapters-@@VERSION@@/chapter-04` and open `game/project.godot` in that directory. You can still find the original development editions at `checkpoint/*`. Each checkpoint has a separate default save directory. Play Interlude 1 after Chapter 3 and Interlude 2 after Chapter 6. Play through Chapter 10 for the epilogue and the post-credits scene. You can find subsequent complete editions at the version tags. [Chapter goals](MILESTONES.md)

## Build and test

Install Godot's 4.7.2 standard editor and matching single-threaded Web export template. The only production export is **Web**. From a clean checkout on macOS or Linux you can run the portable checkpoint test as follows.

```sh
godot --headless --path game --import
NIGHT_NINE_SAVE_DIR="$(mktemp -d)" godot --headless --path game --audio-driver Dummy --script res://qa/checkpoint.gd
```

The test opens the normal campaign, follows each room through its departure, completes the available story, reloads a completed save and opens the notebook.

In the complete release, run `godot --headless --path game --script res://qa/test_physical_navigation.gd` to check obstacle and door geometry. For a visual check of walking poses and conversations, choose empty directories for `NIGHT_NINE_SAVE_DIR` and `NIGHT_NINE_QA_DIR`, then run `godot --path game --script res://qa/test_social_staging.gd`. You can inspect the captured frames in your QA directory.

In the soundtrack edition, you can use the same isolated save and QA directories with `godot --headless --path game --script res://qa/test_campaign_music.gd` to check the score against the campaign.

## Official credits

| Credit | Contributor |
| --- | --- |
| Original story (written 25 years ago): | S3PehR |
| Built using | Godot Game Engine |
| Original Writing, Creative Decisions and Music Composition: | Sepehr Pakbaz |
| Script Writing, Narration and Game Programming: | Claude Opus 5.5, Gemini 4 Neon, GitHub Copilot Fusion |
| Artworks, Characters: | GPT Image 2.6 |
| Music Generation: | Google Lyria 3.5 |
| Voices: | ElevenLabs 4 |
| Code Deployment, Testing and hosting: | GitHub |
| Game hosting | Cloudflare Pages |

The credit sequence has four pages: story/engine/composition (S3PehR, Godot Game Engine, Sepehr Pakbaz), script/narration/programming (Claude Opus 5.5, Gemini 4 Neon, GitHub Copilot Fusion), media generation (GPT Image 2.6, Google Lyria 3.5, ElevenLabs 4), and hosting (GitHub, Cloudflare Pages).

## Publication

You can play the official release for free. The Night Nine contributors license original game code under GNU AGPL version 3 only (`AGPL-3.0-only`), and original story, artwork, music, audio and book content under Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (`CC-BY-NC-SA-4.0`). Everyone may download, clone, share and adapt under the same open licenses; private closed forks and commercial sales are not permitted without permission. [Code license (AGPLv3)](LICENSE) · [Media license (CC BY-NC-SA 4.0)](LICENSE-MEDIA) · [Media terms](MEDIA.md) · [Third-party notices](game/LICENSES.txt)

When publishing downloads, provide the matching complete corresponding source alongside the binaries. See [the checkpoint build guide](PUBLISHING.md) for local preview instructions and the current hosting path.
