"""apps/mobile/tool/merge_lcov.py merges the LCOV reports of the sharded app coverage run."""
import importlib.util
import io
from contextlib import redirect_stderr
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("merge_lcov", ROOT / "apps/mobile/tool/merge_lcov.py")
merge_lcov = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(merge_lcov)

MAIN_DART = "lib/main.dart"
SHARD_ONE = "SF:lib/main.dart\nDA:1,1\nDA:2,0\nLF:2\nLH:1\nend_of_record\n"
SHARD_TWO = "SF:lib/main.dart\nDA:2,3\nDA:3,0\nLF:2\nLH:1\nend_of_record\nSF:lib/a.dart\nDA:5,0\nLF:1\nLH:0\nend_of_record\n"


class MergeTests(unittest.TestCase):
    def test_adds_hits_per_line_across_reports(self):
        merged = merge_lcov.merge([SHARD_ONE, SHARD_TWO])
        self.assertEqual({1: 1, 2: 3, 3: 0}, merged[MAIN_DART])
        self.assertEqual({5: 0}, merged["lib/a.dart"])

    def test_render_lists_each_file_once_with_summaries(self):
        rendered = merge_lcov.render(merge_lcov.merge([SHARD_ONE, SHARD_TWO]))
        self.assertEqual(
            "SF:lib/a.dart\nDA:5,0\nLF:1\nLH:0\nend_of_record\n"
            "SF:lib/main.dart\nDA:1,1\nDA:2,3\nDA:3,0\nLF:3\nLH:2\nend_of_record\n",
            rendered,
        )

    def test_accepts_checksum_field(self):
        self.assertEqual({7: 2}, merge_lcov.merge(["SF:lib/b.dart\nDA:7,2,abc\nend_of_record\n"])["lib/b.dart"])

    def test_rejects_unsupported_records(self):
        report = "SF:lib/b.dart\nBRDA:1,0,0,1\nend_of_record\n"
        with self.assertRaisesRegex(merge_lcov.LcovError, "unsupported record"):
            merge_lcov.merge([report])

    def test_rejects_broken_structure(self):
        cases = {
            "missing end_of_record": "SF:lib/b.dart\nDA:1,1\n",
            "SF before end_of_record": "SF:lib/b.dart\nSF:lib/c.dart\nend_of_record\n",
            "end_of_record without SF": "end_of_record\n",
            "outside a source file": "DA:1,1\n",
            "invalid line record": "SF:lib/b.dart\nDA:x,1\nend_of_record\n",
        }
        for message, report in cases.items():
            with self.subTest(message), self.assertRaisesRegex(merge_lcov.LcovError, message):
                merge_lcov.merge([report])


class MainTests(unittest.TestCase):
    def run_main(self, reports):
        with tempfile.TemporaryDirectory() as directory:
            paths = []
            for index, report in enumerate(reports):
                path = Path(directory) / f"shard-{index}.info"
                path.write_text(report, encoding="utf-8")
                paths.append(str(path))
            output = Path(directory) / "merged/lcov.info"
            stderr = io.StringIO()
            with redirect_stderr(stderr):
                code = merge_lcov.main(["--output", str(output), *paths])
            written = output.read_text(encoding="utf-8") if output.exists() else None
        return code, written, stderr.getvalue()

    def test_writes_merged_report(self):
        code, written, _ = self.run_main([SHARD_ONE, SHARD_TWO])
        self.assertEqual(0, code)
        self.assertIn("SF:lib/main.dart\nDA:1,1\nDA:2,3\nDA:3,0\nLF:3\nLH:2\nend_of_record\n", written)

    def test_fails_without_source_files(self):
        code, written, errors = self.run_main([""])
        self.assertEqual(1, code)
        self.assertIsNone(written)
        self.assertIn("no source files", errors)

    def test_fails_on_invalid_report(self):
        code, written, errors = self.run_main(["DA:1,1\n"])
        self.assertEqual(1, code)
        self.assertIsNone(written)
        self.assertIn("LCOV merge failed", errors)


if __name__ == "__main__":
    unittest.main()
