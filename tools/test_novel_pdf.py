#!/usr/bin/env python3
"""Verify the Night Nine illustrated novel sources and built PDF."""

import importlib.util
import re
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]
CHAPTERS = ROOT / "tools/novel/chapters"
PDF_PATH = ROOT / "docs/Night-Nine.pdf"

EXPECTED_CHAPTERS = [
    "00-prologue.md",
    "01-chapter-1.md",
    "02-chapter-2.md",
    "03-chapter-3.md",
    "04-interlude-1.md",
    "05-chapter-4.md",
    "06-chapter-5.md",
    "07-chapter-6.md",
    "08-interlude-2.md",
    "09-chapter-7.md",
    "10-chapter-8.md",
    "11-chapter-9.md",
    "12-chapter-10.md",
    "13-epilogue.md",
    "14-after-the-credits.md",
]


class NovelBookTests(unittest.TestCase):
    @staticmethod
    def chapter_text(name):
        return (CHAPTERS / name).read_text(encoding="utf-8").lower()

    def test_transparent_room_illustration_keeps_the_room_and_repaired_figure(self):
        spec = importlib.util.spec_from_file_location("novel", ROOT / "tools/build-novel-pdf.py")
        novel = importlib.util.module_from_spec(spec)
        try:
            spec.loader.exec_module(novel)
        except ImportError as error:
            self.skipTest(f"PDF build dependencies unavailable: {error}")
        from PIL import Image

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            art = root / "art/environments/campaign"
            (art / "masters").mkdir(parents=True)
            (art / "layers").mkdir()
            cache = root / "cache"
            cache.mkdir()
            Image.new("RGB", (40, 40), (30, 60, 90)).save(art / "masters/room.png")
            layer = Image.new("RGBA", (40, 40), (255, 0, 0, 0))
            layer.paste((0, 100, 200, 255), (10, 10, 30, 30))
            layer.save(art / "layers/room-repaired.png")
            with patch.object(novel, "ROOT", root):
                uri = novel.optimize_image(
                    "art/environments/campaign/layers/room-repaired.png", cache, quality=100)
            with Image.open(unquote(urlparse(uri).path)) as result:
                for point, expected in [((2, 2), (30, 60, 90)), ((20, 20), (0, 100, 200))]:
                    self.assertTrue(all(abs(a - b) <= 2 for a, b in zip(result.getpixel(point), expected)),
                                    f"Incorrect illustration pixel at {point}: {result.getpixel(point)}")

    def test_all_fifteen_chapters_exist_and_follow_fiction_standards(self):
        actual = sorted(p.name for p in CHAPTERS.glob("*.md"))
        self.assertEqual(actual, EXPECTED_CHAPTERS)
        total_words = 0
        for name in EXPECTED_CHAPTERS:
            path = CHAPTERS / name
            raw = path.read_text(encoding="utf-8")
            with self.subTest(chapter=name):
                match = re.match(r"^---\n(.*?)\n---\n(.*)$", raw, flags=re.S)
                self.assertIsNotNone(match, f"Missing front matter in {name}")
                header, body = match.group(1), match.group(2)
                self.assertNotIn("\u2014", body, f"Em dash found in {name}")
                self.assertNotIn("--", body, f"Double hyphen found in {name}")
                self.assertNotRegex(body, r"\*\*[A-Z][^*]+:\*\*", f"Script speaker label in {name}")
                self.assertNotIn("*Goal:*", body)
                self.assertNotIn("*Where:*", body)
                # Every opener_art and inline art image must exist in art/
                opener = re.search(r"^opener_art:\s*(.+)$", header, flags=re.M)
                self.assertIsNotNone(opener, f"Missing opener_art in {name}")
                self.assertTrue((ROOT / opener.group(1).strip()).is_file(), opener.group(1))
                for img in re.findall(r"!\[[^\]]*\]\(([^)]+)\)", body):
                    self.assertTrue((ROOT / img.strip()).is_file(), f"Missing art {img} in {name}")
                total_words += len(body.split())
        self.assertGreaterEqual(total_words, 20000, "Novel should be full-length literary prose")

    def test_built_pdf_exists_and_contains_full_story(self):
        self.assertTrue(PDF_PATH.is_file(), "docs/Night-Nine.pdf must exist")
        self.assertGreater(PDF_PATH.stat().st_size, 5_000_000, "Illustrated PDF should include plates")
        self.assertLess(PDF_PATH.stat().st_size, 95_000_000, "PDF must stay under GitHub's 100 MB limit")
        try:
            from pypdf import PdfReader
        except ImportError:
            self.skipTest("pypdf not installed in system python")
        reader = PdfReader(str(PDF_PATH))
        self.assertGreaterEqual(len(reader.pages), 90)
        full_text = "\n".join((p.extract_text() or "") for p in reader.pages)
        lower_text = full_text.lower()
        self.assertIn("sepehr pakbaz", lower_text)
        self.assertIn("contents", lower_text)
        self.assertIn("cast of characters", lower_text)
        self.assertIn("concept art gallery", lower_text)
        self.assertIn("hello. we heard the singing.", lower_text)
        # Verify Table of Contents page numbers are strictly ascending and match real pages.
        toc_text = reader.pages[5].extract_text() or ""
        toc_nums = [
            int(m.group(1))
            for line in toc_text.splitlines()
            for m in [re.search(r"\b(\d{1,3})\s*$", line.strip())]
            if m
        ]
        self.assertEqual(len(toc_nums), 17, f"Expected 17 TOC entries, got {toc_nums}")
        self.assertEqual(toc_nums, sorted(toc_nums), f"TOC page numbers must ascend: {toc_nums}")
        self.assertGreater(toc_nums[-1], 100, f"TOC page numbers look wrong: {toc_nums}")
        self.assertEqual(len(set(toc_nums)), len(toc_nums), f"Duplicate TOC page numbers: {toc_nums}")
        # Regression: WeasyPrint ::first-letter float breaks chapter opening letters and detaches them.
        builder_src = (ROOT / "tools/build-novel-pdf.py").read_text(encoding="utf-8")
        self.assertNotIn("::first-letter", builder_src, "Do not use WeasyPrint float ::first-letter drop caps")
        for pg_num in toc_nums[:15]:
            lines = [l.strip() for l in (reader.pages[pg_num - 1].extract_text() or "").splitlines() if l.strip()]
            self.assertGreater(len(lines[0]), 1, f"Detached single-letter drop cap on page {pg_num}: {lines[:4]!r}")
        # Verify intact opening words on chapter opener pages (normalizing justified spaces)
        # and no Baskerville broken-small-caps mixed-case glitch like "MoM".
        norm = lambda pg: re.sub(r"\s+", " ", reader.pages[pg - 1].extract_text() or "")
        self.assertNotIn("font-variant: small-caps", builder_src, "Avoid broken system-font smcp glyphs")
        self.assertIn("bellwether is a fishing town", norm(toc_nums[0]).lower())
        self.assertIn("mom called me from the boat", norm(toc_nums[1]).lower())
        self.assertIn("nobody swam.", norm(toc_nums[2]).lower())
        self.assertNotIn("MoM", norm(toc_nums[1]))
        self.assertNotIn("*", full_text, "No raw markdown asterisks may leak into the rendered PDF")
        self.assertNotIn("vertical slit", full_text.lower(), "Wick is not a slit-eyed monster")
        self.assertIn("cc by-nc-sa 4.0", lower_text)
        self.assertIn("agpl-3.0-only", lower_text)
        self.assertNotIn("gpl-3.0-only", lower_text.replace("agpl-3.0-only", ""))

    def test_fleet_motive_private_order_and_meridian_truth_are_continuous(self):
        interlude = self.chapter_text("04-interlude-1.md")
        chapter_7 = self.chapter_text("09-chapter-7.md")
        chapter_8 = self.chapter_text("10-chapter-8.md")
        chapter_10 = self.chapter_text("12-chapter-10.md")

        self.assertIn("a home", interlude)
        self.assertIn("extend our reach", interlude)
        self.assertIn("doubted the engine", interlude)
        self.assertNotIn("reach two", interlude)

        for phrase in (
            "sealed private order",
            "nuclear weapons",
            "occupation",
            "never transmitted to the crew or the fleet",
            "impounded",
            "detained",
        ):
            self.assertIn(phrase, chapter_7)
        self.assertNotIn("reach two", chapter_7)
        self.assertIn("private order", chapter_8)
        self.assertIn("occupation threat", chapter_8)

        self.assertIn("reach two", chapter_10)
        self.assertIn("private order", chapter_10)
        self.assertIn("forbid any attack or occupation of earth", chapter_10)

    def test_choir_hearing_preserves_sequence_consent_and_local_jurisdiction(self):
        interlude = self.chapter_text("04-interlude-1.md")
        chapter_9 = self.chapter_text("11-chapter-9.md")
        chapter_10 = self.chapter_text("12-chapter-10.md")

        for phrase in (
            "pause a scan",
            "doors stay closed",
            "working record can be bound",
            "rule, not a limit of the equipment",
        ):
            self.assertIn(phrase, interlude)

        hold = chapter_9.index("hold the scan")
        verdict = chapter_9.index("this scan ends")
        release = chapter_9.index("wrist restraints opened")
        self.assertLess(hold, verdict)
        self.assertLess(verdict, release)
        for phrase in (
            "indexes the original",
            "binding is separate",
            "observation hatch remained closed",
            "before the scan began",
            "gus",
            "kelp croissant",
            "never consented to be anyone's source",
            "i choose separation",
            "gallery register",
            "no sleeper had consented",
            "source and echo were separate people",
            "no person could be imprisoned to sustain another",
            "every bed",
            "cannot restore what has already faded",
            "release did not depend on the echoes accepting",
            "our ruling binds this ship",
            "does not command the fleet",
        ):
            self.assertIn(phrase, chapter_9)

        self.assertIn("last binding through the shore relays", chapter_10)
        self.assertIn("nothing already lost had been restored", chapter_10)
        self.assertNotIn("reconcile saren", chapter_10)

    def test_false_engine_wick_translation_and_approved_art_are_bounded(self):
        interlude = self.chapter_text("04-interlude-1.md")
        chapter_7 = self.chapter_text("09-chapter-7.md")
        chapter_9 = self.chapter_text("11-chapter-9.md")
        chapter_10 = self.chapter_text("12-chapter-10.md")

        self.assertIn("i1_archive-fleet-purpose.webp", interlude)
        self.assertIn("c7_swap-sealed-order.webp", chapter_7)
        self.assertIn("choir-hearing/hold.png", chapter_9)
        self.assertIn("choir-hearing/verdict.png", chapter_9)
        self.assertIn("saren-hidden-plan/master.png", chapter_10)
        self.assertIn("art/novel/shore-binding/stephen.png", chapter_10)

        for phrase in (
            "control pattern",
            "neither test moved matter",
            "fresh, nonrepeating version",
            "through the ship's receiver",
            "holding position while it heard our report",
        ):
            self.assertIn(phrase, chapter_10)
        self.assertNotIn("demonstrated an engine", chapter_10)
        self.assertIn("suspension removed his command, not his freedom of movement", chapter_10)
        self.assertIn("slipped ashore during the gallery evacuation", chapter_10)

        self.assertIn("phrase boundaries, not the whole language", chapter_9)
        self.assertIn("seven survey names", chapter_9)
        self.assertIn("archive context", chapter_9)


if __name__ == "__main__":
    unittest.main()
