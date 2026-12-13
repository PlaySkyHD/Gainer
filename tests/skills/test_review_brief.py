"""Review brief script of the code-review skill: instruction matching and end-to-end output in a temporary repository."""

import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".agents/skills/code-review/scripts/review_brief.py"
sys.path.insert(0, str(SCRIPT.parent))
import review_brief  # noqa: E402

GIT_ENV = {
    "GIT_AUTHOR_NAME": "Test",
    "GIT_AUTHOR_EMAIL": "test@example.invalid",
    "GIT_COMMITTER_NAME": "Test",
    "GIT_COMMITTER_EMAIL": "test@example.invalid",
    "GIT_CONFIG_GLOBAL": os.devnull,
    "GIT_CONFIG_NOSYSTEM": "1",
}
SKILL_FILE = ".agents/skills/x/SKILL.md"
DART_FILE = "apps/mobile/lib/a.dart"
PRIOR = "--prior"
LOW = "low"
MEDIUM = "medium"


def names(paths):
    return {Path(path).name for path in paths}


def cli_args(base, head, level):
    return ["--base", base, "--head", head, "--level", level]


class InstructionMatchingTests(unittest.TestCase):
    """Matching against the real .agents/instructions of this repository."""

    def required(self, changed):
        return names(review_brief.required_instructions(ROOT, changed))

    def test_skill_and_mobile_files_select_their_instructions(self):
        required = self.required([SKILL_FILE, DART_FILE])
        self.assertLessEqual(
            {
                "agent-config.instructions.md",
                "mobile.instructions.md",
                "code-review.instructions.md",
                "security.instructions.md",
            },
            required,
        )
        self.assertTrue(required.isdisjoint({"backend.instructions.md", "ios.instructions.md", "sync.instructions.md"}))

    def test_backend_globs_match_nested_and_top_level_sources(self):
        self.assertIn("backend.instructions.md", self.required(["src/Gainer.Api/X.cs"]))
        self.assertIn("backend.instructions.md", self.required(["src/a.cs"]))

    def test_single_star_does_not_cross_directories(self):
        self.assertTrue(review_brief.glob_regex("src/*.cs").match("src/a.cs"))
        self.assertFalse(review_brief.glob_regex("src/*.cs").match("src/b/a.cs"))

    def test_frontmatter_paths_with_and_without_quotes(self):
        text = (
            '---\ndescription: "x"\npaths:\n  - "apps/**"\n  - docs/*.md\nother: y\n---\n# Body\npaths:\n  - "z/**"\n'
        )
        self.assertEqual(review_brief.frontmatter_paths(text), ["apps/**", "docs/*.md"])

    def test_inline_list_gives_same_globs_as_block_list(self):
        inline = "---\ndescription: x\npaths: [\"apps/**\", 'docs/*.md' , ]\nother: y\n---\n"
        block = "---\ndescription: x\npaths:\n  - apps/**\n  - docs/*.md\n---\n"
        self.assertEqual(review_brief.frontmatter_paths(inline), ["apps/**", "docs/*.md"])
        self.assertEqual(review_brief.frontmatter_paths(inline), review_brief.frontmatter_paths(block))

    def test_unsupported_paths_value_fails(self):
        with self.assertRaisesRegex(review_brief.BriefError, "unsupported paths: value"):
            review_brief.frontmatter_paths("---\ndescription: x\npaths: foo\n---\n")

    def test_real_instructions_have_globs_or_none_and_a_rules_symlink(self):
        instructions = sorted((ROOT / review_brief.INSTRUCTIONS_DIR).glob("*.instructions.md"))
        self.assertTrue(instructions)
        for instruction in instructions:
            with self.subTest(instruction=instruction.name):
                globs = review_brief.frontmatter_paths(instruction.read_text(encoding="utf-8"))
                self.assertTrue(globs is None or len(globs) > 0, globs)
                if instruction.name == "code-review.instructions.md":
                    continue
                name = instruction.name.removesuffix(".instructions.md")
                link = ROOT / ".claude/rules" / f"{name}.md"
                self.assertTrue(link.is_symlink(), f"{link} is missing or not a symlink")
                self.assertEqual(os.readlink(link), f"../../.agents/instructions/{instruction.name}")

    def test_instruction_without_paths_has_none(self):
        self.assertIsNone(review_brief.frontmatter_paths("---\ndescription: 'x'\napplyTo: '**'\n---\n# Body\n"))


class ReviewBriefEndToEndTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name) / "repo"
        self.repo.mkdir()
        shutil.copytree(ROOT / ".agents/instructions", self.repo / ".agents/instructions")
        (self.repo / "CLAUDE.md").write_text("# x\n")
        (self.repo / ".claude").mkdir()
        (self.repo / ".claude/CLAUDE.md").write_text("# x\n")
        self.git("init", "-q", "-b", "main")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "base")
        self.base = self.git("rev-parse", "HEAD").strip()
        for path in (SKILL_FILE, DART_FILE):
            (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
            (self.repo / path).write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "head")
        self.head = self.git("rev-parse", "HEAD").strip()

    def git(self, *args):
        return subprocess.run(
            ["git", *args], cwd=self.repo, env={**os.environ, **GIT_ENV}, check=True, capture_output=True, text=True
        ).stdout

    def run_script(self, *args):
        """Run main in-process (measured by coverage) from inside the temporary repository."""
        stdout, stderr = io.StringIO(), io.StringIO()
        previous = os.getcwd()
        os.chdir(self.repo)
        self.addCleanup(os.chdir, previous)
        with (
            mock.patch.dict(os.environ, GIT_ENV),
            contextlib.redirect_stdout(stdout),
            contextlib.redirect_stderr(stderr),
        ):
            code = review_brief.main(list(args))
        os.chdir(previous)
        return types.SimpleNamespace(returncode=code, stdout=stdout.getvalue(), stderr=stderr.getvalue())

    def test_command_line_entry_point(self):
        env = {**os.environ, **GIT_ENV}
        result = subprocess.run(
            [sys.executable, str(SCRIPT), *cli_args(self.base, self.head, LOW)],
            cwd=self.repo,
            env=env,
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"Head: `{self.head}`", result.stdout)

    def brief(self, base, head, level, *extra):
        return self.run_script(*cli_args(base, head, level), *extra)

    def test_brief_names_shas_files_and_required_paths(self):
        result = self.brief("HEAD~1", "main", MEDIUM, "--issue", "736")
        self.assertEqual(result.returncode, 0, result.stderr)
        brief = result.stdout
        self.assertIn(f"Lies den vollständigen Diff `git diff {self.base} {self.head}`", brief)
        for path in (
            SKILL_FILE,
            DART_FILE,
            ".agents/instructions/agent-config.instructions.md",
            ".agents/instructions/mobile.instructions.md",
            ".agents/instructions/code-review.instructions.md",
            ".agents/instructions/security.instructions.md",
            "tools/openspec/node_modules/.bin/openspec",
        ):
            self.assertIn(path, brief)
        self.assertNotIn("backend.instructions.md", brief)
        self.assertIn("`AGENTS.md`: fehlt (geprüft)", brief)
        self.assertIn("`CLAUDE.md`: vorhanden", brief)
        self.assertIn("höchstens 5", brief)
        self.assertIn("#736", brief)

    def test_low_level_requires_reading_every_file_at_head(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"Lies jede Datei der Dateiliste am Head `{self.head}`", result.stdout)
        self.assertIn(f"gelesen am Head `{self.head}`", result.stdout)
        self.assertIn("höchstens 3", result.stdout)

    def test_rules_section_requires_active_read(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        rules = result.stdout.split("## Pflichtpfade", 1)[1].split("\n## ", 1)[0]
        for text in (
            "`cat <pfad>`",
            "`git ls-files <pfad>`",
            "`code-review.instructions.md` wird nie automatisch geladen",
            "Alle Pfade ohne den Vermerk „fehlt (geprüft)“ existieren",
            "ein pauschales „Regeln berücksichtigt“ genügt nicht",
        ):
            self.assertIn(text, rules)

    def test_tooling_section_names_markdown_exception(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        tooling = result.stdout.split("## Werkzeuge", 1)[1].split("\n## ", 1)[0]
        for text in ("Reine Markdown-Fragen", "git grep", "graphify query", "graphify update ."):
            self.assertIn(text, tooling)

    def test_prior_file_content_is_included(self):
        prior = Path(self.temp.name) / "prior.md"
        prior.write_text("Befund 1: behoben in abc\n")
        result = self.brief(self.base, self.head, LOW, PRIOR, str(prior))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("## Bisherige Befunde und Antworten", result.stdout)
        self.assertIn("Befund 1: behoben in abc", result.stdout)

    def test_deleted_file_is_marked(self):
        self.git("rm", "-q", DART_FILE)
        self.git("commit", "-q", "-m", "delete")
        result = self.brief(self.base, "HEAD", LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn(DART_FILE, result.stdout)
        self.git("commit", "-q", "--allow-empty", "-m", "noop")
        result = self.brief(self.head, "HEAD", LOW)
        self.assertIn(f"- `{DART_FILE}` (am Head gelöscht, nur im Diff prüfen)", result.stdout)

    def test_moved_file_keeps_old_path_and_its_instruction(self):
        (self.repo / "docs").mkdir()
        self.git("mv", DART_FILE, "docs/a.dart")
        self.git("commit", "-q", "-m", "move")
        result = self.brief(self.head, "HEAD", LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"- `{DART_FILE}` (am Head gelöscht, nur im Diff prüfen)", result.stdout)
        self.assertIn("- `docs/a.dart`", result.stdout)
        self.assertIn("mobile.instructions.md", result.stdout)

    def test_non_ascii_path_is_listed_unquoted(self):
        (self.repo / "apps/mobile/lib/ä.dart").write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "umlaut")
        result = self.brief(self.head, "HEAD", LOW)
        self.assertIn("- `apps/mobile/lib/ä.dart`", result.stdout)

    def test_paths_with_quotes_and_tabs_are_listed_verbatim(self):
        (self.repo / 'apps/mobile/lib/a"b.dart').write_text("x\n")
        (self.repo / "apps/mobile/lib/c\td.dart").write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "special")
        self.git("rm", "-q", 'apps/mobile/lib/a"b.dart')
        self.git("commit", "-q", "-m", "delete special")
        result = self.brief(self.head, "HEAD", LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("- `apps/mobile/lib/c\td.dart`", result.stdout)
        result = self.brief("HEAD~1", "HEAD", LOW)
        self.assertIn('- `apps/mobile/lib/a"b.dart` (am Head gelöscht, nur im Diff prüfen)', result.stdout)
        self.assertIn("mobile.instructions.md", result.stdout)

    def test_diverged_base_is_replaced_by_merge_base(self):
        self.git("checkout", "-q", "-b", "feat")
        (self.repo / "own.txt").write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "own")
        self.git("checkout", "-q", "main")
        (self.repo / "mainonly.txt").write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "main only")
        result = self.brief("main", "feat", LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        feat = self.git("rev-parse", "feat").strip()
        self.assertIn(f"Basis: `{self.head}`", result.stdout)
        self.assertIn(f"`git diff {self.head} {feat}`", result.stdout)
        self.assertIn("- `own.txt`", result.stdout)
        self.assertNotIn("mainonly.txt", result.stdout)

    def test_ancestor_base_stays_unchanged(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"Basis: `{self.base}`", result.stdout)

    def test_unrelated_histories_fail(self):
        self.git("checkout", "-q", "--orphan", "other")
        self.git("commit", "-q", "--allow-empty", "-m", "orphan")
        result = self.brief(self.head, "other", LOW)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("review_brief: git merge-base failed", result.stderr)

    def test_instruction_with_unsupported_paths_value_fails(self):
        bad = self.repo / ".agents/instructions/bad.instructions.md"
        bad.write_text("---\ndescription: x\npaths: foo\n---\n# Bad\n")
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("unsupported paths: value 'foo' in bad.instructions.md", result.stderr)

    def test_missing_prior_file_fails(self):
        missing = str(Path(self.temp.name) / "missing.md")
        result = self.brief(self.base, self.head, LOW, PRIOR, missing)
        self.assertEqual(result.returncode, 1)
        self.assertIn("cannot read --prior", result.stderr)

    def test_outside_a_repository_fails(self):
        shutil.rmtree(self.repo / ".git")
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 1)
        self.assertIn("review_brief:", result.stderr)

    def test_unknown_revision_fails(self):
        result = self.brief("does-not-exist", self.head, MEDIUM)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("does-not-exist", result.stderr)

    def test_option_like_revision_is_not_a_git_argument(self):
        result = self.run_script("--base=--output=/tmp/x", "--head", self.head, "--level", MEDIUM)
        self.assertEqual(result.returncode, 1)
        self.assertIn("unknown revision", result.stderr)

    def test_prior_outside_working_and_temp_directories_fails(self):
        outside = tempfile.TemporaryDirectory(dir=Path.home())
        self.addCleanup(outside.cleanup)
        prior = Path(outside.name) / "prior.md"
        prior.write_text("x\n")
        result = self.brief(self.base, self.head, LOW, PRIOR, str(prior))
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("outside the working and temp directories (allowed:", result.stderr)


if __name__ == "__main__":
    unittest.main()
