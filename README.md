# Night Nine

<img src="game/icon.svg" width="96" height="96" alt="Night Nine N9 logo">

![Night Nine illustrated cover](art/night-nine.jpg)

A painted point-and-click mystery set in Bellwether. Steve Mercer hears the same greeting twice, with the same breath and hesitation. He sets out to learn how two mornings could sound exactly alike.

## Play

**[Play Night Nine 1.1](https://night9.pages.dev)**. The release includes the approved character voices, storybook narration and revised scene artwork. Stable `v1.*.*` tags publish the production site; pushes to `main` update the separate [review build](https://review.night9.pages.dev).

Cloudflare Pages is the only game host. GitHub hosts the source and runs the build/deployment workflow; GitHub Pages is retired.

Play in a desktop or phone browser with WebGL 2. There is no installer. The small button in the top-right corner switches to full screen; press Esc to leave it. Safari on iPhone cannot show a web game full screen, so the button there explains the alternative: tap **Share**, then **Add to Home Screen**, and open Night Nine from its N9 icon. Android can also install it with **Install app**. The installed game opens full screen in landscape. On iPhone, the Home Screen app keeps its own saves, separate from Safari; use **Menu → Browser storage** to move a backup. To edit or test the source, open `game/project.godot` in Godot 4.7.2, wait for import, then press F5.

Select **New game**. **Play Chapters** unlocks each chapter when you reach it, and replays do not replace the **Continue** position or your current autosave. Click a marked object to investigate. Hover over a person in the scene to see who you can talk to, then click their figure for optional small talk. Or press **I** for **Objects**, use **Tab** to reach an object, person, or remote contact, and press **Enter**. In rooms with a walkable floor, click a spot or use WASD to move. Open the notebook to review evidence, case theories and the transcript. After initial setup, you can play the full story offline.

Many leads are hands-on. Mark a sound on a strip, turn pieces of pipe or cable until the line connects, run two tests and compare the meters, turn clocks to the right time, or sing a phrase back. Tap or click the controls, or use **Tab** and **Enter**. A wrong try tells you what to look at next, and **Reset** starts that puzzle again.

At a case board, read the case notes, pick a card, then pick the question or place where it belongs. You can also drag cards or use Tab and Enter. Press **Check**: right cards turn green and stay, and wrong ones are marked so you can move them. Settings puzzles mark each row the same way. Your controls, placements and confirmed steps are saved as you work. Use **Hint** for another clue.

The recorder, receiver and case boards return throughout the story. Compare voices on tape, follow a trail of documents and tune in a live reply. In the sleeping gallery you can audition family recordings; at KBWR you work the broadcast fader and wait for each return lamp before sending the next cue. Sound captions and visual clues support play without audio. Small talk is optional. We have yet to measure first-time players, so we do not give a playing-time estimate.

Resources are cached for repeat visits and offline play after the first complete load. Updates can require another download. Saves use IndexedDB on the same browser and site address; they do not sync between devices. **Menu → Browser storage** can request persistent storage and export/import checksummed save backups. Browsers can deny persistent storage, and clearing site data still removes saves and cached files. [Build or host the browser edition](PUBLISHING.md)

In the soundtrack edition, you can hear the title music and a background piece and theme for each chapter, interlude, the prologue and the epilogue. You can find the original MP3s in `game/assets/audio/music/` and edit their cues in `game/content/music.json`.

## Chapter checkpoints

To play the prologue or one of ten cumulative chapters with this edition’s puzzles, films and music, choose a `chapters-0.9.2/*` tag. For example, run `git worktree add --detach ../Night-Nine-chapter-04 chapters-0.9.2/chapter-04` and open `game/project.godot` in that directory. You can still find the original development editions at `checkpoint/*`. Each checkpoint has a separate default save directory. Play Interlude 1 after Chapter 3 and Interlude 2 after Chapter 6. Play through Chapter 10 for the epilogue and the post-credits scene. You can find subsequent complete editions at the version tags. [Chapter goals](MILESTONES.md)

## Build and test

The source includes editable artwork and concept sheets in `art/`, production tools in `tools/`, and all game assets in `game/assets/` (with non-runtime audio masters kept under `game/assets/audio/sources/`, ignored by Godot). Temporary exports, engine caches, credentials and provider response dumps are excluded. [Art library](art/README.md)

For the complete native development suite, set `GODOT_BIN` to Godot 4.7.2 and run `bash tools/test-campaign.sh --render`. Use `NIGHT_NINE_QA_AUDIO_DRIVER=Dummy` when physical sound output is unavailable. The fixed version tags and chapter tags retain their original release contents.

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
| Original Story, Creative Decisions and Music: | Sepehr Pakbaz |
| Built Using: | Godot Game Engine |
| Built Entire Game With AI: | GitHub Copilot |
| Models: | GitHub Copilot Fusion, Claude Opus 5.5, Gemini 4 Neon |
| Artworks, Characters: | GPT Image 2.6 |
| Music Generation: | Google Lyria 3.5 |
| Voices: | ElevenLabs 4 |
| Code Deployment, Testing and hosting: | GitHub |
| Game hosting: | Cloudflare Pages |

The credit sequence has four pages: story and engine (Sepehr Pakbaz, Godot Game Engine), AI and models (GitHub Copilot; GitHub Copilot Fusion, Claude Opus 5.5, Gemini 4 Neon), media generation (GPT Image 2.6, Google Lyria 3.5, ElevenLabs 4), and hosting (GitHub, Cloudflare Pages).

## Publication

You can play the official release for free. The Night Nine contributors license original game code under GNU AGPL version 3 only (`AGPL-3.0-only`), and original story, artwork, music, audio and book content under Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (`CC-BY-NC-SA-4.0`). Everyone may download, clone, share and adapt under the same open licenses; private closed forks and commercial sales are not permitted without permission. [Code license (AGPLv3)](LICENSE) · [Media license (CC BY-NC-SA 4.0)](LICENSE-MEDIA) · [Media terms](MEDIA.md) · [Third-party notices](game/LICENSES.txt)

When publishing downloads, provide the matching complete corresponding source alongside the binaries. See [the Cloudflare publishing guide](PUBLISHING.md) for the build and deployment steps.

The review site remains a public preview separate from the versioned release. Historical recordings remain preserved. [Illustrated novel PDF](docs/Night-Nine.pdf) · [The full story (spoilers)](docs/story/README.md) · [All documentation](docs/README.md)
