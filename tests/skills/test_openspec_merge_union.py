"""Union merge of OpenSpec main specs via .gitattributes (issue #969)."""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = "openspec/specs/agent-workflows/spec.md"
ARCHIVED_DELTA = "openspec/changes/archive/x/specs/a/spec.md"
BASE_SPEC = "# agent-workflows\n\n## Requirements\n\n### Requirement: Basis\nText.\n"


def git(cwd: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    env.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=check, env=env)


class RepositoryAttributeTest(unittest.TestCase):
    def merge_attribute(self, path: str) -> str:
        return git(ROOT, "check-attr", "merge", "--", path).stdout.strip().rsplit(": ", 1)[-1]

    def test_main_specs_use_union(self) -> None:
        self.assertEqual(self.merge_attribute(SPEC), "union")

    def test_change_deltas_keep_default_merge(self) -> None:
        self.assertEqual(self.merge_attribute(ARCHIVED_DELTA), "unspecified")


class AppendedRequirementsMergeTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name)
        git(self.repo, "init", "-q", "-b", "main")
        git(self.repo, "config", "user.email", "test@example.invalid")
        git(self.repo, "config", "user.name", "Test")

    def commit_spec(self, text: str, message: str) -> None:
        path = self.repo / SPEC
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-q", "-m", message)

    def append_on_both_sides(self) -> subprocess.CompletedProcess[str]:
        self.commit_spec(BASE_SPEC, "base")
        git(self.repo, "checkout", "-q", "-b", "feature")
        self.commit_spec(BASE_SPEC + "\n### Requirement: Branch\nB.\n", "branch")
        git(self.repo, "checkout", "-q", "main")
        self.commit_spec(BASE_SPEC + "\n### Requirement: Main\nM.\n", "main")
        return git(self.repo, "merge-tree", "--write-tree", "main", "feature", check=False)

    def test_repository_attributes_merge_both_appended_requirements(self) -> None:
        shutil.copy2(ROOT / ".gitattributes", self.repo / ".gitattributes")
        result = self.append_on_both_sides()
        self.assertEqual(result.returncode, 0, result.stdout)
        tree = result.stdout.splitlines()[0]
        merged = git(self.repo, "show", f"{tree}:{SPEC}").stdout
        self.assertIn("### Requirement: Main", merged)
        self.assertIn("### Requirement: Branch", merged)
        self.assertNotIn("<<<<<<<", merged)

    def test_without_attribute_appending_conflicts(self) -> None:
        result = self.append_on_both_sides()
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(SPEC, result.stdout)


if __name__ == "__main__":
    unittest.main()
