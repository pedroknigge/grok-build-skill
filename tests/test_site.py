#!/usr/bin/env python3
"""Validate the static GitHub Pages site under site/."""
from __future__ import annotations

import json
import re
import struct
import unittest
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "site"
CANONICAL = "https://pedroknigge.github.io/grok-build-skill/"
INSTALL = (
    "curl -fsSL https://raw.githubusercontent.com/pedroknigge/"
    "grok-build-skill/main/install.sh | bash"
)
SKILL_VERSION = "3.3"
SKILL_DATE = "2026-10-01"
PAGE_DATE = "2027-01-02"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def visible_text(html: str) -> str:
    text = re.sub(r"<script\b[^>]*>.*?</script>", " ", html, flags=re.I | re.S)
    text = re.sub(r"<style\b[^>]*>.*?</style>", " ", text, flags=re.I | re.S)
    text = re.sub(r"<wbr\s*/?>", "", text, flags=re.I)
    text = re.sub(r"<[^>]+>", " ", text)
    text = (
        text.replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", '"')
        .replace("&#39;", "'")
    )
    return re.sub(r"\s+", " ", text).strip()


class PageParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.ids: list[str] = []
        self.links: list[tuple[str, str]] = []
        self.metas: list[dict[str, str]] = []
        self.links_rel: list[dict[str, str]] = []
        self.headings: list[tuple[str, str]] = []
        self.json_ld: list[str] = []
        self.faq: list[tuple[str, str]] = []
        self._in_script_ld = False
        self._script_buf: list[str] = []
        self._heading: str | None = None
        self._heading_buf: list[str] = []
        self._in_faq = False
        self._in_details = False
        self._in_summary = False
        self._in_answer = False
        self._summary_buf: list[str] = []
        self._answer_buf: list[str] = []
        self.images: list[dict[str, str]] = []
        self.has_h1 = 0
        self.landmarks = {"header": 0, "nav": 0, "main": 0, "footer": 0}
        self.has_skip = False
        self.html_lang = ""
        self.title = ""
        self._in_title = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        ad = {k: (v or "") for k, v in attrs}
        if tag == "html":
            self.html_lang = ad.get("lang", "")
        if tag in self.landmarks:
            self.landmarks[tag] += 1
        if tag == "a" and ad.get("href") == "#content":
            self.has_skip = True
        if "id" in ad:
            self.ids.append(ad["id"])
            if ad["id"] == "faq":
                self._in_faq = True
        if self._in_faq and tag == "details":
            self._in_details = True
        if tag in ("a", "link") and "href" in ad:
            self.links.append((tag, ad["href"]))
        if tag in ("img", "script", "source") and "src" in ad:
            self.links.append((tag, ad["src"]))
        if tag == "meta":
            self.metas.append(ad)
        if tag == "link":
            self.links_rel.append(ad)
        if tag in ("h1", "h2", "h3"):
            self._heading = tag
            self._heading_buf = []
            if tag == "h1":
                self.has_h1 += 1
        if tag == "img":
            self.images.append(ad)
        if tag == "script" and ad.get("type") == "application/ld+json":
            self._in_script_ld = True
            self._script_buf = []
        if tag == "title":
            self._in_title = True
        if self._in_faq and tag == "summary":
            self._in_summary = True
            self._summary_buf = []
        if self._in_details and tag == "p":
            self._in_answer = True
            self._answer_buf = []

    def handle_endtag(self, tag: str) -> None:
        if tag == "script" and self._in_script_ld:
            self.json_ld.append("".join(self._script_buf))
            self._in_script_ld = False
        if tag == "title":
            self._in_title = False
        if tag in ("h1", "h2", "h3") and self._heading == tag:
            self.headings.append((tag, "".join(self._heading_buf).strip()))
            self._heading = None
        if tag == "summary" and self._in_summary:
            question = re.sub(r"\s+", " ", "".join(self._summary_buf)).strip()
            self.faq.append((question, ""))
            self._in_summary = False
        if tag == "p" and self._in_answer:
            answer = re.sub(r"\s+", " ", "".join(self._answer_buf)).strip()
            if self.faq:
                q, _ = self.faq[-1]
                self.faq[-1] = (q, answer)
            self._in_answer = False
        if tag == "details":
            self._in_details = False
        if tag == "section" and self._in_faq:
            self._in_faq = False

    def handle_data(self, data: str) -> None:
        if self._in_script_ld:
            self._script_buf.append(data)
        if self._in_title:
            self.title += data
        if self._heading:
            self._heading_buf.append(data)
        if self._in_summary:
            self._summary_buf.append(data)
        if self._in_answer:
            self._answer_buf.append(data)


def png_size(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(f"{path} is not a PNG")
    length, chunk = struct.unpack(">I4s", data[8:16])
    if chunk != b"IHDR" or length != 13:
        raise AssertionError("PNG missing IHDR")
    width, height = struct.unpack(">II", data[16:24])
    return width, height


class SiteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.html = read(SITE / "index.html")
        cls.page = PageParser()
        cls.page.feed(cls.html)
        cls.llms = read(SITE / "llms.txt")
        cls.llms_full = read(SITE / "llms-full.txt")
        cls.readme = read(ROOT / "README.md")

    def test_required_files_exist(self) -> None:
        for rel in (
            "index.html",
            "assets/styles.css",
            "assets/favicon.svg",
            "assets/og.png",
            "assets/main.js",
            "sitemap.xml",
            "robots.txt",
            "llms.txt",
            "llms-full.txt",
        ):
            self.assertTrue((SITE / rel).is_file(), rel)

    def test_head_metadata(self) -> None:
        self.assertEqual(self.page.html_lang, "en")
        self.assertIn('<meta charset="utf-8">', self.html)
        self.assertIn('name="viewport"', self.html)
        self.assertEqual(
            self.page.title.strip(),
            "grok-build skill — Run Grok Build CLI headless from AI agents",
        )
        desc = next(m["content"] for m in self.page.metas if m.get("name") == "description")
        self.assertGreaterEqual(len(desc), 120)
        self.assertLessEqual(len(desc), 160)
        robots = next(m["content"] for m in self.page.metas if m.get("name") == "robots")
        self.assertIn("index", robots)
        self.assertIn("follow", robots)
        canonical = next(l["href"] for l in self.page.links_rel if l.get("rel") == "canonical")
        self.assertEqual(canonical, CANONICAL)
        icon = next(l for l in self.page.links_rel if l.get("rel") == "icon")
        self.assertEqual(icon.get("href"), "assets/favicon.svg")
        alt = next(l for l in self.page.links_rel if l.get("rel") == "alternate")
        self.assertEqual(alt.get("href"), "llms.txt")
        og = {m.get("property"): m.get("content") for m in self.page.metas if m.get("property")}
        self.assertEqual(og.get("og:url"), CANONICAL)
        self.assertEqual(og.get("og:image"), CANONICAL + "assets/og.png")
        self.assertEqual(og.get("og:image:width"), "1200")
        self.assertEqual(og.get("og:image:height"), "630")
        self.assertTrue(og.get("og:image:alt"))
        twitter = {m.get("name"): m.get("content") for m in self.page.metas if m.get("name")}
        self.assertEqual(twitter.get("twitter:card"), "summary_large_image")
        self.assertEqual(twitter.get("twitter:image"), CANONICAL + "assets/og.png")
        self.assertTrue(twitter.get("twitter:image:alt"))

    def test_json_ld_parses_and_faq_matches(self) -> None:
        self.assertTrue(self.page.json_ld)
        graph = None
        for block in self.page.json_ld:
            data = json.loads(block)
            if "@graph" in data:
                graph = data["@graph"]
        self.assertIsNotNone(graph)
        types = []
        faq = None
        software = None
        for node in graph:
            t = node.get("@type")
            types.extend(t if isinstance(t, list) else [t])
            if t == "FAQPage" or (isinstance(t, list) and "FAQPage" in t):
                faq = node
            if isinstance(t, list) and "SoftwareApplication" in t:
                software = node
        self.assertIn("WebSite", types)
        self.assertIn("WebPage", types)
        self.assertIn("SoftwareApplication", types)
        self.assertIn("SoftwareSourceCode", types)
        self.assertIn("FAQPage", types)
        self.assertEqual(software["softwareVersion"], SKILL_VERSION)
        self.assertNotIn("aggregateRating", json.dumps(graph))
        visible = {q: a for q, a in self.page.faq}
        self.assertGreaterEqual(len(visible), 5)
        for item in faq["mainEntity"]:
            q = item["name"]
            a = item["acceptedAnswer"]["text"]
            self.assertIn(q, visible)
            self.assertEqual(visible[q], a)

    def test_semantics_and_relative_paths(self) -> None:
        self.assertEqual(self.page.has_h1, 1)
        self.assertTrue(self.page.has_skip)
        for name, count in self.page.landmarks.items():
            self.assertGreaterEqual(count, 1, name)
        self.assertEqual(len(self.page.ids), len(set(self.page.ids)))
        order = [level for level, _ in self.page.headings]
        self.assertEqual(order[0], "h1")
        prev = 1
        for level, _ in self.page.headings:
            n = int(level[1])
            self.assertLessEqual(n, prev + 1)
            prev = n
        for _, href in self.page.links:
            self.assertFalse(href.startswith("/"), href)
            self.assertNotIn('href="/', self.html)
        self.assertNotRegex(self.html, r'(?:href|src)="/')

    def test_local_links_assets_and_fragments(self) -> None:
        ids = set(self.page.ids)
        for _, href in self.page.links:
            if href.startswith("https://") or href.startswith("mailto:"):
                continue
            if href.startswith("#"):
                self.assertIn(href[1:], ids, href)
                continue
            parsed = urlparse(href)
            target = unquote(parsed.path)
            if target in ("", "./"):
                path = SITE / "index.html"
            else:
                path = SITE / target
            self.assertTrue(path.is_file(), href)
            if parsed.fragment:
                self.assertIn(parsed.fragment, ids, href)

    def test_sitemap_robots_llms(self) -> None:
        tree = ET.parse(SITE / "sitemap.xml")
        ns = {"sm": "http://www.sitemaps.org/schemas/sitemap/0.9"}
        locs = [el.text for el in tree.findall("sm:url/sm:loc", ns)]
        self.assertEqual(locs, [CANONICAL])
        lastmods = [el.text for el in tree.findall("sm:url/sm:lastmod", ns)]
        self.assertEqual(lastmods, [PAGE_DATE])
        robots = read(SITE / "robots.txt")
        self.assertIn("Sitemap: https://pedroknigge.github.io/grok-build-skill/sitemap.xml", robots)
        self.assertNotRegex(robots, r"(?im)^Disallow:\s*/\s*$")
        self.assertTrue(self.llms.startswith("# grok-build skill\n"))
        self.assertRegex(self.llms, r"^# .+\n\n> ")
        self.assertTrue((SITE / "llms-full.txt").is_file())
        self.assertIn(INSTALL, self.llms)
        self.assertIn(INSTALL, self.llms_full)

    def test_og_png(self) -> None:
        path = SITE / "assets" / "og.png"
        self.assertEqual(png_size(path), (1200, 630))
        self.assertLess(path.stat().st_size, 300 * 1024)

    def test_versions_and_install_are_consistent(self) -> None:
        skill = read(ROOT / "skills" / "grok-build" / "SKILL.md")
        changelog = read(ROOT / "CHANGELOG.md")
        self.assertIn(f'version: "{SKILL_VERSION}"', skill)
        self.assertIn(f"## v{SKILL_VERSION} — {SKILL_DATE}", changelog)
        self.assertIn("## Unreleased — 2027-01-02", changelog)
        self.assertIn("## Unreleased — 2027-01-01", changelog)
        self.assertIn(INSTALL, self.readme)
        self.assertIn(INSTALL, visible_text(self.html))
        for text in (self.html, self.llms, self.llms_full):
            self.assertIn(SKILL_VERSION, text)
            self.assertIn(SKILL_DATE, text)
            self.assertIn("v3.2.0", text)
            self.assertIn("1.0.48", text)
        self.assertIn(f'"softwareVersion": "{SKILL_VERSION}"', self.html)
        self.assertIn(f'"dateModified": "{PAGE_DATE}"', self.html)
        initial = (
            (SITE / "index.html").stat().st_size
            + (SITE / "assets" / "styles.css").stat().st_size
            + (SITE / "assets" / "main.js").stat().st_size
        )
        self.assertLess(initial, 300 * 1024)

    def test_definition_word_count(self) -> None:
        match = re.search(r'id="definition">(.*?)</blockquote>', self.html, re.S)
        self.assertIsNotNone(match)
        words = visible_text(match.group(1)).split()
        self.assertGreaterEqual(len(words), 40)
        self.assertLessEqual(len(words), 70)

    def test_site_is_not_part_of_skill_package(self) -> None:
        install = read(ROOT / "install.sh")
        self.assertNotIn("site/", install)
        self.assertIn('SKILL_REL="skills/grok-build"', install)


if __name__ == "__main__":
    unittest.main()
