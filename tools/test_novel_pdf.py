#!/usr/bin/env python3
"""Verify the Night Nine illustrated novel sources and built PDF."""

import re
import unittest
from pathlib import Path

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


if __name__ == "__main__":
    unittest.main()
