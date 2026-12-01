#!/usr/bin/env python3
"""Build an offline-capable Pages game and compact source from one Git commit."""
import argparse
import hashlib
import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile


SOURCE_PATHS = ("game", ":(exclude)game/assets/audio/sources", "art/night-nine.jpg", "site", "tools/build-pages.py",
                "tools/split-site.py", "tools/check-site.py",
                "README.md", "PUBLISHING.md", "LICENSE", "LICENSE-MEDIA", "MEDIA.md")


def run(*args, **kwargs):
    subprocess.run([str(arg) for arg in args], check=True, **kwargs)


def prepare_offline_cache(site):
    worker = site / "play.service.worker.js"
    text = worker.read_text()
    text, count = re.subn(r"const CACHE_PREFIX = [^\n]+;",
                         "const CACHE_PREFIX = 'night-nine:' + self.registration.scope + ':';", text)
    if count != 1 or "const FULL_CACHE = " not in text:
        raise ValueError("Unexpected Godot service worker; cannot configure the offline cache.")
    chunks = site / "chunks.json"
    loader = site / "night-nine-loader.js"
    if chunks.is_file() and loader.is_file():
        music = site / "loading-screen-music.mp3"
        release = hashlib.sha256(
            chunks.read_bytes() + b"\0" + loader.read_bytes() + b"\0" + music.read_bytes()).hexdigest()[:16]

        def cache_version(match):
            base = re.sub(r"\|nn-[0-9a-f]{16}$", "", match.group(1))
            return f"const CACHE_VERSION = '{base}|nn-{release}';"

        text, version_count = re.subn(
            r"const CACHE_VERSION = '([^']*)';", cache_version, text)
        if version_count != 1:
            raise ValueError("Unexpected Godot service worker cache version.")
    text, cacheable_count = re.subn(
        r"const CACHEABLE_FILES = \[[^\n]*\];", "const CACHEABLE_FILES = [];", text)
    if cacheable_count != 1:
        raise ValueError("Unexpected Godot service worker cacheable-file list.")
    shell_push = (
        "CACHED_FILES.push('./', 'index.html', 'cover.jpg', 'LICENSE.txt', "
        "'LICENSE-MEDIA.txt', 'MEDIA.txt', 'THIRD-PARTY.txt', 'chunks.json', "
        "'night-nine-loader.js', 'loading-screen-music.mp3', 'play.manifest.json', "
        + ", ".join(f"'{name}'" for name in WEB_APP_ICONS) + ");")
    if "CACHED_FILES.push(" in text:
        text, push_count = re.subn(r"CACHED_FILES\.push\([^\n]+\);", shell_push, text)
        if push_count != 1:
            raise ValueError("Unexpected Godot service worker shell-file list.")
    else:
        text = text.replace("const FULL_CACHE = ", shell_push + "\nconst FULL_CACHE = ", 1)
    cache_write = "event.waitUntil(cache.put(event.request, response.clone()));"
    if cache_write not in text:
        text = text.replace("cache.put(event.request, response.clone());", cache_write)
    if "let cacheRequest = event.request;" not in text:
        lookup = "let cached = await cache.match(event.request);"
        if text.count(lookup) != 1 or text.count("return cached;") != 1:
            raise ValueError("Unexpected Godot service worker cached-navigation handler.")
        text = text.replace(lookup,
            "let cacheRequest = event.request;\n"
            "\t\t\t\tif (isNavigate) {\n"
            "\t\t\t\t\tconst navigationUrl = new URL(event.request.url);\n"
            "\t\t\t\t\tif (navigationUrl.pathname === new URL('play', self.registration.scope).pathname) {\n"
            "\t\t\t\t\t\tnavigationUrl.pathname += '.html';\n"
            "\t\t\t\t\t\tcacheRequest = navigationUrl.href;\n"
            "\t\t\t\t\t}\n"
            "\t\t\t\t}\n"
            "\t\t\t\tlet cached = await cache.match(cacheRequest);", 1)
        # Pages follows .html redirects while precaching. Browser navigations
        # use manual redirects and reject those followed-response URL lists.
        text = text.replace("return cached;",
            "return isNavigate && cached.redirected\n"
            "\t\t\t\t\t\t? new Response(cached.body, {\n"
            "\t\t\t\t\t\t\tstatus: cached.status, statusText: cached.statusText, headers: cached.headers,\n"
            "\t\t\t\t\t\t})\n"
            "\t\t\t\t\t\t: cached;", 1)
    # Godot's worker answers from its cache first, and a new worker waits until every tab
    # is closed, so a returning player got the previous release, or a failed load once
    # its parts were gone from the site. Ask the network first and let a new release take
    # over open pages at once; the cache stays the offline copy.
    for original, patched in (
        ("event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));",
         "event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES))"
         ".then(() => self.skipWaiting()));"),
        ("return ('navigationPreload' in self.registration) ? "
         "self.registration.navigationPreload.enable() : Promise.resolve();",
         "return (('navigationPreload' in self.registration) ? "
         "self.registration.navigationPreload.enable() : Promise.resolve())\n"
         "\t\t\t.then(() => self.clients.claim());"),
        ("\t\t\t\t// Try to use cache first\n"
         "\t\t\t\tconst cache = await caches.open(CACHE_NAME);\n",
         "\t\t\t\tconst cache = await caches.open(CACHE_NAME);\n"
         "\t\t\t\ttry {\n"
         "\t\t\t\t\treturn await fetchAndCache(event, cache, isCacheable);\n"
         "\t\t\t\t} catch (e) {\n"
         "\t\t\t\t\t// Offline: answer from the cache below.\n"
         "\t\t\t\t}\n"),
    ):
        if patched not in text:
            if text.count(original) != 1:
                raise ValueError("Unexpected Godot service worker; cannot make updates reach returning players.")
            text = text.replace(original, patched, 1)
    worker.write_text(text)


# Godot 4.7's web sample playback reports positions through a pooled AudioWorklet that it
# holds at zero for a full second after every start, so waveform playheads trailed the
# sound by a second. Its pause also divides by the sample rate, so a resumed voice
# started over. Take the position from the audio clock instead, minus the output latency,
# and pause and resume from that position.
WEB_AUDIO_PATCHES = (
    ("getPlaybackPosition(){return this._playbackPosition}",
     "getPlaybackPosition(){if(!this.isStarted||this.isCanceled){return this._playbackPosition}"
     "if(this.isPaused){return this.offset+this.pauseTime}"
     "const ctx=GodotAudio.ctx;const delay=(ctx.baseLatency||0)+(ctx.outputLatency||0);"
     "return this.offset+(this._resumedFrom||0)"
     "+Math.max(0,ctx.currentTime-this._sourceStartTime-delay)*this.getPitchScale()}"),
    ("restart(){this.isPaused=false;this.pauseTime=0;this._resetSourceStartTime();this._restart()}",
     "restart(){this.isPaused=false;this.pauseTime=0;this._resumedFrom=0;"
     "this._resetSourceStartTime();this._restart()}"),
    ("_pause(){if(!this.isStarted){return}this.isPaused=true;"
     "this.pauseTime=(GodotAudio.ctx.currentTime-this._sourceStartTime)/this.getPlaybackRate();"
     "this._source.stop()}",
     "_pause(){if(!this.isStarted){return}this.pauseTime=this.getPlaybackPosition()-this.offset;"
     "this.isPaused=true;this._source.stop()}"),
    ("_unpause(){this._restart();this.isPaused=false;this.pauseTime=0}",
     "_unpause(){this._resumedFrom=this.pauseTime;this._restart();this._resetSourceStartTime();"
     "this.isPaused=false;this.pauseTime=0}"),
)


def patch_web_audio_position(site):
    library = site / "play.js"
    text = library.read_text()
    for original, patched in WEB_AUDIO_PATCHES:
        if text.count(original) != 1:
            raise ValueError("Unexpected Godot web audio; cannot fix sample playback positions.")
        text = text.replace(original, patched, 1)
    library.write_text(text)


# Godot copies each preloaded file into its in-memory file system with a full copy. For
# the 755 MiB game file that copy pushed phone browsers past their memory limit, so iOS
# Safari stopped the page at 100%. canOwn lets the file system keep the loader's buffer.
PRELOAD_COPY_PATCH = (
    "FS.writeFile(path,new Uint8Array(buffer))}",
    "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})}",
)
ENGINE_START = "const engine = new Engine(GODOT_CONFIG);"


def patch_preload_copy(site):
    library = site / "play.js"
    text = library.read_text()
    original, patched = PRELOAD_COPY_PATCH
    if text.count(original) != 1:
        raise ValueError("Unexpected Godot file system code; cannot remove the game file copy.")
    library.write_text(text.replace(original, patched, 1))


# Phones install the game from this manifest: Add to Home Screen on iPhone, Install
# app on Android. Android needs 192 and 512 px icons and masks "maskable" ones to
# its own shape; iPhone uses the opaque apple-touch icon and paints any transparent
# corner black. tools/render-app-icons.gd draws all of them from game/icon.svg.
WEB_APP_ICONS = {
    "play.192x192.png": "n9-192.png",
    "play.512x512.png": "n9-512.png",
    "play.maskable-192x192.png": "n9-maskable-192.png",
    "play.maskable-512x512.png": "n9-maskable-512.png",
    "play.apple-touch-icon.png": "n9-apple-touch-180.png",
}
# Godot icons that the manifest below replaces.
UNUSED_GODOT_ICONS = ("play.144x144.png", "play.180x180.png")
WEB_APP_MANIFEST = {
    "name": "Night Nine",
    "short_name": "Night Nine",
    "description": "A painted point-and-click mystery set in Bellwether.",
    "lang": "en",
    "start_url": "./play.html",
    "scope": "./",
    "display": "fullscreen",
    "orientation": "landscape",
    "background_color": "#0b2027",
    "theme_color": "#10191b",
    "icons": [
        {"src": "play.192x192.png", "sizes": "192x192", "type": "image/png", "purpose": "any"},
        {"src": "play.512x512.png", "sizes": "512x512", "type": "image/png", "purpose": "any"},
        {"src": "play.maskable-192x192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable"},
        {"src": "play.maskable-512x512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
    ],
}
WEB_APP_MANIFEST_LINK = '<link rel="manifest" href="play.manifest.json">'
# iPhone opens a Home Screen site as an app only with these tags. With a
# black-translucent status bar the game also draws under the status bar.
APPLE_WEB_APP_TAGS = (
    '<meta name="theme-color" content="#10191b">\n'
    '<meta name="mobile-web-app-capable" content="yes">\n'
    '<meta name="apple-mobile-web-app-capable" content="yes">\n'
    '<meta name="apple-mobile-web-app-title" content="Night Nine">\n'
    '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">\n'
)


def install_web_app(site, icons):
    manifest = site / "play.manifest.json"
    if not manifest.is_file():
        raise ValueError("Godot did not export play.manifest.json; enable the Web preset's Progressive Web App option.")
    for published, source in WEB_APP_ICONS.items():
        shutil.copyfile(icons / source, site / published)
    for name in UNUSED_GODOT_ICONS:
        (site / name).unlink(missing_ok=True)
    manifest.write_text(json.dumps(WEB_APP_MANIFEST, indent=2) + "\n", encoding="utf-8")


def add_apple_web_app_tags(page):
    if page.count(WEB_APP_MANIFEST_LINK) != 1:
        raise ValueError("Unexpected Godot HTML shell; cannot add the Home Screen app tags.")
    return page.replace(WEB_APP_MANIFEST_LINK, APPLE_WEB_APP_TAGS + WEB_APP_MANIFEST_LINK, 1)


def inject_chunk_loader(page, release):
    marker = '<script src="play.js"></script>'
    if page.count(marker) != 1 or page.count(ENGINE_START) != 1:
        raise ValueError("Unexpected Godot HTML shell; cannot install the chunk loader.")
    loader = f'<script src="night-nine-loader.js" data-release="{html.escape(release, quote=True)}"></script>'
    page = page.replace(ENGINE_START,
                        "const engine = NightNineChunks.prepareEngine(new Engine(GODOT_CONFIG));", 1)
    return page.replace(marker, loader + '\n\t\t' + marker, 1)


def prune_unapproved_voice_assets(game):
        voice = json.loads((game / "content/voice-manifest.json").read_text())
        narration = json.loads((game / "content/narration.json").read_text())
        if voice.get("enabled", True) or narration.get("enabled", True):
            return
        staging = game / "assets/audio/voices/elevenlabs-v4-script-v2"
        if staging.exists():
            shutil.rmtree(staging)


def build(repo, output, godot, template, source_url, archive_path, source_archive):
    if not (repo / "game/content/checkpoint.json").is_file():
        raise ValueError("Run this command from the public Night Nine release repository.")
    if output.exists():
        raise FileExistsError(f"Choose a new output directory: {output}")
    source_archive = source_archive or output.parent / "source.zip"
    if source_archive.exists():
        raise FileExistsError(f"Choose a new source archive: {source_archive}")
    if source_archive.is_relative_to(output):
        raise ValueError("Choose a source archive path outside the website directory.")
    if archive_path and archive_path.exists():
        raise FileExistsError(f"Choose a new archive: {archive_path}")
    if archive_path and archive_path.is_relative_to(output):
        raise ValueError("Choose an archive path outside the website directory.")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".night-nine-web-", dir=output.parent) as directory:
        temp = Path(directory)
        site = temp / "site"
        site.mkdir()
        # Keep editable masters in Git, not in the size-limited Pages artifact.
        run("git", "-C", repo, "archive", "--format=zip", "--prefix=Night-Nine/",
            "--output", temp / "source.zip", "HEAD", *SOURCE_PATHS)
        with zipfile.ZipFile(temp / "source.zip") as archive:
            archive.extractall(temp)
        snapshot = temp / "Night-Nine"
        game = snapshot / "game"
        prune_unapproved_voice_assets(game)
        if template:
            target = snapshot / ".tools/templates"
            target.mkdir(parents=True)
            shutil.copyfile(template, target / "web_nothreads_release.zip")
            preset = game / "export_presets.cfg"
            before, web = preset.read_text().split('name="Web"', 1)
            web = re.sub('^custom_template/release=".*"$',
                         'custom_template/release="../.tools/templates/web_nothreads_release.zip"', web, flags=re.M)
            preset.write_text(before + 'name="Web"' + web)
        for operation, args in [("import", ["--editor", "--import", "--quit"]),
                                ("export", ["--export-release", "Web", site / "play.html"])]:
            log = temp / f"{operation}.log"
            run(godot, "--headless", "--path", game, "--log-file", log, *args)
            for line in log.read_text(errors="replace").splitlines():
                if line.startswith(("ERROR:", "SCRIPT ERROR:")):
                    raise RuntimeError(line)
        core = [site / ("play." + ext) for ext in ("html", "js", "wasm", "pck")]
        if not all(p.is_file() and p.stat().st_size for p in core):
            raise RuntimeError("Incomplete Godot Web export.")
        size = sum(p.stat().st_size for p in core) / 2**20
        version = re.search(r'^config/version="(\d+\.\d+\.\d+)', (game / "project.godot").read_text(), re.M).group(1)
        if not source_url:
            github = os.environ.get("GITHUB_REPOSITORY")
            if not github:
                remote = subprocess.check_output(["git", "-C", str(repo), "remote", "get-url", "origin"], text=True).strip()
                match = re.fullmatch(r"(?:https://github\.com/|git@github\.com:)([^/]+/[^/]+?)(?:\.git)?", remote)
                if not match:
                    raise ValueError("Set --source-url to the matching complete source download.")
                github = match.group(1)
            commit = subprocess.check_output(["git", "-C", str(repo), "rev-parse", "HEAD"], text=True).strip()
            source_url = f"https://github.com/{github}/archive/{commit}.zip"
        page = (snapshot / "site/index.html").read_text().replace("@@SIZE@@", str(round(size)))
        page = page.replace("@@EDITABLE_SOURCE@@", html.escape(source_url, quote=True))
        patch_web_audio_position(site)
        patch_preload_copy(site)
        install_web_app(site, snapshot / "site/app-icons")
        for name in ("night-nine-loader.js", "loading-screen-music.mp3", "_headers"):
            shutil.copyfile(snapshot / "site" / name, site / name)
        shutil.copyfile(snapshot / "art/night-nine.jpg", site / "cover.jpg")
        shutil.copyfile(snapshot / "LICENSE", site / "LICENSE.txt")
        shutil.copyfile(snapshot / "LICENSE-MEDIA", site / "LICENSE-MEDIA.txt")
        shutil.copyfile(snapshot / "MEDIA.md", site / "MEDIA.txt")
        shutil.copyfile(game / "LICENSES.txt", site / "THIRD-PARTY.txt")
        (site / ".nojekyll").touch()
        run(sys.executable, snapshot / "tools/split-site.py", site)
        release = json.loads((site / "chunks.json").read_text())["release"]
        (site / "index.html").write_text(page.replace("@@RELEASE@@", html.escape(release, quote=True)))
        (site / "play.html").write_text(
            add_apple_web_app_tags(inject_chunk_loader((site / "play.html").read_text(), release)))
        prepare_offline_cache(site)
        run(sys.executable, snapshot / "tools/check-site.py", site)
        if archive_path:
            archive_path.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(dir=archive_path.parent) as zip_dir:
                packaged = Path(zip_dir) / archive_path.name
                with zipfile.ZipFile(packaged, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
                    for item in sorted(site.iterdir()):
                        if item.name == "index.html":
                            archive.writestr("Night-Nine/index.html",
                                item.read_text().replace('href="play"', 'href="play.html"'))
                        else:
                            archive.write(item, "Night-Nine/" + item.name)
                    archive.writestr("README.txt",
                        f"Night Nine {version} for web browsers\n\n"
                        "Extract the archive. In the folder containing Night-Nine, run:\n\n"
                        "    python3 -m http.server 8000 --bind 127.0.0.1\n\n"
                        "On Windows you can use py in place of python3. Open http://localhost:8000/Night-Nine/ "
                        "and select Play in browser. Keep the same site address to continue your saved game.\n\n"
                        "The game caches resources after loading. Browser saves stay on the same origin. "
                        "Use Menu > Browser storage to export/import backups or request persistent storage.\n\n"
                        f"Playable source and editable masters: {source_url}\n")
                with zipfile.ZipFile(packaged) as archive:
                    if archive.testzip():
                        raise RuntimeError("The portable browser archive failed its integrity check.")
                packaged.rename(archive_path)
        source_archive.parent.mkdir(parents=True, exist_ok=True)
        (temp / "source.zip").rename(source_archive)
        site.rename(output)
        print(
            f"Play at index.html over HTTP. First load is about {size:.1f} MiB. "
            f"Output: {output}. Source: {source_archive}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=Path("builds/web"))
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--template", type=Path, help="Official web_nothreads_release.zip for Godot 4.7.2.")
    parser.add_argument("--source-url", help="Download URL for the matching full source archive with editable masters.")
    parser.add_argument("--archive", type=Path, help="Also create a portable ZIP of the static site.")
    parser.add_argument("--source-archive", type=Path,
                        help="Source ZIP path (default: source.zip next to the site directory).")
    options = parser.parse_args()
    build(Path(__file__).resolve().parents[1], options.output.resolve(), options.godot,
          options.template.resolve() if options.template else None, options.source_url,
          options.archive.resolve() if options.archive else None,
          options.source_archive.resolve() if options.source_archive else None)
