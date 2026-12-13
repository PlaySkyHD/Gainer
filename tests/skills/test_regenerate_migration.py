"""Offline checks for scripts/regenerate_migration.py with simulated git and dotnet commands."""

import contextlib
import io
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
regen = load_script("regenerate_migration", ROOT / "scripts/regenerate_migration.py")

NAME = "AddThing"
UP_DOWN = "public partial class AddThing : Migration\n{\n    // Up and Down\n}\n"
DESIGNER = '[Migration("{stamp}_AddThing")]\npartial class AddThing\n{{\n    // model {model}\n}}\n'
BASE_SNAPSHOT = "﻿// snapshot from base\n"


class FakeCommands:
    """Answers git and dotnet calls; `migrations add` writes a new pair with a later timestamp."""

    def __init__(self, repo, base_listing="", new_up_down=UP_DOWN, add_files=True):
        self.repo = Path(repo)
        self.base_listing = base_listing
        self.new_up_down = new_up_down
        self.add_files = add_files
        self.calls = []

    def __call__(self, args):
        self.calls.append(args)
        if args[:2] == ["git", "ls-tree"]:
            return self.base_listing
        if args[:2] == ["git", "show"]:
            return BASE_SNAPSHOT
        if args[1:4] == ["ef", "migrations", "add"] and self.add_files:
            directory = self.repo / regen.MIGRATIONS_DIR
            (directory / f"20261202090000_{NAME}.cs").write_text(self.new_up_down, encoding="utf-8")
            (directory / f"20261202090000_{NAME}.Designer.cs").write_text(
                DESIGNER.format(stamp="20261202090000", model="new"), encoding="utf-8"
            )
        return ""


class RegenerateMigrationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.repo = Path(self.temp.name)
        self.directory = self.repo / regen.MIGRATIONS_DIR
        self.directory.mkdir(parents=True)
        make_temp = tempfile.mkdtemp
        backups = patch.object(
            regen.tempfile, "mkdtemp", side_effect=lambda prefix: make_temp(prefix=prefix, dir=self.temp.name)
        )
        backups.start()
        self.addCleanup(backups.stop)
        (self.repo / regen.SNAPSHOT).write_text("// snapshot with own migration\n", encoding="utf-8")
        (self.directory / f"20261130080000_{NAME}.cs").write_text(UP_DOWN, encoding="utf-8")
        (self.directory / f"20261130080000_{NAME}.Designer.cs").write_text(
            DESIGNER.format(stamp="20261130080000", model="old"), encoding="utf-8"
        )
        (self.directory / "20261130070000_AddOtherThing.cs").write_text("other", encoding="utf-8")

    def tearDown(self):
        self.temp.cleanup()

    def names(self):
        return sorted(path.name for path in self.directory.iterdir())

    def test_finds_only_the_named_pair_up_down_first(self):
        files = regen.migration_files(self.directory, NAME)
        self.assertEqual(
            [f"20261130080000_{NAME}.cs", f"20261130080000_{NAME}.Designer.cs"], [path.name for path in files]
        )
        self.assertEqual([], regen.migration_files(self.directory, "Thing"))

    def test_identical_migration_is_reported_and_old_pair_replaced(self):
        commands = FakeCommands(self.repo)
        out = io.StringIO()

        self.assertEqual(0, regen.regenerate(self.repo, NAME, "origin/main", commands, out))

        self.assertIn(f"MIGRATION IDENTICAL: {regen.MIGRATIONS_DIR}/20261202090000_{NAME}.cs", out.getvalue())
        self.assertNotIn(f"20261130080000_{NAME}.cs", self.names())
        self.assertEqual(BASE_SNAPSHOT, (self.repo / regen.SNAPSHOT).read_text(encoding="utf-8"))
        self.assertIn(["git", "show", f"origin/main:{regen.SNAPSHOT}"], commands.calls)
        self.assertIn(["dotnet", "tool", "restore"], commands.calls)
        self.assertEqual(
            [
                "dotnet",
                "format",
                regen.PROJECT_FILE,
                "--include",
                f"{regen.MIGRATIONS_DIR}/20261202090000_{NAME}.cs",
                f"{regen.MIGRATIONS_DIR}/20261202090000_{NAME}.Designer.cs",
                regen.SNAPSHOT,
            ],
            commands.calls[-1],
        )
        backup_line = next(line for line in out.getvalue().splitlines() if line.startswith("Backup"))
        backup_dir = Path(backup_line.split(": ", 1)[1])
        self.assertEqual(UP_DOWN, (backup_dir / f"20261130080000_{NAME}.cs").read_text(encoding="utf-8"))

    def test_changed_up_down_prints_diff_and_fails(self):
        commands = FakeCommands(self.repo, new_up_down=UP_DOWN.replace("Up and Down", "Up only"))
        out = io.StringIO()

        self.assertEqual(1, regen.regenerate(self.repo, NAME, "origin/main", commands, out))

        self.assertIn("-    // Up and Down", out.getvalue())
        self.assertIn("+    // Up only", out.getvalue())
        self.assertIn("MIGRATION CHANGED", out.getvalue())

    def test_timestamps_are_ignored_in_comparison(self):
        self.assertEqual([], regen.migration_diff('Id("20261130080000_AddThing")', 'Id("20261202090000_AddThing")'))

    def test_stops_before_changes_when_base_already_has_the_migration(self):
        listing = f"{regen.MIGRATIONS_DIR}/20261130080000_{NAME}.cs\n"
        commands = FakeCommands(self.repo, base_listing=listing)
        before = self.names()

        with self.assertRaisesRegex(regen.RegenerateError, "already contains"):
            regen.regenerate(self.repo, NAME, "origin/main", commands, io.StringIO())

        self.assertEqual(before, self.names())
        self.assertEqual(1, len(commands.calls))

    def test_missing_migration_stops_before_changes(self):
        commands, out = FakeCommands(self.repo), io.StringIO()
        with self.assertRaisesRegex(regen.RegenerateError, "found: none"):
            regen.regenerate(self.repo, "Unknown", "origin/main", commands, out)
        self.assertIn(f"20261130080000_{NAME}.cs", self.names())

    def test_missing_new_files_after_ef_is_an_error(self):
        commands = FakeCommands(self.repo, add_files=False)
        with self.assertRaisesRegex(regen.RegenerateError, "after dotnet ef"):
            regen.regenerate(self.repo, NAME, "origin/main", commands, io.StringIO())

    def test_main_uses_default_base_and_maps_failures_to_exit_2(self):
        seen = {}

        def factory(repo):
            seen["repo"] = repo
            return FakeCommands(repo)

        stdout, stderr = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(stdout):
            self.assertEqual(0, regen.main(["--name", NAME], factory, lambda: str(self.repo)))
        self.assertIn("MIGRATION IDENTICAL", stdout.getvalue())
        self.assertEqual(str(self.repo), seen["repo"])

        def failing(_repo):
            def run(args):
                raise subprocess.CalledProcessError(1, args, "out", "err")

            return run

        with contextlib.redirect_stderr(stderr):
            self.assertEqual(2, regen.main(["--name", NAME], failing, lambda: str(self.repo)))
            self.assertEqual(2, regen.main(["--name", "Unknown"], factory, lambda: str(self.repo)))
        self.assertIn("git ls-tree", stderr.getvalue())
        self.assertIn("found: none", stderr.getvalue())


if __name__ == "__main__":
    unittest.main()
