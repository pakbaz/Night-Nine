#!/usr/bin/env python3
"""Build the illustrated fiction novel PDF for Night Nine into docs/Night-Nine.pdf.

Reads literary chapters from tools/novel/chapters/*.md, optimizes high-resolution
artwork from art/ into a temporary JPEG cache, renders a 6x9-inch illustrated
trade novel with WeasyPrint, and writes docs/Night-Nine.pdf.

Usage:
    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib \
      .tools/pdf-env/bin/python tools/build-novel-pdf.py
"""

from __future__ import annotations

import argparse
import html
import os
import re
import sys
import tempfile
from pathlib import Path
from typing import Any

from PIL import Image
from pypdf import PdfReader
import weasyprint

ROOT = Path(__file__).resolve().parents[1]
CHAPTERS_DIR = ROOT / "tools/novel/chapters"
DEFAULT_OUT = ROOT / "docs/Night-Nine.pdf"

CONCEPT_GALLERY = [
    (
        "art/concepts/characters/01-steve-and-stephen-v2.png",
        "Plate I. Steve Mercer and Stephen: the night engineer of KBWR and the man who wears his face.",
    ),
    (
        "art/concepts/characters/02-nora-and-iris.png",
        "Plate II. Nora Reyes and Iris: the aquarium keeper and the echo who chose a name of her own.",
    ),
    (
        "art/concepts/characters/03-reyes-family.png",
        "Plate III. The Reyes family of La Marea: Carmen, Rafa, Luis, Mateo, and Tomas.",
    ),
    (
        "art/concepts/characters/04-parents-and-calder.png",
        "Plate IV. Frank and Helen Mercer alongside Bellwether Sheriff June Calder.",
    ),
    (
        "art/concepts/characters/05-bellwether.png",
        "Plate V. Bellwether neighbors: Gus Albano, Agnes Penhallow, Lyle Boone, and Dale Kittredge.",
    ),
    (
        "art/concepts/characters/06-veyri-and-wick.png",
        "Plate VI. Aboard the Long Patience: Prefect Saren, the Archivist, and Wick of Tirel.",
    ),
    (
        "art/concepts/characters/07-meridian.png",
        "Plate VII. Sentinel Point: Dr. Evelyn Shaw, Dr. Lin Wen, Agent Adrian Rook, and President Elena Ward.",
    ),
    (
        "art/concepts/characters/08-admiral-and-biscuit.png",
        "Plate VIII. Unofficial allies: Admiral the sea lion and Biscuit the sheriff's beagle.",
    ),
]


def smart_typography(text: str) -> str:
    """Convert straight ASCII quotes and ellipses to book typography without em dashes."""
    if "\u2014" in text or "--" in text:
        raise ValueError(f"Disallowed em dash or double hyphen found in prose: {text[:120]!r}")
    text = text.replace("...", "\u2026")
    # Protect HTML tags while typographically curving quotes in text segments.
    parts = re.split(r"(<[^>]+>)", text)
    out = []
    for part in parts:
        if part.startswith("<") and part.endswith(">"):
            out.append(part)
            continue
        # Double quotes: opening after start, whitespace, or opening punctuation.
        part = re.sub(r'(^|[\s(\[\u2018])"', "\\1\u201c", part)
        part = part.replace('"', "\u201d")
        # Single quotes / apostrophes: opening after whitespace/start/open quote.
        part = re.sub(r"(^|[\s(\[\u201c])'", "\\1\u2018", part)
        part = part.replace("'", "\u2019")
        out.append(part)
    return "".join(out)


def render_inline(text: str) -> str:
    """Render *italic* and **bold** spans cleanly and escape HTML safely."""
    escaped = html.escape(text, quote=False)
    escaped = re.sub(r"\*\*([^*\n]+?)\*\*", r"<strong>\1</strong>", escaped)
    escaped = re.sub(r"\*([^*\n]+?)\*", r"<em>\1</em>", escaped)
    if "*" in escaped:
        raise ValueError(f"Unmatched asterisk in fiction prose: {text[:120]!r}")
    return smart_typography(escaped)


def parse_chapter(path: Path) -> dict[str, Any]:
    raw = path.read_text(encoding="utf-8").strip()
    match = re.match(r"^---\n(.*?)\n---\n(.*)$", raw, flags=re.S)
    if not match:
        raise ValueError(f"Missing YAML front matter in {path}")
    meta: dict[str, str] = {}
    for line in match.group(1).splitlines():
        if not line.strip():
            continue
        key, sep, val = line.partition(":")
        if not sep:
            raise ValueError(f"Malformed front matter line in {path}: {line!r}")
        meta[key.strip()] = val.strip().strip('"')
    body = match.group(2).strip()
    blocks = re.split(r"\n\s*\n", body)
    elements: list[dict[str, str]] = []
    for block in blocks:
        block = block.strip()
        if not block:
            continue
        if block in ("* * *", "***", "---"):
            elements.append({"type": "break"})
            continue
        img_match = re.fullmatch(r"!\[(.*?)\]\(([^)]+)\)", block)
        if img_match:
            elements.append({
                "type": "image",
                "caption": img_match.group(1).strip(),
                "src": img_match.group(2).strip(),
            })
            continue
        if block.startswith("#"):
            elements.append({
                "type": "subhead",
                "text": block.lstrip("#").strip(),
            })
            continue
        # Collapse soft line breaks inside a paragraph.
        para = re.sub(r"\s*\n\s*", " ", block)
        elements.append({"type": "para", "text": para})
    return {"meta": meta, "elements": elements, "path": path}


def optimize_image(rel_path: str, cache_dir: Path, max_width: int = 1350, quality: int = 86) -> str:
    src = ROOT / rel_path
    if not src.is_file():
        raise FileNotFoundError(f"Artwork not found: {src}")
    slug = rel_path.replace("/", "__").rsplit(".", 1)[0] + f"_w{max_width}.jpg"
    dest = cache_dir / slug
    if not dest.exists():
        with Image.open(src) as im:
            if rel_path.startswith("art/environments/campaign/layers/"):
                background = src.parent.parent / "masters" / (src.stem.split("-", 1)[0] + ".png")
                with Image.open(background) as room:
                    im = Image.alpha_composite(room.convert("RGBA"), im.convert("RGBA"))
            rgb = im.convert("RGB")
            if rgb.width > max_width:
                new_h = round(rgb.height * (max_width / rgb.width))
                rgb = rgb.resize((max_width, new_h), Image.Resampling.LANCZOS)
            rgb.save(dest, format="JPEG", quality=quality, optimize=True, subsampling=0)
    return dest.resolve().as_uri()


def build_css() -> str:
    return """
@page {
  size: 6in 9in;
  margin: 0.84in 0.80in 0.88in 0.80in;
  background: #ffffff;
  @top-center {
    content: "NIGHT NINE";
    font-family: "Baskerville", "Iowan Old Style", Georgia, serif;
    font-size: 7.4pt;
    letter-spacing: 0.22em;
    color: #6b7280;
    vertical-align: bottom;
    padding-bottom: 12pt;
  }
  @bottom-center {
    content: counter(page);
    font-family: "Iowan Old Style", "Baskerville", Georgia, serif;
    font-size: 8.8pt;
    color: #4b5563;
    vertical-align: top;
    padding-top: 10pt;
  }
}

@page :left {
  margin: 0.84in 0.90in 0.88in 0.74in;
  @top-center {
    content: string(book-running, first-except);
  }
}

@page :right {
  margin: 0.84in 0.74in 0.88in 0.90in;
  @top-center {
    content: string(chapter-running, first-except);
  }
}

@page cover {
  size: 6in 9in;
  margin: 0;
  background: #0b1824;
  @top-center { content: none; }
  @bottom-center { content: none; }
}

@page backcover {
  size: 6in 9in;
  margin: 0;
  background: #0b1824;
  @top-center { content: none; }
  @bottom-center { content: none; }
}

@page front-plain {
  size: 6in 9in;
  margin: 0.90in 0.84in 0.90in 0.84in;
  @top-center { content: none; }
  @bottom-center { content: none; }
}

@page front-roman {
  size: 6in 9in;
  margin: 0.86in 0.84in 0.88in 0.84in;
  @top-center { content: none; }
  @bottom-center {
    content: counter(page, lower-roman);
    font-family: "Iowan Old Style", "Baskerville", Georgia, serif;
    font-size: 8.5pt;
    color: #6b7280;
    vertical-align: top;
    padding-top: 10pt;
  }
}

@page gallery {
  size: 6in 9in;
  margin: 0.76in 0.72in 0.82in 0.72in;
  @top-center {
    content: string(gallery-running, first-except);
    font-family: "Baskerville", "Iowan Old Style", Georgia, serif;
    font-size: 7.4pt;
    letter-spacing: 0.22em;
    color: #6b7280;
    vertical-align: bottom;
    padding-bottom: 10pt;
  }
  @bottom-center {
    content: counter(page);
    font-family: "Iowan Old Style", "Baskerville", Georgia, serif;
    font-size: 8.8pt;
    color: #4b5563;
    vertical-align: top;
    padding-top: 8pt;
  }
}

* {
  box-sizing: border-box;
}

html, body {
  margin: 0;
  padding: 0;
  color: #191d22;
  font-family: "Iowan Old Style", "Palatino", "Baskerville", Georgia, serif;
  font-size: 10.3pt;
  line-height: 1.52;
  font-kerning: normal;
  font-variant-ligatures: common-ligatures;
}

/* ==================== COVER ==================== */
.cover-page {
  page: cover;
  width: 6in;
  height: 9in;
  position: relative;
  background: radial-gradient(circle at 50% 44%, #152b3f 0%, #0c1a27 58%, #071019 100%);
  color: #f4ead6;
  overflow: hidden;
  break-after: page;
}

.cover-frame-outer {
  position: absolute;
  top: 0.34in;
  left: 0.34in;
  right: 0.34in;
  bottom: 0.34in;
  border: 1pt solid rgba(212, 178, 114, 0.58);
}

.cover-frame-inner {
  position: absolute;
  top: 0.41in;
  left: 0.41in;
  right: 0.41in;
  bottom: 0.41in;
  border: 0.5pt solid rgba(212, 178, 114, 0.28);
}

.cover-content {
  position: relative;
  z-index: 2;
  width: 100%;
  height: 100%;
  padding: 0.72in 0.56in 0.70in 0.56in;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  align-items: center;
  text-align: center;
}

.cover-kicker {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 8.6pt;
  letter-spacing: 0.34em;
  text-transform: uppercase;
  color: #d4b272;
  margin: 0;
}

.cover-top-rule {
  width: 1.4in;
  height: 0.6pt;
  background: rgba(212, 178, 114, 0.55);
  margin: 10pt auto 0 auto;
}

.cover-subtitle-top {
  font-family: "Iowan Old Style", "Baskerville", serif;
  font-style: italic;
  font-size: 11.5pt;
  color: #e6dac1;
  margin: 12pt 0 0 0;
  letter-spacing: 0.03em;
}

.cover-art-wrap {
  width: 4.88in;
  padding: 6pt;
  background: #08121c;
  border: 0.8pt solid rgba(212, 178, 114, 0.65);
  box-shadow: 0 10pt 26pt rgba(0, 0, 0, 0.55);
}

.cover-art-wrap img {
  display: block;
  width: 100%;
  height: auto;
}

.cover-tagline {
  font-family: "Iowan Old Style", "Baskerville", serif;
  font-style: italic;
  font-size: 10.6pt;
  line-height: 1.48;
  color: #dfd3ba;
  max-width: 4.1in;
  margin: 0 auto 14pt auto;
}

.cover-ornament {
  font-size: 11pt;
  color: #d4b272;
  letter-spacing: 0.4em;
  margin: 0 0 12pt 0;
}

.cover-author {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 15.5pt;
  letter-spacing: 0.24em;
  text-transform: uppercase;
  color: #f6ecd7;
  margin: 0;
}

.cover-edition {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 7.4pt;
  letter-spacing: 0.30em;
  text-transform: uppercase;
  color: rgba(212, 178, 114, 0.82);
  margin: 8pt 0 0 0;
}

/* ==================== FRONT MATTER ==================== */
.front-plain {
  page: front-plain;
  break-after: page;
}

.front-roman {
  page: front-roman;
  break-after: page;
}

.half-title {
  padding-top: 2.35in;
  text-align: center;
}

.half-title h1 {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 23pt;
  font-weight: normal;
  letter-spacing: 0.24em;
  text-transform: uppercase;
  color: #16293b;
  margin: 0 0 12pt 0;
  bookmark-level: none;
}

.half-title-rule {
  width: 1.1in;
  height: 0.75pt;
  background: #b58f4c;
  margin: 0 auto;
}

.title-page {
  padding-top: 1.45in;
  text-align: center;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  height: 7.1in;
}

.title-page h1 {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 31pt;
  font-weight: normal;
  letter-spacing: 0.22em;
  text-transform: uppercase;
  color: #132536;
  margin: 0 0 10pt 0;
  bookmark-level: none;
}

.title-subtitle {
  font-style: italic;
  font-size: 12.2pt;
  color: #465463;
  margin: 0 0 24pt 0;
}

.title-rule {
  width: 1.6in;
  height: 0.8pt;
  background: #b58f4c;
  margin: 0 auto 24pt auto;
}

.title-author {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 14pt;
  letter-spacing: 0.18em;
  text-transform: uppercase;
  color: #1d2d3d;
  margin: 0;
}

.title-imprint {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 8.4pt;
  letter-spacing: 0.20em;
  text-transform: uppercase;
  color: #6b7280;
  margin: 0;
  line-height: 1.8;
}

.copyright-page {
  padding-top: 3.1in;
  font-size: 8.6pt;
  line-height: 1.56;
  color: #454d57;
}

.copyright-page p {
  margin: 0 0 9pt 0;
  text-indent: 0;
  text-align: left;
}

.copyright-page .cr-title {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 9.5pt;
  letter-spacing: 0.14em;
  text-transform: uppercase;
  color: #192a3b;
  margin-bottom: 10pt;
}

.epigraph-page {
  padding-top: 2.65in;
  padding-left: 0.55in;
  padding-right: 0.55in;
  text-align: center;
}

.epigraph-quote {
  font-style: italic;
  font-size: 12pt;
  line-height: 1.65;
  color: #22303e;
  margin: 0 0 12pt 0;
}

.epigraph-attrib {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 9pt;
  letter-spacing: 0.14em;
  text-transform: uppercase;
  color: #6b7280;
  margin: 0;
}

/* ==================== TOC & CAST ==================== */
.front-heading {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 15pt;
  font-weight: normal;
  letter-spacing: 0.18em;
  text-transform: uppercase;
  text-align: center;
  color: #16293b;
  margin: 0.15in 0 6pt 0;
  bookmark-level: 1;
}

.front-rule {
  width: 0.9in;
  height: 0.75pt;
  background: #b58f4c;
  margin: 0 auto 14pt auto;
}

.toc-list {
  list-style: none;
  margin: 0;
  padding: 0;
}

.toc-item {
  margin: 0 0 7.5pt 0;
  display: flex;
  align-items: baseline;
}

.toc-item.toc-interlude {
  margin-top: 9pt;
  margin-bottom: 9pt;
}

.toc-item.toc-appendix {
  margin-top: 13pt;
  padding-top: 8pt;
  border-top: 0.5pt solid #d9dee3;
}

.toc-link {
  text-decoration: none;
  color: #1c2630;
  display: flex;
  width: 100%;
  align-items: baseline;
}

.toc-label {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 8.3pt;
  letter-spacing: 0.09em;
  text-transform: uppercase;
  color: #64707d;
  width: 1.34in;
  white-space: nowrap;
  padding-right: 6pt;
  flex-shrink: 0;
}

.toc-title {
  font-size: 9.7pt;
  color: #162330;
}

.toc-interlude .toc-title {
  font-style: italic;
}

.toc-dots {
  flex: 1;
  border-bottom: 0.6pt dotted #c1c8d0;
  margin: 0 6pt;
  position: relative;
  top: -2pt;
}

.toc-page {
  font-family: "Iowan Old Style", "Baskerville", serif;
  font-size: 9.4pt;
  color: #465463;
  flex-shrink: 0;
  min-width: 1.8em;
  text-align: right;
}

.cast-group {
  margin-bottom: 6pt;
  break-inside: avoid;
}

.cast-group h3 {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 8.1pt;
  font-weight: normal;
  letter-spacing: 0.16em;
  text-transform: uppercase;
  color: #8f6b2f;
  margin: 0 0 3pt 0;
  border-bottom: 0.5pt solid #e3d6be;
  padding-bottom: 1.5pt;
  bookmark-level: none;
}

.cast-entry {
  font-size: 8.1pt;
  line-height: 1.29;
  margin: 0 0 2pt 0;
  text-indent: 0;
  text-align: left;
}

.cast-name {
  font-weight: bold;
  color: #16293b;
}

/* ==================== CHAPTERS ==================== */
section.chapter {
  break-before: page;
}

.chapter-header {
  text-align: center;
  margin: 0 0 14pt 0;
  break-after: avoid;
}

.chapter-label {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 8.8pt;
  letter-spacing: 0.24em;
  text-transform: uppercase;
  color: #8f6b2f;
  margin: 0 0 4pt 0;
}

.chapter-title {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 18.5pt;
  font-weight: normal;
  line-height: 1.22;
  color: #142638;
  margin: 0 0 6pt 0;
  bookmark-level: 1;
  string-set: chapter-running attr(data-running), book-running "NIGHT NINE";
}

.chapter-dateline {
  font-style: italic;
  font-size: 9.2pt;
  color: #5b6673;
  margin: 0 0 10pt 0;
}

.chapter-rule {
  width: 0.85in;
  height: 0.75pt;
  background: #b58f4c;
  margin: 0 auto 12pt auto;
}

.chapter-body {
  page: auto;
}

/* Illustrated plates */
figure.plate {
  margin: 13pt 0 14pt 0;
  padding: 0;
  text-align: center;
  break-inside: avoid;
}

figure.plate.opener-plate {
  margin: 0 0 15pt 0;
}

.plate-frame {
  padding: 3.5pt;
  background: #fbfaf7;
  border: 0.65pt solid #d4cab8;
  display: block;
}

.plate-frame img {
  display: block;
  width: 100%;
  height: auto;
}

figure.plate figcaption {
  font-style: italic;
  font-size: 8.4pt;
  line-height: 1.38;
  color: #586370;
  margin-top: 5.5pt;
  padding: 0 0.12in;
  text-align: center;
}

/* Body paragraphs */
.prose p {
  margin: 0;
  text-align: justify;
  text-indent: 1.35em;
  hyphens: auto;
  orphans: 3;
  widows: 3;
}

.prose p.no-indent {
  text-indent: 0;
}

.prose p.opening {
  text-indent: 0;
}

.prose span.lead-cap {
  font-family: "Iowan Old Style", "Palatino", Georgia, serif;
  font-size: 10.8pt;
  letter-spacing: 0.04em;
  color: #16293b;
}

.prose span.lead-in {
  font-family: "Iowan Old Style", "Palatino", Georgia, serif;
  text-transform: uppercase;
  font-size: 8.3pt;
  letter-spacing: 0.08em;
  color: #16293b;
}

.scene-break {
  text-align: center;
  font-size: 9.5pt;
  letter-spacing: 0.55em;
  color: #9b7a42;
  margin: 14pt 0 14pt 0;
  break-after: avoid;
}

h3.section-subhead {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 10.6pt;
  font-weight: normal;
  font-style: italic;
  text-align: center;
  color: #223548;
  margin: 16pt 0 8pt 0;
  break-after: avoid;
  bookmark-level: none;
}

/* ==================== CONCEPT GALLERY APPENDIX ==================== */
section.appendix {
  page: gallery;
  break-before: page;
}

.appendix-intro {
  font-size: 9pt;
  line-height: 1.42;
  color: #4a5562;
  text-align: center;
  font-style: italic;
  max-width: 4.3in;
  margin: 0 auto 10pt auto;
}

figure.concept-plate {
  margin: 0 0 11pt 0;
  padding: 0;
  text-align: center;
  break-inside: avoid;
}

figure.concept-plate .plate-frame {
  padding: 3pt;
  background: #faf8f4;
  border: 0.6pt solid #cfc5b4;
  display: inline-block;
}

figure.concept-plate img {
  display: block;
  width: auto;
  max-width: 4.46in;
  max-height: 2.50in;
  margin: 0 auto;
}

figure.concept-plate figcaption {
  font-style: italic;
  font-size: 8.0pt;
  line-height: 1.32;
  color: #55606d;
  margin-top: 3.5pt;
}

.colophon-section {
  page: front-plain;
  break-before: page;
  padding-top: 1.2in;
}

.colophon-section h2 {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 13pt;
  font-weight: normal;
  letter-spacing: 0.18em;
  text-transform: uppercase;
  text-align: center;
  color: #16293b;
  margin: 0 0 6pt 0;
  bookmark-level: 1;
}

.credits-table {
  width: 100%;
  border-collapse: collapse;
  margin: 14pt 0 18pt 0;
  font-size: 9pt;
}

.credits-table td {
  padding: 4.5pt 6pt;
  border-bottom: 0.4pt solid #e3e7ec;
  vertical-align: top;
}

.credits-table td.role {
  width: 46%;
  color: #5c6673;
  text-align: right;
  padding-right: 12pt;
}

.credits-table td.who {
  color: #182735;
  text-align: left;
}

.colophon-note {
  font-size: 8.6pt;
  line-height: 1.55;
  color: #505a66;
  text-align: center;
  max-width: 3.9in;
  margin: 14pt auto 0 auto;
}

/* ==================== BACK COVER ==================== */
.back-cover {
  page: backcover;
  width: 6in;
  height: 9in;
  position: relative;
  background: radial-gradient(circle at 50% 42%, #13283b 0%, #0b1824 62%, #071019 100%);
  color: #e9dec8;
  overflow: hidden;
  break-before: page;
}

.back-content {
  position: relative;
  z-index: 2;
  width: 100%;
  height: 100%;
  padding: 1.15in 0.85in 0.90in 0.85in;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  align-items: center;
  text-align: center;
}

.back-quote {
  font-style: italic;
  font-size: 12.2pt;
  line-height: 1.55;
  color: #f3e6cb;
  margin: 0 0 18pt 0;
}

.back-rule {
  width: 1.2in;
  height: 0.7pt;
  background: rgba(212, 178, 114, 0.55);
  margin: 0 auto 20pt auto;
}

.back-blurb p {
  font-size: 9.8pt;
  line-height: 1.62;
  color: #d6cbb5;
  margin: 0 0 11pt 0;
  text-align: left;
  text-indent: 0;
}

.back-footer {
  font-family: "Baskerville", "Iowan Old Style", serif;
  font-size: 7.8pt;
  letter-spacing: 0.24em;
  text-transform: uppercase;
  color: rgba(212, 178, 114, 0.82);
  line-height: 1.85;
}
"""


def build_front_matter(
    chapters: list[dict[str, Any]],
    cover_uri: str,
    page_map: dict[str, int] | None = None,
) -> str:
    page_map = page_map or {}
    version = re.search(
        r'^config/version="(\d+\.\d+\.\d+)"',
        (ROOT / "game/project.godot").read_text(), re.M).group(1)
    toc_rows = []
    for ch in chapters:
        meta = ch["meta"]
        is_interlude = meta["id"].startswith("interlude") or meta["id"] == "coda"
        cls = "toc-item toc-interlude" if is_interlude else "toc-item"
        pg = str(page_map.get(meta["id"], "000"))
        toc_rows.append(
            f'<li class="{cls}">'
            f'<a class="toc-link" href="#{html.escape(meta["id"])}">'
            f'<span class="toc-label">{html.escape(meta["label"])}</span>'
            f'<span class="toc-title">{smart_typography(html.escape(meta["title"], quote=False))}</span>'
            f'<span class="toc-dots"></span>'
            f'<span class="toc-page">{pg}</span>'
            f'</a></li>'
        )
    toc_rows.append(
        '<li class="toc-item toc-appendix">'
        '<a class="toc-link" href="#concept-gallery">'
        '<span class="toc-label">Appendix</span>'
        '<span class="toc-title">Concept Art Gallery</span>'
        '<span class="toc-dots"></span>'
        f'<span class="toc-page">{page_map.get("concept-gallery", "000")}</span>'
        '</a></li>'
    )
    toc_rows.append(
        '<li class="toc-item">'
        '<a class="toc-link" href="#colophon">'
        '<span class="toc-label">Colophon</span>'
        '<span class="toc-title">Credits and Edition Notes</span>'
        '<span class="toc-dots"></span>'
        f'<span class="toc-page">{page_map.get("colophon", "000")}</span>'
        '</a></li>'
    )

    return f"""
<!-- FRONT COVER -->
<div class="cover-page">
  <div class="cover-frame-outer"></div>
  <div class="cover-frame-inner"></div>
  <div class="cover-content">
    <div>
      <p class="cover-kicker">An Illustrated Novel</p>
      <div class="cover-top-rule"></div>
      <p class="cover-subtitle-top">A Mystery of Bellwether Bay</p>
    </div>
    <div class="cover-art-wrap">
      <img src="{cover_uri}" alt="Night Nine cover illustration" />
    </div>
    <div>
      <p class="cover-tagline">{smart_typography("He heard the same greeting twice, down to the breath between words. Then he started counting nights.")}</p>
      <p class="cover-ornament">&#10022;</p>
      <p class="cover-author">Sepehr Pakbaz</p>
      <p class="cover-edition">Illustrated Edition</p>
    </div>
  </div>
</div>

<!-- HALF TITLE -->
<div class="front-plain half-title">
  <h1>Night Nine</h1>
  <div class="half-title-rule"></div>
</div>

<!-- FULL TITLE PAGE -->
<div class="front-plain title-page">
  <div>
    <h1>Night Nine</h1>
    <p class="title-subtitle">A Novel of Bellwether Bay</p>
    <div class="title-rule"></div>
    <p class="title-author">Sepehr Pakbaz</p>
  </div>
  <p class="title-imprint">Illustrated Edition<br/>Bellwether &middot; 2026</p>
</div>

<!-- COPYRIGHT PAGE -->
<div class="front-plain copyright-page">
  <p class="cr-title">Night Nine &middot; Illustrated Edition</p>
  <p>Copyright &copy; 2026 Sepehr Pakbaz and Night Nine contributors.</p>
  <p>This is a work of fiction. Names, characters, coastal towns, radio stations, and incidents are products of the author&#8217;s imagination. Any resemblance to actual persons, living or dead, or actual events is purely coincidental.</p>
  <p>Story, text, and illustrations are licensed under Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0): you may read, copy, share, and adapt freely under the same license, but commercial use or selling copies is not permitted without written permission. Original Night Nine game code is licensed under GNU AGPL-3.0-only.</p>
  <p>Original Story, Creative Decisions, and Music: Sepehr Pakbaz.<br/>
  Paintings and Concept Art: GPT Image 2.6, adapted from the Night Nine illustrated production library.</p>
  <p>Edition {version} &middot; November 2026 &middot; Set in Iowan Old Style and Baskerville.</p>
</div>

<!-- EPIGRAPH -->
<div class="front-plain epigraph-page">
  <p class="epigraph-quote">{smart_typography("“Every sound has a source. Go and find it.”")}</p>
  <p class="epigraph-attrib">Frank Mercer, K7BLW</p>
</div>

<!-- TABLE OF CONTENTS -->
<div class="front-roman">
  <h2 class="front-heading">Contents</h2>
  <div class="front-rule"></div>
  <ul class="toc-list">
    {"".join(toc_rows)}
  </ul>
</div>

<!-- CAST OF CHARACTERS -->
<div class="front-roman">
  <h2 class="front-heading">Cast of Characters</h2>
  <div class="front-rule"></div>

  <div class="cast-group">
    <h3>The Mercer Family</h3>
    <p class="cast-entry"><span class="cast-name">Steve Mercer.</span> For twelve years the night engineer at KBWR, Bellwether&#8217;s local radio station, until Halcyon Media replaced him with an automated host. Tall, quiet, rarely without his father&#8217;s cardigan and cassette recorder.</p>
    <p class="cast-entry"><span class="cast-name">Frank Mercer.</span> Steve&#8217;s father, ham radio operator (K7BLW), meticulous labeler of reels and paint cans. Missing on Bellwether Bay for eighteen months.</p>
    <p class="cast-entry"><span class="cast-name">Helen Mercer.</span> Steve&#8217;s mother, a retired government interpreter who spent her career listening for what people meant between the words. Missing with Frank.</p>
  </div>

  <div class="cast-group">
    <h3>The Reyes Family</h3>
    <p class="cast-entry"><span class="cast-name">Nora Reyes.</span> Steve&#8217;s partner, marine animal keeper at the Bellwether Aquarium. Direct, stubborn, and fond of an honest argument.</p>
    <p class="cast-entry"><span class="cast-name">Carmen &amp; Rafa Reyes.</span> Nora&#8217;s parents, proprietors of La Marea, the harbor restaurant that feeds half the town on Sundays.</p>
    <p class="cast-entry"><span class="cast-name">Luis, Mateo &amp; Tom&#225;s Reyes.</span> Nora&#8217;s brothers. Tom&#225;s hosts a local mystery podcast and keeps meticulous track of Bellwether&#8217;s oddities.</p>
  </div>

  <div class="cast-group">
    <h3>Bellwether Neighbors</h3>
    <p class="cast-entry"><span class="cast-name">Sheriff June Calder.</span> Bellwether&#8217;s dry-humored sheriff, fond of clear facts, honest witnesses, and her beagle, Biscuit.</p>
    <p class="cast-entry"><span class="cast-name">Agnes Penhallow.</span> Retired schoolteacher, ninety-one years old, now tending the bait stall at the end of the pier.</p>
    <p class="cast-entry"><span class="cast-name">Gus Albano.</span> Baker of cinnamon knots and driver of a delivery van crowned with a giant plaster croissant.</p>
    <p class="cast-entry"><span class="cast-name">Lyle Boone &amp; Dale Kittredge.</span> June&#8217;s newly punctual deputy and the town&#8217;s longtime mail carrier.</p>
    <p class="cast-entry"><span class="cast-name">Admiral &amp; Biscuit.</span> A territorial harbor sea lion with an ear for Nora&#8217;s whistle, and a beagle who expects her morning biscuits.</p>
  </div>

  <div class="cast-group">
    <h3>Sentinel Point &amp; Beyond</h3>
    <p class="cast-entry"><span class="cast-name">Special Agent Adrian Rook.</span> A federal agent with a long-standing connection to June Calder.</p>
    <p class="cast-entry"><span class="cast-name">Dr. Evelyn Shaw &amp; Dr. Lin Wen.</span> The chief engineers behind the secretive Meridian facility at Sentinel Point.</p>
    <p class="cast-entry"><span class="cast-name">President Elena Ward.</span> Due at Sentinel Point on November 7 to sign an international accord.</p>
    <p class="cast-entry"><span class="cast-name">The Archivist, Prefect Saren &amp; the Choir.</span> Keepers of an older record beneath the water of the bay.</p>
  </div>
</div>
"""


def style_chapter_opening(rendered_html: str) -> str:
    """Wrap the first 3 to 4 words of a chapter opener in clean optical small caps."""
    # Only span leading plain text before any inline tag so HTML stays strictly balanced.
    m = re.match(r"^([^<]+)(.*)$", rendered_html, flags=re.S)
    if not m:
        return rendered_html
    head, tail = m.group(1), m.group(2)
    words = head.split(" ")
    if len(words) < 2:
        return rendered_html
    take = 3 if len(" ".join(words[:3])) >= 14 else min(4, len(words))
    lead = " ".join(words[:take])
    rest = " ".join(words[take:])
    sep = " " if rest else ""
    # Style each capitalized word with a full-height initial and optical small-cap remainder.
    styled_words = []
    for word in lead.split(" "):
        if word and word[0].isupper() and len(word) > 1:
            styled_words.append(f'<span class="lead-cap">{word[0]}</span><span class="lead-in">{word[1:]}</span>')
        elif word and word[0].isupper():
            styled_words.append(f'<span class="lead-cap">{word}</span>')
        else:
            styled_words.append(f'<span class="lead-in">{word}</span>')
    return " ".join(styled_words) + sep + rest + tail


def build_chapter_html(ch: dict[str, Any], index: int, cache_dir: Path) -> str:
    meta = ch["meta"]
    running = smart_typography(meta.get("running_title") or meta["title"])
    opener_uri = optimize_image(meta["opener_art"], cache_dir, max_width=1350, quality=86)
    opener_caption = smart_typography(html.escape(meta.get("opener_caption", ""), quote=False))
    extra_cls = "chapter story-start" if index == 0 else "chapter"

    parts = [
        f'<section class="{extra_cls}" id="{html.escape(meta["id"])}">',
        '<header class="chapter-header">',
        f'<p class="chapter-label">{html.escape(meta["label"])}</p>',
        f'<h1 class="chapter-title" data-running="{html.escape(running)}">{smart_typography(html.escape(meta["title"], quote=False))}</h1>',
    ]
    if meta.get("dateline"):
        parts.append(f'<p class="chapter-dateline">{smart_typography(html.escape(meta["dateline"], quote=False))}</p>')
    parts.append('<div class="chapter-rule"></div>')
    parts.append('</header>')
    parts.append(
        '<figure class="plate opener-plate">'
        f'<span class="plate-frame"><img src="{opener_uri}" alt="{opener_caption}" /></span>'
        + (f'<figcaption>{opener_caption}</figcaption>' if opener_caption else "")
        + "</figure>"
    )
    parts.append('<div class="prose">')

    first_para_of_chapter = True
    suppress_next_indent = True
    for el in ch["elements"]:
        kind = el["type"]
        if kind == "break":
            parts.append('<div class="scene-break">&#10022;</div>')
            suppress_next_indent = True
        elif kind == "subhead":
            parts.append(f'<h3 class="section-subhead">{render_inline(el["text"])}</h3>')
            suppress_next_indent = True
        elif kind == "image":
            uri = optimize_image(el["src"], cache_dir, max_width=1350, quality=86)
            cap = render_inline(el["caption"])
            parts.append(
                '<figure class="plate">'
                f'<span class="plate-frame"><img src="{uri}" alt="{html.escape(el["caption"])}" /></span>'
                + (f'<figcaption>{cap}</figcaption>' if cap else "")
                + "</figure>"
            )
            suppress_next_indent = True
        elif kind == "para":
            rendered = render_inline(el["text"])
            if first_para_of_chapter:
                styled = style_chapter_opening(rendered)
                parts.append(f'<p class="opening">{styled}</p>')
                first_para_of_chapter = False
                suppress_next_indent = False
            elif suppress_next_indent:
                parts.append(f'<p class="no-indent">{rendered}</p>')
                suppress_next_indent = False
            else:
                parts.append(f"<p>{rendered}</p>")
    parts.append("</div></section>")
    return "\n".join(parts)


def build_back_matter(cache_dir: Path) -> str:
    gallery_blocks = []
    for rel_path, caption in CONCEPT_GALLERY:
        uri = optimize_image(rel_path, cache_dir, max_width=1450, quality=88)
        gallery_blocks.append(
            '<figure class="concept-plate">'
            f'<span class="plate-frame"><img src="{uri}" alt="{html.escape(caption)}" /></span>'
            f'<figcaption>{smart_typography(html.escape(caption, quote=False))}</figcaption>'
            "</figure>"
        )

    return f"""
<!-- CONCEPT ART GALLERY -->
<section class="appendix" id="concept-gallery">
  <h2 class="front-heading" style="string-set: gallery-running 'CONCEPT ART GALLERY';">Concept Art Gallery</h2>
  <div class="front-rule"></div>
  <p class="appendix-intro">{smart_typography("Original character and ensemble studies painted for the world of Bellwether, Sentinel Point, and the Long Patience.")}</p>
  {"".join(gallery_blocks)}
</section>

<!-- COLOPHON & CREDITS -->
<section class="colophon-section" id="colophon">
  <h2>Colophon &amp; Credits</h2>
  <div class="front-rule"></div>
  <table class="credits-table">
    <tr><td class="role">Original Story, Creative Decisions &amp; Music</td><td class="who">Sepehr Pakbaz</td></tr>
    <tr><td class="role">Interactive Edition Engine</td><td class="who">Godot Game Engine</td></tr>
    <tr><td class="role">AI Development Partner</td><td class="who">GitHub Copilot</td></tr>
    <tr><td class="role">Models</td><td class="who">GitHub Copilot Fusion, Claude Opus 5.5, Gemini 4 Neon</td></tr>
    <tr><td class="role">Artwork &amp; Characters</td><td class="who">GPT Image 2.6</td></tr>
    <tr><td class="role">Music Generation</td><td class="who">Google Lyria 3.5</td></tr>
    <tr><td class="role">Voices</td><td class="who">ElevenLabs 4</td></tr>
    <tr><td class="role">Code, Testing &amp; Hosting</td><td class="who">GitHub &amp; Cloudflare Pages</td></tr>
  </table>
  <p class="colophon-note">{smart_typography("Set in Iowan Old Style and Baskerville on a 6 by 9 inch trade page. Every painting in this volume comes directly from the Night Nine illustrated production archive.")}</p>
</section>

<!-- BACK COVER -->
<div class="back-cover">
  <div class="cover-frame-outer"></div>
  <div class="cover-frame-inner"></div>
  <div class="back-content">
    <div>
      <p class="back-quote">{smart_typography("“Two mornings, one breath, one pause. Nobody says good morning the exact same way twice.”")}</p>
      <div class="back-rule"></div>
      <div class="back-blurb">
        <p>{smart_typography("For twelve years, Steve Mercer ran the overnight board at KBWR, the tiny radio station in Bellwether, listening to the harbor fog while the rest of town slept. Eighteen months ago, his parents rowed out into the bay after dark to follow a hum under the water and never came back. Then a media conglomerate bought the station, replaced Steve with a cheerful machine that reads yesterday's weather, and left him home in the mornings with his father's cassette recorder.")}</p>
        <p>{smart_typography("When Steve notices that his partner Nora greets him on Sunday with the exact same waveform, breath for breath, as Saturday morning, he starts counting the nights. Every ninth night the water under Bellwether Bay glows, a quiet procession walks down into the tide, and something far older than the town listens from below.")}</p>
        <p>{smart_typography("Armed with magnetic tape, a retired sheriff's stubbornness, a territorial sea lion, and a town that refuses to stay silent, Steve must uncover a nine-hundred-year-old misunderstanding before the sky above Bellwether decides Earth's fate.")}</p>
      </div>
    </div>
    <div class="back-footer">
      Night Nine &middot; Illustrated Edition<br/>
      Original Story by Sepehr Pakbaz
    </div>
  </div>
</div>
"""


def build_pdf(chapters_dir: Path, output_path: Path) -> dict[str, Any]:
    chapter_files = sorted(chapters_dir.glob("*.md"))
    if not chapter_files:
        raise FileNotFoundError(f"No chapter markdown files found in {chapters_dir}")
    chapters = [parse_chapter(p) for p in chapter_files]
    word_count = sum(
        len(el["text"].split())
        for ch in chapters
        for el in ch["elements"]
        if el["type"] == "para"
    )
    plate_count = sum(
        1 + sum(1 for el in ch["elements"] if el["type"] == "image")
        for ch in chapters
    ) + len(CONCEPT_GALLERY) + 1  # +1 front cover

    with tempfile.TemporaryDirectory(prefix="night-nine-book-") as tmp:
        cache_dir = Path(tmp)
        cover_uri = optimize_image("art/cover/night-nine.png", cache_dir, max_width=1672, quality=90)
        chapter_htmls = [build_chapter_html(ch, idx, cache_dir) for idx, ch in enumerate(chapters)]
        back_html = build_back_matter(cache_dir)
        css = build_css()

        def assemble(page_map: dict[str, int] | None) -> str:
            sections = [build_front_matter(chapters, cover_uri, page_map)] + chapter_htmls + [back_html]
            return (
                "<!DOCTYPE html>\n"
                '<html lang="en">\n<head>\n'
                '<meta charset="utf-8" />\n'
                "<title>Night Nine: Illustrated Edition</title>\n"
                '<meta name="author" content="Sepehr Pakbaz" />\n'
                '<meta name="description" content="Night Nine: An illustrated science-fiction mystery novel set in Bellwether Bay." />\n'
                f"<style>{css}</style>\n"
                "</head>\n<body>\n"
                + "\n".join(sections)
                + "\n</body>\n</html>\n"
            )

        base_url = ROOT.as_uri() + "/"
        # Pass 1: measure exact page number of every section anchor.
        first_doc = weasyprint.HTML(string=assemble(None), base_url=base_url).render()
        page_map: dict[str, int] = {}
        for page_num, page in enumerate(first_doc.pages, 1):
            for anchor in page.anchors:
                page_map.setdefault(anchor, page_num)

        # Pass 2: render final PDF with exact verified TOC page numbers.
        final_doc = weasyprint.HTML(string=assemble(page_map), base_url=base_url).render()
        # Verify Pass 2 anchors match Pass 1 exactly.
        verify_map: dict[str, int] = {}
        for page_num, page in enumerate(final_doc.pages, 1):
            for anchor in page.anchors:
                verify_map.setdefault(anchor, page_num)
        for key in [ch["meta"]["id"] for ch in chapters] + ["concept-gallery", "colophon"]:
            if page_map.get(key) != verify_map.get(key):
                raise RuntimeError(f"TOC anchor page shifted between passes for {key}: {page_map.get(key)} vs {verify_map.get(key)}")

        output_path.parent.mkdir(parents=True, exist_ok=True)
        final_doc.write_pdf(str(output_path))

    reader = PdfReader(str(output_path))
    return {
        "output": str(output_path),
        "pages": len(reader.pages),
        "chapters": len(chapters),
        "words": word_count,
        "illustrations": plate_count,
        "bytes": output_path.stat().st_size,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--chapters", type=Path, default=CHAPTERS_DIR)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    report = build_pdf(args.chapters, args.output)
    print(
        f"Built {report['output']}: {report['pages']} pages, "
        f"{report['chapters']} chapters, {report['words']:,} words, "
        f"{report['illustrations']} illustrations, {report['bytes'] / 1e6:.2f} MB"
    )


if __name__ == "__main__":
    main()
