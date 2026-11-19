# Publish the checkpoint history

From this local handoff, run `git tag --list 'chapters-@@VERSION@@/*'` to see all eleven chapters of the current edition. Inspect one with `git show --stat chapters-@@VERSION@@/chapter-03`. Use `git log --all --oneline --decorate --graph` to see the release and chapter branches together. You can still check out any original `checkpoint/*` tag.

The official release is free. The Night Nine contributors license original game code under GNU AGPL version 3 only (`AGPL-3.0-only`), and original story, artwork, audio and book content under Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (`CC-BY-NC-SA-4.0`). When you share a build or derivative, keep all copyright, license and third-party notices open under the same licenses and provide the matching corresponding source at no extra charge; commercial use is not permitted without permission. [Code license (AGPLv3)](LICENSE) · [Media license (CC BY-NC-SA 4.0)](LICENSE-MEDIA) · [Media terms](MEDIA.md) · [Third-party notices](game/LICENSES.txt)

For v@@VERSION@@, publish `NightNine-@@VERSION@@-source.zip` beside `NightNine-@@VERSION@@-Windows-x64.zip` and `NightNine-@@VERSION@@-macOS.zip`. Attach `NightNine-@@VERSION@@-chapters.bundle` for readers who want an offline copy of the Git history. Readers can use `git clone NightNine-@@VERSION@@-chapters.bundle Night-Nine` to open it. Keep each older source archive beside its corresponding desktop downloads.

## Browser play

After pushing the complete release to GitHub, create a GitHub Release for the tag `v@@VERSION@@`. Attach the desktop downloads and `NightNine-@@VERSION@@-source.zip` under that exact filename. Players can then choose **Full source and art masters** on the Pages site or open **Releases → v@@VERSION@@** on the project page. That archive includes the editable painting, animation and audio masters. Players can download the smaller playable Godot checkout separately from the Pages site.

Select **Settings → Pages → Build and deployment → GitHub Actions**. Open **Actions → Publish Night Nine to GitHub Pages → Run workflow**, select the release tag or matching release branch and confirm. You can follow the deployment link from that run. Publishing requires someone with repository write access to start the workflow.

For local browser play, install Godot 4.7.2 with matching Web export templates, then run the following from the complete public repository. Place `NightNine-@@VERSION@@-source.zip` in `builds/` for visitors who want the editable masters. Open `http://localhost:8000/web/`. The build uses the current Git commit and includes the corresponding playable checkout for download. Use a new output folder when rebuilding. You may supply the official Web release template directly with `--template /path/to/web_nothreads_release.zip`, or set a different masters download with `--source-url URL`.

```sh
python3 tools/build-pages.py --output builds/web
python3 -m http.server 8000 --bind 127.0.0.1 --directory builds
```

To prepare a portable copy for your release page, add `--archive builds/NightNine-@@VERSION@@-Web.zip` to the build command. Players can unpack that file and follow its local server instructions.

If you cloned the portable bundle, first run `git branch editions/@@VERSION@@-chapters chapters-@@VERSION@@/chapter-10` when `git branch --list editions/@@VERSION@@-chapters` shows no local edition branch. To publish both branches and their annotated tags, create an empty GitHub repository, substitute its SSH URL below, and run these commands from this repository.

```sh
git remote add origin git@github.com:OWNER/REPOSITORY.git
git push --atomic --follow-tags -u origin main editions/@@VERSION@@-chapters
```

If you already configured a remote, inspect it with `git remote -v` and use its verified name. For GitHub issue milestones, use Issues → Milestones and the titles and criteria in [MILESTONES.md](MILESTONES.md). You can also preview those entries locally with `python3 tools/create-github-milestones.py --repo OWNER/REPOSITORY`. To create missing entries in that repository, authenticate the GitHub CLI and rerun the command with `--apply`. You can rerun it after an interruption. The script skips existing open and closed milestones with matching titles.
