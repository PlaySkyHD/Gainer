"""Review brief script of the code-review skill: instruction matching and end-to-end output in a temporary repository."""

import contextlib
import io
import os
import re
import shlex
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
MAIN_ONLY = "mainonly.txt"
PRIOR = "--prior"
LOW = "low"
MEDIUM = "medium"
REVIEWER = "Reviewer: Claude, Modell m, Task task-1"


def names(paths):
    return {Path(path).name for path in paths}


def cli_args(base, head, level):
    return ["--base", base, "--head", head, "--level", level]


def assert_role_follows_goal(test, brief):
    """Every brief variant names the reviewer's role directly after the goal (#1128)."""
    sections = brief.split("\n## ")
    test.assertTrue(sections[1].startswith("Ziel\n"), sections[1])
    test.assertTrue(sections[2].startswith("Rolle\n"), sections[2])
    for text in (
        "Du bist der Reviewer dieser Runde.",
        "keine weiteren Reviewer, Subagents oder `delegate_task`",
        "führst den Ablauf aus `code-review/SKILL.md` nicht aus",
        "keine versionierten Dateien",
        "keine Einstellungen des Rechners oder seiner Werkzeuge",
    ):
        test.assertIn(text, sections[2])


def rules_of(brief):
    return brief.split("## Pflichtpfade", 1)[1].split("\n## ", 1)[0]


def read_commands(brief):
    """Paths of every `cat` command in the rules section, one list per code block (#1179)."""
    commands = [shlex.split(block) for block in re.findall(r"```bash\n(.*?)\n```", rules_of(brief), re.DOTALL)]
    return [command[1:] for command in commands if command[0] == "cat"]


def existing_rules(brief):
    """Paths of the rules list without the entry files marked as missing."""
    entries = re.findall(r"^- `([^`]+)`(.*)$", rules_of(brief), re.MULTILINE)
    return [path for path, mark in entries if review_brief.MISSING not in mark]


RUN_COMMANDS = "Führe zuerst jeden"
SECURITY_RULES = ".agents/instructions/security.instructions.md"
ACCEPTANCE = "## Akzeptanzkriterien\n"
ACCEPTANCE_REPORT = "- Je Akzeptanzkriterium"
DELTA_ONLY = "das der Delta-Scope berührt"


def acceptance_of(test, brief, issue):
    """With --issue the acceptance section follows the role and the report asks per criterion (#1147)."""
    sections = brief.split("\n## ")
    test.assertTrue(sections[3].startswith("Akzeptanzkriterien\n"), sections[3])
    test.assertIn(f"`gh issue view {issue} --json body,comments`", sections[3])
    test.assertIn("code-review.instructions.md`, Abschnitt „Schweregrade“", sections[3])
    report = brief.split("## Berichtsformat", 1)[1].split("\n## ", 1)[0]
    test.assertIn(ACCEPTANCE_REPORT, report)
    return sections[3]


def assert_read_in_parts(test, text, diff_command):
    """Every brief variant asks for reading in parts, with the round's own diff command (#1206)."""
    test.assertIn(review_brief.read_in_parts(diff_command), text)
    test.assertIn(f"`{diff_command} -- <datei>`", text)
    test.assertIn(f"höchstens {review_brief.READ_COMMAND_BYTES} Bytes", text)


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

    def test_shell_scripts_select_the_shell_instruction(self):
        text = (ROOT / review_brief.INSTRUCTIONS_DIR / "shell.instructions.md").read_text(encoding="utf-8")
        self.assertEqual(review_brief.frontmatter_paths(text), ["**/*.sh"])
        self.assertIn("shell.instructions.md", self.required(["deploy/scripts/restore.sh"]))
        self.assertNotIn("shell.instructions.md", self.required(["src/Gainer.Api/Program.cs"]))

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
            "tools/openspec/openspec.sh",
        ):
            self.assertIn(path, brief)
        self.assertNotIn("backend.instructions.md", brief)
        self.assertIn("`AGENTS.md`: fehlt (geprüft)", brief)
        self.assertIn("`CLAUDE.md`: vorhanden", brief)
        self.assertIn("höchstens 5", brief)
        self.assertIn("#736", brief)

    def test_full_round_requires_reading_in_parts(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        scope = result.stdout.split("## Review-Scope", 1)[1].split("\n## ", 1)[0]
        assert_read_in_parts(self, scope, f"git diff {self.base} {self.head}")

    def test_low_level_requires_reading_every_file_at_head(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"Lies jede Datei der Dateiliste am Head `{self.head}`", result.stdout)
        self.assertIn(f"gelesen am Head `{self.head}`", result.stdout)
        self.assertIn("höchstens 3", result.stdout)

    def test_full_round_names_the_reviewer_role_after_the_goal(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        assert_role_follows_goal(self, result.stdout)

    def test_issue_adds_acceptance_section_and_report_line(self):
        result = self.brief(self.base, self.head, LOW, "--issue", "7")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn(DELTA_ONLY, acceptance_of(self, result.stdout, 7))

    def test_without_issue_no_acceptance_section(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn(ACCEPTANCE, result.stdout)
        self.assertNotIn(ACCEPTANCE_REPORT, result.stdout)

    def test_report_format_asks_for_other_sites_of_the_same_cause(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        report = result.stdout.split("## Berichtsformat", 1)[1].split("\n## ", 1)[0]
        self.assertIn("übrigen Stellen derselben Ursache", report)
        self.assertIn("zählen als ein Befund", report)

    def test_rules_section_requires_active_read(self):
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        rules = rules_of(result.stdout)
        for text in (
            RUN_COMMANDS,
            "auch wenn Regeln bereits automatisch geladen sind",
            "gekürzt oder ausgelagert",
            "`git ls-files <pfad>`",
            "`code-review.instructions.md` wird nie automatisch geladen",
            "Alle Pfade ohne den Vermerk „fehlt (geprüft)“ existieren",
            "ein pauschales „Regeln berücksichtigt“ genügt nicht",
        ):
            self.assertIn(text, rules)

    def test_read_commands_are_split_by_size(self):
        shutil.rmtree(self.repo / review_brief.INSTRUCTIONS_DIR)
        (self.repo / review_brief.INSTRUCTIONS_DIR).mkdir()
        limit = review_brief.READ_COMMAND_BYTES
        sizes = {"a": limit - 10, "b b": 10, "c": 1, "d": limit + 1}
        paths = {name: f"{review_brief.INSTRUCTIONS_DIR}/{name}.instructions.md" for name in sizes}
        for name, size in sizes.items():
            (self.repo / paths[name]).write_text("x" * size)
        result = self.brief(self.base, self.head, LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            read_commands(result.stdout),
            [[paths["a"], paths["b b"]], [paths["c"]], [paths["d"]], ["CLAUDE.md", ".claude/CLAUDE.md"]],
        )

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
        (self.repo / MAIN_ONLY).write_text("x\n")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "main only")
        result = self.brief("main", "feat", LOW)
        self.assertEqual(result.returncode, 0, result.stderr)
        feat = self.git("rev-parse", "feat").strip()
        self.assertIn(f"Basis: `{self.head}`", result.stdout)
        self.assertIn(f"`git diff {self.head} {feat}`", result.stdout)
        self.assertIn("- `own.txt`", result.stdout)
        self.assertNotIn(MAIN_ONLY, result.stdout)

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


SPEC_FILE = "openspec/specs/cap/spec.md"
OWN_FILE = "own.txt"
MERGE_OF = "--merge-of"
MERGE_SECTION = "## Merge-Nachprüfung\n"
NOT_POSSIBLE = "## Merge-Nachprüfung nicht möglich: "
FULL_SCOPE = "## Review-Scope"
SPEC_NOTE = (
    "(Hauptspec: geänderte Anforderungen samt Szenarien und die per `git grep` gefundenen verwandten "
    "Anforderungen vollständig lesen, `openspec validate --specs --strict` ausführen; übrige Abschnitte nicht nötig)"
)
DELETED_NOTE = "(am Head gelöscht, nur im Diff prüfen)"


def hunk_note(lines):
    return (
        f"(groß, {lines} Zeilen: alle geänderten Hunks samt umschließender Funktion, Methode oder Testmethode "
        "und alle Aufrufer geänderter Symbole vollständig lesen; übrige Abschnitte nicht nötig)"
    )


def numbered(count, end="\n"):
    return "\n".join(f"line {i}" for i in range(count)) + end


class MergeRecheckTests(unittest.TestCase):
    """`--merge-of`: a merge of main into a fully reviewed prior head reuses its coverage."""

    def setUp(self):
        self.e2e = ReviewBriefEndToEndTests("setUp")
        self.e2e.setUp()
        self.addCleanup(self.e2e.doCleanups)
        self.repo = self.e2e.repo
        self.prior = Path(self.e2e.temp.name) / "prior.md"
        self.write_commit({SPEC_FILE: "# Spec\n\nA\n", "shared.txt": "".join(f"l{i}\n" for i in range(10))}, "spec")

    def git(self, *args):
        return self.e2e.git(*args)

    def record_round(self, head, number=1, reviewer=REVIEWER):
        """Append the section of one review round to the prior file."""
        with self.prior.open("a", encoding="utf-8") as prior:
            prior.write(f"## Runde {number} ({head})\n\n{reviewer}\n\n- B1: behoben\n\n")

    def rev(self, revision="HEAD"):
        return self.git("rev-parse", revision).strip()

    def write(self, files):
        for path, content in files.items():
            target = self.repo / path
            target.parent.mkdir(parents=True, exist_ok=True)
            if isinstance(content, bytes):
                target.write_bytes(content)
            else:
                target.write_text(content)

    def write_commit(self, files, message):
        self.write(files)
        self.git("add", ".")
        self.git("commit", "-q", "-m", message)
        return self.rev()

    def branch(self, pr_files, main_files):
        """Feature branch with pr_files, then main moves with main_files; returns the prior head."""
        self.git("checkout", "-q", "-b", "feat")
        prior_head = self.write_commit(pr_files, "pr")
        self.git("checkout", "-q", "main")
        self.write_commit(main_files, "main moves")
        self.git("checkout", "-q", "feat")
        return prior_head

    def merge_main(self, resolution=None, remove=()):
        result = subprocess.run(
            ["git", "merge", "-q", "--no-edit", "main"],
            cwd=self.repo,
            env={**os.environ, **GIT_ENV},
            capture_output=True,
            text=True,
            check=False,
        )
        if resolution is not None:
            self.write(resolution)
            for path in remove:
                self.git("rm", "-q", path)
            self.git("add", ".")
            self.git("commit", "-q", "--no-edit")
        elif result.returncode != 0:
            self.fail(result.stdout + result.stderr)
        return self.rev()

    def amend(self, files):
        self.write(files)
        self.git("add", ".")
        self.git("commit", "-q", "--amend", "--no-edit")
        return self.rev()

    def brief(self, prior_head, head="HEAD", *extra):
        self.record_round(prior_head)
        result = self.e2e.run_script(
            *cli_args("main", head, LOW), MERGE_OF, prior_head, *extra, *(() if extra else (PRIOR, str(self.prior)))
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def delta(self, brief):
        section = brief.split(MERGE_SECTION, 1)[1].split("\n## ", 1)[0]
        listing = section.split("Delta-Scope (", 1)[1].split("\n\n", 2)[1]
        return {line for line in listing.splitlines() if line.startswith("- ")}

    def test_clean_merge_needs_no_reread_of_pr_files(self):
        prior_head = self.branch(
            {OWN_FILE: "pr\n"},
            {MAIN_ONLY: "m\n", ".agents/instructions/security.instructions.md": "# Sicherheit neu\n"},
        )
        head = self.merge_main()
        brief = self.brief(prior_head)
        self.assertIn(MERGE_SECTION, brief)
        self.assertNotIn(FULL_SCOPE, brief)
        self.assertNotIn("Lies jede Datei der Dateiliste", brief)
        self.assertIn(f"- Vor-Head: `{prior_head}`", brief)
        self.assertIn("- Delta-Scope: leer", brief)
        self.assertIn(f"- `{MAIN_ONLY}`", brief)
        section = brief.split(MERGE_SECTION, 1)[1].split("\n## ", 1)[0]
        assert_read_in_parts(self, section, f"git show --remerge-diff {head}")
        self.assertIn(
            "- `.agents/instructions/security.instructions.md` (von main geändert, lesen und anwenden)", brief
        )
        self.assertEqual(read_commands(brief), [[SECURITY_RULES]])
        self.assertIn(RUN_COMMANDS, rules_of(brief))
        self.assertIn("- `.agents/instructions/code-review.instructions.md` (Abdeckung aus Vor-Head übernommen)", brief)
        self.assertIn("Modell m, Task task-1", brief)
        self.assertIn(f"Task- oder Subagent-ID der Runde am Vor-Head `{prior_head}`", brief)
        assert_role_follows_goal(self, brief)

    def test_merge_without_changed_rules_has_no_read_command(self):
        prior_head = self.branch({OWN_FILE: "pr\n"}, {MAIN_ONLY: "m\n"})
        self.merge_main()
        brief = self.brief(prior_head)
        self.assertIn(MERGE_SECTION, brief)
        self.assertEqual(read_commands(brief), [])
        self.assertNotIn(RUN_COMMANDS, rules_of(brief))

    def test_append_conflict_in_main_spec_limits_delta_to_the_spec(self):
        prior_head = self.branch(
            {SPEC_FILE: "# Spec\n\nA\n\nPR\n", OWN_FILE: "pr\n"}, {SPEC_FILE: "# Spec\n\nA\n\nMain\n"}
        )
        self.merge_main({SPEC_FILE: "# Spec\n\nA\n\nMain\n\nPR\n"})
        delta = self.delta(self.brief(prior_head))
        self.assertEqual(delta, {f"- `{SPEC_FILE}` (a, b) {SPEC_NOTE}"})

    def test_main_change_in_pr_file_without_conflict_is_delta(self):
        lines = [f"l{i}\n" for i in range(10)]
        pr, main = list(lines), list(lines)
        pr[1], main[8] = "PR\n", "MAIN\n"
        prior_head = self.branch({"shared.txt": "".join(pr), OWN_FILE: "pr\n"}, {"shared.txt": "".join(main)})
        self.merge_main()
        self.assertEqual(self.delta(self.brief(prior_head)), {"- `shared.txt` (b)"})

    def test_binary_file_with_other_content_is_delta(self):
        prior_head = self.branch({"img.bin": b"\x00\x01pr"}, {MAIN_ONLY: "m\n"})
        self.merge_main()
        self.amend({"img.bin": b"\x00\x02other"})
        self.assertEqual(self.delta(self.brief(prior_head)), {"- `img.bin` (a, c)"})

    def test_extra_change_in_merge_commit_is_delta(self):
        prior_head = self.branch({OWN_FILE: "pr\n", "other.txt": "o\n"}, {MAIN_ONLY: "m\n"})
        self.merge_main()
        head = self.amend({OWN_FILE: "pr changed in merge\n"})
        brief = self.brief(prior_head)
        self.assertEqual(self.delta(brief), {f"- `{OWN_FILE}` (a, c)"})
        self.assertIn(f"lies jede Datei des Delta-Scopes am Head `{head}`. Einträge mit Umfangsvermerk", brief)
        self.assertIn("„im Spec-Umfang gelesen“", brief.split("- Delta-Abdeckung:", 1)[1])
        self.assertNotIn(review_brief.DELETED_REPORT, brief)

    def test_deleted_delta_file_is_checked_in_diff_not_read_at_head(self):
        self.write_commit({OWN_FILE: "own\n"}, "own")
        self.git("checkout", "-q", "-b", "feat")
        self.git("rm", "-q", OWN_FILE)
        self.write_commit({"other.txt": "o\n"}, "pr deletes own")
        prior_head = self.rev()
        self.git("checkout", "-q", "main")
        self.write_commit({OWN_FILE: "own changed on main\n"}, "main changes own")
        self.git("checkout", "-q", "feat")
        self.merge_main({}, remove=(OWN_FILE,))
        brief = self.brief(prior_head)
        self.assertIn(f"- `{OWN_FILE}` (a, b, c) {review_brief.DELETED_NOTE}", self.delta(brief))
        report = brief.split("- Delta-Abdeckung:", 1)[1].split("\n", 1)[0]
        self.assertIn("bei Einträgen „am Head gelöscht“ „im Diff und Remerge-Diff geprüft“", report)

    def test_violated_precondition_falls_back_to_full_round(self):
        prior_head = self.branch({OWN_FILE: "pr\n"}, {MAIN_ONLY: "m\n"})
        merge = self.merge_main()
        self.git("checkout", "-q", "-b", "other", "main~1")
        other = self.write_commit({"side.txt": "s\n"}, "side")
        self.git("checkout", "-q", "-b", "fix", merge)
        fix = self.write_commit({OWN_FILE: "fix\n"}, "fix")
        self.git("checkout", "-q", "-b", "foreign", prior_head)
        self.git("merge", "-q", "--no-edit", other)
        foreign = self.rev()
        self.git("checkout", "-q", "-b", "extra", merge)
        extra = self.amend({"new.txt": "n\n"})
        cases = {
            fix: (prior_head, "Head ist kein Merge-Commit mit zwei Eltern"),
            merge: (self.e2e.head, "erster Elternteil ist nicht der Vor-Head"),
            foreign: (prior_head, "zweiter Elternteil ist nicht die Basis"),
            extra: (prior_head, "Dateiliste weicht von der des Vor-Heads ab"),
        }
        for head, (prior, reason) in cases.items():
            with self.subTest(reason=reason):
                brief = self.brief(prior, head)
                self.assertIn(NOT_POSSIBLE + reason, brief)
                self.assertIn(FULL_SCOPE, brief)
                self.assertIn("Lies jede Datei der Dateiliste", brief)
                self.assertNotIn(MERGE_SECTION, brief)
                assert_role_follows_goal(self, brief)

    def test_merge_recheck_limits_acceptance_to_the_delta(self):
        prior_head = self.branch({OWN_FILE: "pr\n"}, {MAIN_ONLY: "m\n"})
        self.merge_main()
        brief = self.brief(prior_head, "HEAD", "--issue", "7", PRIOR, str(self.prior))
        self.assertIn(MERGE_SECTION, brief)
        self.assertIn(DELTA_ONLY, acceptance_of(self, brief, 7))

    def test_merge_of_without_prior_fails(self):
        prior_head = self.branch({OWN_FILE: "pr\n"}, {MAIN_ONLY: "m\n"})
        self.merge_main()
        result = self.e2e.run_script(*cli_args("main", "HEAD", LOW), MERGE_OF, prior_head)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("--merge-of requires --prior", result.stderr)


FIX_OF = "--fix-of"
FIX_SECTION = "## Fix-Nachprüfung\n"
FIX_NOT_POSSIBLE = "## Fix-Nachprüfung nicht möglich: "


class FixRecheckTests(unittest.TestCase):
    """`--fix-of`: fix commits without a merge on a fully reviewed prior head reuse its coverage."""

    def setUp(self):
        self.merge = MergeRecheckTests("setUp")
        self.merge.setUp()
        self.addCleanup(self.merge.doCleanups)
        self.git("checkout", "-q", "-b", "feat")
        self.prior_head = self.merge.write_commit({OWN_FILE: "pr\n", "other.txt": "o\n", "gone.txt": "g\n"}, "pr")

    def git(self, *args):
        return self.merge.git(*args)

    def script(self, head, *extra):
        return self.merge.e2e.run_script(*cli_args("main", head, LOW), *extra)

    def brief(self, prior_head, head="HEAD"):
        self.merge.record_round(prior_head)
        result = self.script(head, FIX_OF, prior_head, PRIOR, str(self.merge.prior))
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_fix_commit_limits_scope_to_the_delta(self):
        self.git("rm", "-q", "gone.txt")
        head = self.merge.write_commit({OWN_FILE: "fixed\n"}, "fix")
        brief = self.brief(self.prior_head)
        self.assertNotIn(FULL_SCOPE, brief)
        self.assertNotIn("Lies jede Datei der Dateiliste", brief)
        section = brief.split(FIX_SECTION, 1)[1].split("\n## ", 1)[0]
        self.assertIn(f"- Vor-Head: `{self.prior_head}`", section)
        self.assertIn(f"- Head: `{head}`", section)
        listing = section.split(f"Delta-Scope (`git diff {self.prior_head} {head}`):", 1)[1].split("\n\n", 2)[1]
        self.assertEqual(listing.splitlines(), [f"- `gone.txt` {DELETED_NOTE}", f"- `{OWN_FILE}`"])
        self.assertNotIn("other.txt", section)
        assert_read_in_parts(self, section, f"git diff {self.prior_head} {head}")
        report = brief.split("- Delta-Abdeckung:", 1)[1].split("\n", 1)[0]
        self.assertIn("„im Diff geprüft“", report)
        self.assertIn(f"Task- oder Subagent-ID der Runde am Vor-Head `{self.prior_head}`", brief)
        self.assertIn("Modell m, Task task-1", brief)
        self.assertEqual([path for command in read_commands(brief) for path in command], existing_rules(brief))
        assert_role_follows_goal(self, brief)

    def test_empty_fix_commit_has_empty_delta(self):
        self.git("commit", "-q", "--allow-empty", "-m", "empty")
        brief = self.brief(self.prior_head)
        self.assertIn("- Delta-Scope: leer", brief)
        self.assertIn("- Delta-Abdeckung: Delta-Scope leer\n", brief)

    def assert_full_round(self, prior_head, head, reason):
        with self.subTest(reason=reason):
            brief = self.brief(prior_head, head)
            self.assertIn(FIX_NOT_POSSIBLE + reason, brief)
            self.assertIn(FULL_SCOPE, brief)
            self.assertNotIn(FIX_SECTION, brief)
            assert_role_follows_goal(self, brief)

    def test_violated_precondition_falls_back_to_full_round(self):
        self.assert_full_round(self.prior_head, self.prior_head, "Vor-Head ist gleich dem Head")
        self.git("checkout", "-q", "-b", "sibling", "main")
        sibling = self.merge.write_commit({"side.txt": "s\n"}, "side")
        self.assert_full_round(self.prior_head, sibling, "Vor-Head ist kein Vorfahr des Heads")
        self.git("checkout", "-q", "main")
        self.merge.write_commit({MAIN_ONLY: "m\n"}, "main moves")
        self.git("checkout", "-q", "feat")
        self.merge.merge_main()
        merged_fix = self.merge.write_commit({OWN_FILE: "fix\n"}, "fix after merge")
        self.assert_full_round(self.prior_head, merged_fix, "Merge-Commit zwischen Vor-Head und Head")
        self.git("checkout", "-q", "-b", "moved", self.prior_head)
        first_fix = self.merge.write_commit({OWN_FILE: "fix 1\n"}, "fix 1")
        second_fix = self.merge.write_commit({OWN_FILE: "fix 2\n"}, "fix 2")
        self.git("branch", "-f", "main", first_fix)
        self.assert_full_round(self.prior_head, second_fix, "Merge-Basis weicht von der des Vor-Heads ab")

    def test_acceptance_follows_the_round_kind(self):
        self.merge.record_round(self.prior_head)
        self.merge.write_commit({OWN_FILE: "fixed\n"}, "fix")
        cases = {"HEAD": True, self.prior_head: False}
        for head, delta_only in cases.items():
            with self.subTest(head=head):
                result = self.script(head, FIX_OF, self.prior_head, PRIOR, str(self.merge.prior), "--issue", "7")
                self.assertEqual(result.returncode, 0, result.stderr)
                section = acceptance_of(self, result.stdout, 7)
                self.assertEqual(DELTA_ONLY in section, delta_only)

    def test_missing_prior_or_merge_of_fails(self):
        cases = {
            "--fix-of requires --prior": (FIX_OF, self.prior_head),
            "--fix-of and --merge-of exclude each other": (
                FIX_OF,
                self.prior_head,
                MERGE_OF,
                self.prior_head,
                PRIOR,
                str(self.merge.prior),
            ),
        }
        for message, extra in cases.items():
            with self.subTest(message=message):
                result = self.script("HEAD", *extra)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(result.stdout, "")
                self.assertIn(message, result.stderr)

    def test_merge_of_accepts_a_head_reviewed_by_fix_recheck(self):
        fixed = self.merge.write_commit({OWN_FILE: "fixed\n"}, "fix")
        self.assertIn(FIX_SECTION, self.brief(self.prior_head))
        self.git("checkout", "-q", "main")
        self.merge.write_commit({MAIN_ONLY: "m\n"}, "main moves")
        self.git("checkout", "-q", "feat")
        self.merge.merge_main()
        brief = self.merge.brief(fixed)
        self.assertIn(MERGE_SECTION, brief)
        self.assertIn(review_brief.CHAIN_NOTE, brief)

    def recheck(self, option, *rounds):
        """Run a recheck of the prior head with a prior file of the given (head, reviewer line) rounds."""
        self.merge.prior.write_text("", encoding="utf-8")
        for number, (head, reviewer) in enumerate(rounds, 1):
            self.merge.record_round(head, number, reviewer)
        return self.script("HEAD", option, self.prior_head, PRIOR, str(self.merge.prior))

    def test_prior_without_section_or_reviewer_of_the_prior_head_fails(self):
        fixed = self.merge.write_commit({OWN_FILE: "fixed\n"}, "fix")
        no_section = f"no section '## Runde <n> (<head>)' for prior head {self.prior_head}"
        no_reviewer = f"section of prior head {self.prior_head} does not start with 'Reviewer: '"
        cases = {
            "other head": ((fixed, REVIEWER), no_section),
            "6 characters": ((self.prior_head[:6], REVIEWER), no_section),
            "no reviewer line": ((self.prior_head, f"- B0: offen\n{REVIEWER}"), no_reviewer),
        }
        for option in (FIX_OF, MERGE_OF):
            for name, (review_round, message) in cases.items():
                with self.subTest(option=option, case=name):
                    result = self.recheck(option, review_round)
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertIn(message, result.stderr)

    def test_prior_section_is_found_by_full_or_short_sha_in_a_chain(self):
        fixed = self.merge.write_commit({OWN_FILE: "fixed\n"}, "fix")
        for head in (self.prior_head, self.prior_head[:7], f"`{self.prior_head}`"):
            with self.subTest(head=head):
                rounds = ((self.merge.e2e.head, "Reviewer: a"), (head, "Reviewer: b"), (fixed, "Reviewer: c"))
                result = self.recheck(FIX_OF, *rounds)
                self.assertEqual(result.returncode, 0, result.stderr)
                for _, reviewer in rounds:
                    self.assertIn(reviewer, result.stdout)


class ReadExtentTests(unittest.TestCase):
    """Main specs and files from LARGE_FILE_LINES lines at head get a fixed read extent that counts as complete."""

    def setUp(self):
        self.merge = MergeRecheckTests("setUp")
        self.merge.setUp()
        self.addCleanup(self.merge.doCleanups)
        self.base = self.merge.rev()

    def brief(self, *files, remove=()):
        self.merge.write(dict(files))
        for path in remove:
            self.merge.git("rm", "-q", path)
        self.merge.git("add", ".")
        self.merge.git("commit", "-q", "-m", "change")
        result = self.merge.e2e.run_script(*cli_args(self.base, "HEAD", LOW))
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_main_spec_gets_spec_extent_and_small_file_none(self):
        nested = "openspec/specs/cap/sub/spec.md"
        brief = self.brief((SPEC_FILE, numbered(1500)), ("a.py", "x = 1\n"), (nested, "# x\n"))
        self.assertIn(f"- `{SPEC_FILE}` {SPEC_NOTE}\n", brief)
        self.assertIn("- `a.py`\n", brief)
        self.assertIn(f"- `{nested}`\n", brief)
        self.assertIn(
            "Einträge mit Umfangsvermerk liest du im genannten Umfang; er gilt als vollständige Abdeckung", brief
        )
        coverage = brief.split("- Diff-Abdeckung:", 1)[1].split("\n- ", 1)[0]
        for text in ("„im Spec-Umfang gelesen“", "„im Hunk-Umfang gelesen“", "vollständige Abdeckung"):
            self.assertIn(text, coverage)

    def test_line_threshold_and_binary_file(self):
        brief = self.brief(
            ("big.txt", numbered(1500)),
            ("edge.txt", numbered(1499)),
            ("nolf.txt", numbered(1500, end="")),
            ("img.bin", b"\x00" + b"\n" * 2000),
        )
        self.assertIn(f"- `big.txt` {hunk_note(1500)}\n", brief)
        self.assertIn(f"- `nolf.txt` {hunk_note(1500)}\n", brief)
        self.assertIn("- `edge.txt`\n", brief)
        self.assertIn("- `img.bin`\n", brief)

    def test_deleted_main_spec_and_large_file_keep_only_deletion_note(self):
        self.merge.write_commit({"big.txt": numbered(2000)}, "big")
        self.base = self.merge.rev()
        brief = self.brief(remove=(SPEC_FILE, "big.txt"))
        self.assertIn(f"- `{SPEC_FILE}` {DELETED_NOTE}\n", brief)
        self.assertIn(f"- `big.txt` {DELETED_NOTE}\n", brief)


if __name__ == "__main__":
    unittest.main()
