# Art library

This directory holds the concept art, cover artwork and editable painted masters. Godot loads the optimized runtime copies under `game/assets/illustrated/`.

| Directory | Contents |
| --- | --- |
| `night-nine.jpg` | Web and README cover image |
| `cover/` | Master cover artwork (`night-nine.png`) and direction |
| `concepts/characters/` | Character concept artwork and modeling studies |
| `concepts/gallery/` | Story illustrations of characters and places, made with Nano Banana 3, with their prompts (`prompts/`) and generation records (`*.png.json`). The game does not load them |
| `environments/` | Location paintings (`bellwether-bay/`, `sentinel-point/`, `veyr/`, `campaign/`), foregrounds and story layers |
| `characters/` | Portrait masters, references, animation sheets and facial landmarks |
| `cinematics/campaign/` | Chapter-film artwork, moving subjects, shot directions, story stills and scene bridges (see `cinematics/campaign/stills/README.md`) |
| `props/` | Prop artwork (`veyr-recorder/`) |
| `illustrated-prologue.json` | Prologue artwork inventory |

Production audio masters, soundtrack measurements and ElevenLabs voice records live under `game/assets/audio/sources/` (ignored by Godot via `.gdignore` so they are never bundled into exports).

The Play Chapters pictures in `game/assets/illustrated/chapters/` have no masters of their own: `tools/build-chapter-art.gd` cuts them from the runtime painting of each chapter's first location. Run it again after repainting one of those locations.
