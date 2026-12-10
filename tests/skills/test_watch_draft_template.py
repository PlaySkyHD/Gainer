"""Watch drafts start from a maintained template that refinement-readiness points to."""
from dataclasses import dataclass, field
from html.parser import HTMLParser
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
TEMPLATE_REF = "apple-design/references/watch-draft.html"
TEMPLATE = READINESS.parent / TEMPLATE_REF
ENCODING = "utf-8"
STYLE = "style"

BULLET_START = "- Bei UI-Entscheidungen"
DRAFT_CLAUSE = (
    "(eigenständige HTML-Seite oder Bild, keine ASCII-Vorschau; "
    f"für Apple-Watch-Ansichten die Vorlage `{TEMPLATE_REF}` kopieren)"
)

WATCH_TOKENS = {
    "--w-bg": "#000",
    "--w-text": "#fff",
    "--w-sec": "#9a9aa0",
    "--w-ter": "#5c5c62",
    "--w-fill": "#1f1f22",
    "--w-tint": "#3ddc97",
    "--w-tint-ink": "#00160d",
    "--w-end": "#ff453a",
    "--w-end-fill": "#3a1412",
    "--w-heart": "#ff375f",
    "--w-warn": "#ffd60a",
    "--z1": "#7d8a99",
    "--z2": "#4aa3ff",
    "--z3": "#3ddc97",
    "--z4": "#ff9f0a",
    "--z5": "#ff453a",
}
REQUIRED_SELECTORS = (
    ".watch", ".top", ".name", ".clock", ".dots", ".dot.done", ".dot.now", ".main", ".kicker",
    ".hero", ".sub", ".fields", ".field", ".field.focus", ".btn.primary", ".btn.plain", ".btn.end",
    ".btn.idle", ".foot", ".banner", ".pager", ".band", ".aod",
)
WATCH_FRAME = {"width": "200px", "height": "244px", "border-radius": "44px", "border": "6px solid #2c2c2e"}
EXAMPLE_TITLES = ["1 · Satz bereit", "2 · Cardio läuft"]
COMMENT_NEEDLES = (
    "diese Datei kopieren",
    "Klassen nicht neu erfinden",
    "--screenshot=",
    "--window-size=1400,",
    "file://",
    "nur das Fenster",
)


@dataclass
class Figure:
    watches: int = 0
    captions: int = 0
    titles: list = field(default_factory=list)


class TemplateParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.comments = []
        self.tags = []
        self.style = []
        self.figures = []
        self._in_style = False
        self._figure = None
        self._in_caption = False
        self._caption_strong = None

    def handle_comment(self, data):
        self.comments.append(data)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        self.tags.append((tag, attrs))
        classes = (attrs.get("class") or "").split()
        if tag == STYLE:
            self._in_style = True
        elif tag == "figure":
            self._figure = Figure()
            self.figures.append(self._figure)
        elif self._figure is not None:
            self._figure.watches += "watch" in classes
            if tag == "figcaption":
                self._in_caption = True
                self._figure.captions += 1
            elif self._in_caption and tag == "strong" and not self._figure.titles:
                self._caption_strong = []

    def handle_endtag(self, tag):
        if tag == STYLE:
            self._in_style = False
        elif tag == "figure":
            self._figure = None
        elif tag == "figcaption":
            self._in_caption = False
        elif tag == "strong" and self._caption_strong is not None:
            self._figure.titles.append("".join(self._caption_strong).strip())
            self._caption_strong = None

    def handle_data(self, data):
        if self._in_style:
            self.style.append(data)
        if self._caption_strong is not None:
            self._caption_strong.append(data)


def declarations(block):
    result = {}
    for part in block.split(";"):
        name, sep, value = part.partition(":")
        if sep:
            result[name.strip()] = value.strip()
    return result


class WatchDraftTemplateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = TEMPLATE.read_text(encoding=ENCODING)
        cls.parser = TemplateParser()
        cls.parser.feed(cls.text)
        cls.parser.close()
        css = "".join(cls.parser.style)
        cls.css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
        cls.selectors = [s.strip() for chunk in re.findall(r"([^{}]+)\{", cls.css) for s in chunk.split(",")]
        cls.css_classes = {name for s in cls.selectors for name in re.findall(r"\.([\w-]+)", s)}

    def test_starts_with_doctype_and_instruction_comment(self):
        self.assertTrue(self.text.lower().startswith("<!doctype html>\n"))
        self.assertTrue(self.text.splitlines()[1].startswith("<!--"), "instruction comment must open in line 2")
        self.assertTrue(self.parser.comments, "instruction comment missing")
        comment = self.parser.comments[0]
        for needle in COMMENT_NEEDLES:
            with self.subTest(needle=needle):
                self.assertIn(needle, comment)

    def test_opens_without_external_files(self):
        for tag, attrs in self.parser.tags:
            with self.subTest(tag=tag):
                self.assertNotIn(tag, ("script", "link", "img", "iframe"))
                self.assertFalse({"src", "href", STYLE} & attrs.keys())
        self.assertNotIn("url(", self.css)
        self.assertNotIn("@import", self.css)

    def test_root_holds_watch_tokens_and_page_has_dark_mode(self):
        root = re.search(r":root\s*\{([^}]*)\}", self.css)
        self.assertIsNotNone(root, ":root block missing")
        tokens = declarations(root.group(1))
        for name, value in WATCH_TOKENS.items():
            with self.subTest(token=name):
                self.assertEqual(tokens.get(name), value)
        self.assertIn("@media (prefers-color-scheme: dark)", self.css)
        self.assertIn(':root[data-theme="dark"]', self.selectors)

    def test_watch_frame_geometry(self):
        frame = re.search(r"(?:^|\})\s*\.watch\s*\{([^}]*)\}", self.css)
        self.assertIsNotNone(frame, ".watch rule missing")
        rule = declarations(frame.group(1))
        for name, value in WATCH_FRAME.items():
            with self.subTest(property=name):
                self.assertEqual(rule.get(name), value)

    def test_css_defines_named_classes(self):
        joined = "\n".join(self.selectors)
        for selector in REQUIRED_SELECTORS:
            with self.subTest(selector=selector):
                self.assertRegex(joined, re.escape(selector) + r"(?![\w-])")

    def test_markup_uses_only_defined_classes(self):
        used = {name for _, attrs in self.parser.tags for name in (attrs.get("class") or "").split()}
        self.assertEqual(used - self.css_classes, set())

    def test_two_example_views_with_captions(self):
        figures = self.parser.figures
        self.assertEqual([f.titles for f in figures], [[title] for title in EXAMPLE_TITLES])
        for figure in figures:
            with self.subTest(title=figure.titles):
                self.assertEqual(figure.watches, 1)
                self.assertEqual(figure.captions, 1)


class RefinementReadinessWatchTemplateTests(unittest.TestCase):
    def test_visual_draft_clause_points_to_template(self):
        text = READINESS.read_text(encoding=ENCODING)
        bullets = [line for line in text.splitlines() if line.startswith(BULLET_START)]
        self.assertEqual(len(bullets), 1, f"expected one bullet starting with {BULLET_START!r}")
        self.assertIn(DRAFT_CLAUSE, bullets[0])
        self.assertTrue(TEMPLATE.is_file(), f"{TEMPLATE_REF} must resolve next to refinement-readiness.md")


if __name__ == "__main__":
    unittest.main()
