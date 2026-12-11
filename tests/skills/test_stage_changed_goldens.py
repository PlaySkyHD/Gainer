"""scripts/stage_changed_goldens.py against a temporary Git repository (AC 3 of #598)."""

import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import stage_changed_goldens  # noqa: E402

GOLDENS = "apps/mobile/test/ui/training/goldens"


class StageChangedGoldensTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.repo = self.tmp / "repo"
        self.target = self.tmp / "staged"
        (self.repo / "apps/mobile").mkdir(parents=True)
        shutil.copyfile(ROOT / "apps/mobile/.gitignore", self.repo / "apps/mobile/.gitignore")
        self.git("init", "-q")
        self.write(f"{GOLDENS}/same.png", b"same")
        self.write(f"{GOLDENS}/changed.png", b"old")
        self.write(f"{GOLDENS}/deleted.png", b"gone")
        self.git("add", ".")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qm", "base")

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.repo, check=True, capture_output=True)

    def write(self, relative, data):
        path = self.repo / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def run_main(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = stage_changed_goldens.main([str(self.target)], root=self.repo)
        return code, out.getvalue().splitlines()

    def staged_files(self):
        return sorted(p.relative_to(self.target).as_posix() for p in self.target.rglob("*") if p.is_file())

    def test_copies_exactly_new_and_changed_goldens(self):
        self.write(f"{GOLDENS}/changed.png", b"new")
        self.write("apps/mobile/test/goldens/top.png", b"top")
        self.write("apps/mobile/test/ui/nutrition/goldens/added.png", b"added")
        (self.repo / f"{GOLDENS}/deleted.png").unlink()
        self.write("apps/mobile/test/zz_preview/ui/goldens/preview.png", b"preview")
        self.write("apps/mobile/test/ui/training/failures/x_isolatedDiff.png", b"diff")
        self.write("apps/mobile/test/ui/training/goldens/failures/y.png", b"diff")
        self.write("apps/mobile/test/ui/training/shot.png", b"not a golden")
        self.write("apps/mobile/assets/icon.png", b"asset")
        self.write(f"{GOLDENS}/notes.txt", b"text")

        code, printed = self.run_main()

        expected = [
            "test/goldens/top.png",
            "test/ui/nutrition/goldens/added.png",
            "test/ui/training/goldens/changed.png",
        ]
        self.assertEqual(0, code)
        self.assertEqual(expected, printed)
        self.assertEqual(expected, self.staged_files())
        self.assertEqual(b"new", (self.target / "test/ui/training/goldens/changed.png").read_bytes())

    def test_no_changes_leaves_empty_target(self):
        code, printed = self.run_main()

        self.assertEqual(0, code)
        self.assertEqual([], printed)
        self.assertTrue(self.target.is_dir())
        self.assertEqual([], self.staged_files())

    def test_requires_exactly_one_argument(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            code = stage_changed_goldens.main([], root=self.repo)
        self.assertEqual(2, code)
        self.assertIn("usage", err.getvalue())

    def test_rejects_target_outside_allowed_directories(self):
        outside = "/proc/self/goldens"
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            code = stage_changed_goldens.main([outside], root=self.repo)
        self.assertEqual(2, code)
        self.assertIn("outside", err.getvalue())
        self.assertFalse(os.path.exists(outside))

    def test_accepts_target_below_runner_temp(self):
        runner_temp = self.tmp / "runner"
        runner_temp.mkdir()
        previous = os.environ.get("RUNNER_TEMP")
        os.environ["RUNNER_TEMP"] = str(runner_temp)
        self.addCleanup(self.restore_runner_temp, previous)
        target = runner_temp / "goldens"

        self.assertEqual(Path(os.path.realpath(target)), stage_changed_goldens.safe_target(str(target)))

    @staticmethod
    def restore_runner_temp(previous):
        if previous is None:
            os.environ.pop("RUNNER_TEMP", None)
        else:
            os.environ["RUNNER_TEMP"] = previous


if __name__ == "__main__":
    unittest.main()
