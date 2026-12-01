# Night Nine documentation

Start here. Files marked *generated* are written by `python3 tools/script_v2.py --apply`. Do not edit them by hand.

## The story

- [Night Nine (Illustrated Novel PDF)](Night-Nine.pdf): the full illustrated fiction edition, version 1.0.0 (207 pages, 70 illustrations, concept art gallery), built with `tools/build-novel-pdf.py` from `tools/novel/chapters/`. Includes the revised Gallery, Choir and Saren artwork.
- [The full story](story/README.md) (*generated*, spoilers): every storybook caption, every line and every optional conversation, one file per chapter.
- [Campaign walkthrough](campaign-walkthrough.md) (*generated*, spoilers): the answer to every lead.

## Script and voices

- [Script v2 tool](script-v2/README.md): how the script is edited, checked and applied to the game. Read this before changing any line.
- [Content schema](script-v2/content-schema.md): the shape of the game content files.
- [Script changes](script-v2/changes.md): what changed in each revision, and why.
- [Production script](script-v2/script.md) (*generated*): the script with line IDs, puzzles and revision notes. Also generated: `script.json`, `recording-list.csv` and `report.md`.
- [Voice casting](voice-casting.md): who voices each part. The tools read the cast from `voice-casting-2026-11-20.json`, so do not rename that file.
- [ElevenLabs v4 pipeline](elevenlabs-v4-pipeline.md): how lines are recorded, checked and staged.

## Building, publishing and media

- [README](../README.md): what the game is, how to play it, and how to build and test it.
- [Publishing](../PUBLISHING.md): building the web edition and deploying it to Cloudflare Pages.
- [Media terms](../MEDIA.md), [code license (AGPL-3.0-only)](../LICENSE) and [media license (CC BY-NC-SA 4.0)](../LICENSE-MEDIA).
- [Chapter goals](../MILESTONES.md).
- [Toolchain checksums](toolchain-provenance.json): the Godot 4.7.2 downloads.

## Art and audio

- [Art library](../art/README.md): concepts, cover art and editable painted masters under `art/`.
- [Soundtrack](../game/assets/audio/sources/soundtrack/README.md): the music, where each recording plays and how it is synced.
- [Story stills](../art/cinematics/campaign/stills/README.md): how stills and story layers are painted and fitted to the rooms.

## Folders

| Folder | What it holds |
| --- | --- |
| `art/` | Concepts, cover art and editable painted masters. The game does not load these directly. |
| `game/` | The Godot project and runtime assets under `game/assets/` (production audio sources live in `game/assets/audio/sources/`, ignored by Godot). |
| `tools/` | Build, content, voice and test tools. `tools/test-campaign.sh` runs the game tests. |
| `site/` | The landing page and loader for the web edition. |
| `docs/` | This documentation. |
| `.github/` | The workflow that tests every push to `main` and deploys it. |

Local only, never committed: `.tools/` (Godot, the Whisper model and other tool installs), `builds/` and `tmp/` (build and test output, recreated as needed) and `private/` (original story sources and account records).
