"""apps/mobile/tool/extract_exercise_drawings.py accepts only the known single-path drawings."""

import unittest
from pathlib import Path

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
extract = load_script("extract_exercise_drawings", ROOT / "apps/mobile/tool/extract_exercise_drawings.py")

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">'
PATH = '<path fill="#fff" fill-rule="evenodd" d="M1.5-2c3 4 5 6 7 8z"/>'
BOX = "0 0 512 512"


class ConvertTests(unittest.TestCase):
    def test_keeps_the_path_and_drops_size_and_color(self):
        self.assertEqual(
            f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{BOX}">'
            '<path fill-rule="evenodd" d="M1.5-2c3 4 5 6 7 8z"/></svg>\n',
            extract.convert(f"{HEAD}{PATH}</svg>", BOX),
        )

    def test_rejects_everything_else(self):
        cases = {
            "script": f"{HEAD}<script>alert(1)</script>{PATH}</svg>",
            "event handler": f"{HEAD}{PATH.replace('<path', '<path onload="x()"')}</svg>",
            "external reference": f'{HEAD}<image href="https://example.org/a.png"/></svg>',
            "second path": f"{HEAD}{PATH}{PATH}</svg>",
            "doctype": f"<!DOCTYPE svg>{HEAD}{PATH}</svg>",
            "markup in path data": f"{HEAD}{PATH.replace('M1.5', '&x;M1.5')}</svg>",
            "content after the drawing": f"{HEAD}{PATH}</svg><script/>",
        }
        for name, svg in cases.items():
            with self.subTest(name), self.assertRaises(ValueError):
                extract.convert(svg, BOX)


if __name__ == "__main__":
    unittest.main()
