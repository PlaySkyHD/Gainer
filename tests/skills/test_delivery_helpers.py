"""Offline behavioural checks: fresh Git bases, preserved edits, full API pagination."""
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]


def module(name, relative):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


reader = module("issue_reader", ".agents/skills/read-issue/scripts/read_issue.py")
worktrees = module("worktree_helper", ".agents/skills/prepare-worktree/scripts/prepare_worktree.py")
sonar = module("sonar_reader", ".agents/skills/read-sonar-issues/scripts/read_sonar.py")
layers = module("skill_layers", "scripts/check_skill_layers.py")


class IssueReaderTests(unittest.TestCase):
    def test_url_and_inferred_repository_are_resolved_without_changing_identity(self):
        self.assertEqual(("acme/demo", 42), reader.resolve_issue("https://github.com/acme/demo/issues/42", None))
        with patch.object(reader, "gh_json", return_value={"nameWithOwner": "acme/demo"}):
            self.assertEqual(("acme/demo", 42), reader.resolve_issue("42", None))
        with self.assertRaises(ValueError):
            reader.resolve_issue("42", "--bad")
        for value in ["4٢", "https://github.com/acme/demo/issues/4٢"]:
            with self.assertRaises(ValueError):
                reader.resolve_issue(value, "acme/demo")

    def test_missing_gh_returns_actionable_cli_error_without_traceback(self):
        with patch.object(sys, "argv", ["read_issue.py", "42", "--repo", "acme/demo"]), \
                patch.object(reader.subprocess, "run", side_effect=FileNotFoundError("gh missing")), \
                patch.object(sys, "stderr") as stderr:
            self.assertEqual(1, reader.main())
        self.assertIn("Issue read failed", str(stderr.write.call_args_list))
        self.assertIn("gh missing", str(stderr.write.call_args_list))

    def test_reads_all_comment_pages_and_preserves_body(self):
        issue = dict(number=42, html_url="https://github.com/acme/demo/issues/42",
                     title="Fehler", body="Text", state="open", updated_at="now")
        comment = lambda n: dict(html_url=f"url/{n}", user={"login": "author"},
                                 body=f"comment {n}", updated_at="now")
        with patch.object(reader, "gh_json", side_effect=[issue, [[comment(1)], [comment(2)]]]) as api:
            result = reader.read_issue("42", "acme/demo")
        self.assertEqual(["comment 1", "comment 2"], [c["body"] for c in result["comments"]])
        self.assertEqual("Text", result["body"])
        self.assertIn("--paginate", api.call_args.args)
        self.assertNotIn("--slurp", api.call_args.args)
        self.assertIsNone(result["status"])

    def test_native_issue_status_is_preserved_separately_from_open_closed(self):
        issue = dict(number=42, html_url="url", title="Issue", state="open", updated_at="now",
                     status={"id": 4, "name": "In progress", "category": "started"},
                     assignees=[{"login": "someone"}])
        with patch.object(reader, "gh_json", side_effect=[issue, [[]]]):
            result = reader.read_issue("42", "acme/demo")
        self.assertEqual("open", result["state"])
        self.assertEqual(issue["status"], result["status"])
        self.assertEqual(["someone"], result["assignees"])

    def test_decodes_consecutive_pages_from_installed_gh_without_slurp(self):
        response = subprocess.CompletedProcess([], 0, stdout='[{"id": 1}]\n[{"id": 2}]\n')
        with patch.object(reader.subprocess, "run", return_value=response):
            self.assertEqual([[{"id": 1}], [{"id": 2}]],
                             reader.gh_json("api", "--paginate", "example"))
        with patch.object(reader.subprocess, "run", return_value=
                          subprocess.CompletedProcess([], 0, stdout="")):
            with self.assertRaises(ValueError):
                reader.gh_json("api", "--paginate", "example")

    def test_url_repository_mismatch_and_pr_are_rejected(self):
        with self.assertRaises(ValueError):
            reader.resolve_issue("https://github.com/acme/demo/issues/42", "other/repo")
        with patch.object(reader, "gh_json", return_value={"pull_request": {}}):
            with self.assertRaises(ValueError):
                reader.read_issue("42", "acme/demo")

    def test_invalid_inputs_never_call_github(self):
        for value in ["0", "-1", "42;echo nope", "https://example.com/a/b/issues/42"]:
            with self.subTest(value=value), patch.object(reader, "gh_json") as api:
                with self.assertRaises(ValueError):
                    reader.resolve_issue(value, "acme/demo")
                api.assert_not_called()


class SonarTests(unittest.TestCase):
    def test_http_request_has_timeout_encodes_parameters_and_keeps_auth_in_header(self):
        with patch.dict(sonar.os.environ, {"SONAR_TOKEN": "test-only-token"}), \
                patch.object(sonar.urllib.request, "urlopen", return_value=io.BytesIO(b'{"ok": true}')) as http:
            self.assertEqual({"ok": True}, sonar.request("issues/search", {"componentKeys": "a/b", "p": 1}))
        request = http.call_args.args[0]
        self.assertIn("componentKeys=a%2Fb", request.full_url)
        self.assertNotIn("test-only-token", request.full_url)
        self.assertTrue(request.get_header("Authorization").startswith("Basic "))
        self.assertEqual(30, http.call_args.kwargs["timeout"])

    def test_cli_reports_successful_snapshot_and_network_failure(self):
        args = ["read_sonar.py", "--project", "demo", "--pr", "42"]
        with patch.object(sys, "argv", args), patch.object(sys, "stdout", new_callable=io.StringIO) as out, \
                patch.object(sonar, "request", side_effect=[{"projectStatus": {"status": "OK"}},
                    {"issues": [], "paging": {"pageIndex": 1, "total": 0}},
                    {"hotspots": [], "paging": {"pageIndex": 1, "total": 0}}]):
            self.assertEqual(0, sonar.main())
            self.assertFalse(json.loads(out.getvalue())["headShaVerified"])
        with patch.object(sys, "argv", args), patch.object(sys, "stderr", new_callable=io.StringIO) as err, \
                patch.object(sonar, "request", side_effect=OSError("network failed")):
            self.assertEqual(1, sonar.main())
            self.assertIn("network failed", err.getvalue())

    def test_issues_and_hotspots_both_paginate(self):
        def response(endpoint, params):
            if endpoint.startswith("qualitygates"):
                return {"projectStatus": {"status": "OK"}}
            key = "issues" if endpoint.startswith("issues") else "hotspots"
            page = params["p"]
            return {key: [{"key": f"{key}-{page}"}],
                    "paging": {"pageIndex": page, "total": 2}}
        with patch.object(sonar, "request", side_effect=response):
            result = sonar.read_sonar("demo", 42)
        self.assertEqual(2, len(result["issues"]))
        self.assertEqual(2, len(result["hotspots"]))
        self.assertFalse(result["headShaVerified"])

    def test_incomplete_paging_and_http_failure_cannot_look_green(self):
        with patch.object(sonar, "request", return_value={
                "issues": [], "paging": {"pageIndex": 1, "total": 2}}):
            with self.assertRaises(ValueError):
                sonar.pages("issues/search", {}, "issues")
        with patch.object(sonar, "request", side_effect=OSError("unavailable")):
            with self.assertRaises(OSError):
                sonar.read_sonar("demo", 42)


class WorktreeTests(unittest.TestCase):
    def test_cli_creates_worktree_and_reports_collision_without_traceback(self):
        args = ["prepare_worktree.py", "--repo", str(self.clone), "--branch", "fix/cli", "--path", str(self.home / "cli")]
        with patch.object(sys, "argv", args), patch.object(sys, "stdout", new_callable=io.StringIO) as out:
            self.assertEqual(0, worktrees.main())
            self.assertEqual(self.latest, json.loads(out.getvalue())["baseSha"])
        with patch.object(sys, "argv", args), patch.object(sys, "stderr", new_callable=io.StringIO) as err:
            self.assertEqual(1, worktrees.main())
            self.assertIn("target already exists", err.getvalue())

    def test_relative_target_and_file_repository_are_rejected(self):
        with self.assertRaises(ValueError):
            worktrees.prepare_worktree(self.clone, "fix/path", "relative-target")
        with self.assertRaises(ValueError):
            worktrees.prepare_worktree(self.clone / "file", "fix/path", self.home / "target")

    def test_option_and_revision_expressions_are_rejected_before_git(self):
        for branch in ["--orphan=bad", "@{-1}", "fix/ok --detach", "fix/line\nbreak"]:
            with self.subTest(branch=branch), patch.object(worktrees, "git") as git:
                with self.assertRaises(ValueError):
                    worktrees.prepare_worktree(self.clone, branch, self.home / "unsafe")
                git.assert_not_called()
        self.assertFalse((self.home / "unsafe").exists())

    def test_repository_path_is_not_interpreted_as_git_options(self):
        # A leading-dash directory remains a cwd operand, never a Git switch.
        special = self.home / "--exec-path=untrusted"
        self.run_git(self.home, "clone", str(self.remote), str(special))
        result = worktrees.prepare_worktree(special, "fix/plain", self.home / "safe")
        self.assertEqual(self.latest, result["baseSha"])

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.remote, self.seed, self.clone = (self.home / n for n in ["remote.git", "seed", "clone"])
        self.run_git(self.home, "init", "--bare", "--initial-branch=main", str(self.remote))
        self.seed.mkdir()
        self.run_git(self.seed, "init", "--initial-branch=main")
        self.run_git(self.seed, "config", "user.email", "test@example.invalid")
        self.run_git(self.seed, "config", "user.name", "Test")
        (self.seed / "file").write_text("first")
        self.run_git(self.seed, "add", "file")
        self.run_git(self.seed, "commit", "-m", "initial")
        self.run_git(self.seed, "remote", "add", "origin", str(self.remote))
        self.run_git(self.seed, "push", "-u", "origin", "main")
        self.run_git(self.home, "clone", str(self.remote), str(self.clone))
        # Advance remote AFTER clone, so stale origin/main would be observable.
        (self.seed / "file").write_text("second")
        self.run_git(self.seed, "commit", "-am", "advance remote")
        self.run_git(self.seed, "push", "origin", "main")
        self.latest = self.run_git(self.seed, "rev-parse", "HEAD")
        (self.clone / "file").write_text("user edits")

    def run_git(self, cwd, *args):
        return subprocess.run(["git", "-C", str(cwd), *args], check=True,
                              capture_output=True, text=True).stdout.strip()

    def test_uses_fresh_remote_sha_without_touching_user_branch_or_edits(self):
        previous = self.run_git(self.clone, "rev-parse", "HEAD")
        target = self.home / "issue"
        result = worktrees.prepare_worktree(self.clone, "fix/issue-42", target)
        self.assertEqual(self.latest, result["baseSha"])
        self.assertEqual(self.latest, self.run_git(target, "rev-parse", "HEAD"))
        self.assertEqual("second", (target / "file").read_text())
        self.assertEqual(previous, self.run_git(self.clone, "rev-parse", "HEAD"))
        self.assertEqual("main", self.run_git(self.clone, "branch", "--show-current"))
        self.assertEqual("user edits", (self.clone / "file").read_text())
        with self.assertRaises(ValueError):
            worktrees.prepare_worktree(self.clone, "fix/issue-42", self.home / "collision")
        self.assertFalse((self.home / "collision").exists())

    def test_fetch_failure_never_creates_branch_or_worktree(self):
        self.run_git(self.clone, "remote", "set-url", "origin", str(self.home / "missing.git"))
        target = self.home / "issue"
        with self.assertRaises(subprocess.CalledProcessError):
            worktrees.prepare_worktree(self.clone, "fix/issue-43", target)
        self.assertFalse(target.exists())
        self.assertNotIn("fix/issue-43", self.run_git(self.clone, "branch"))
        self.assertEqual("user edits", (self.clone / "file").read_text())


class LayerTests(unittest.TestCase):
    def test_invalid_metadata_and_missing_sources_fail_closed(self):
        self.skill("a", 1)
        self.registry(a={"layer": True, "calls": []}, absent={"layer": 2, "calls": []})
        errors = layers.validate(self.root)
        self.assertTrue(any("layer must be an integer" in e for e in errors))
        self.assertTrue(any("has no SKILL.md" in e for e in errors))
        self.registry(a={"layer": 1, "calls": "not-a-list"})
        self.assertTrue(any("calls must be a list" in e for e in layers.validate(self.root)))
        self.registry(a={"layer": 1, "calls": ["missing", "missing"]})
        self.assertTrue(any("duplicate calls" in e for e in layers.validate(self.root)))

    def test_missing_frontmatter_broken_links_and_identity_mismatch_are_reported(self):
        self.skill("a", 1)
        self.registry(a={"layer": 1, "calls": []})
        skill = self.home / "a/SKILL.md"
        skill.write_text("no frontmatter")
        self.assertTrue(any("missing YAML" in e for e in layers.validate(self.root)))
        skill.write_text('---\nname: wrong\nmetadata:\n  layer: "2"\n---\n[broken](../missing/SKILL.md)\n')
        errors = layers.validate(self.root)
        for expected in ["name disagree", "metadata.layer", "broken skill link"]:
            self.assertTrue(any(expected in e for e in errors), errors)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / ".agents/skills"
        self.home.mkdir(parents=True)
        (self.root / ".claude/skills").mkdir(parents=True)

    def skill(self, name, layer, body=""):
        directory = self.home / name
        directory.mkdir()
        (directory / "SKILL.md").write_text(
            f'---\nname: {name}\nmetadata:\n  layer: "{layer}"\n---\n{body}\n')
        (self.root / ".claude/skills" / name).symlink_to("../../.agents/skills/" + name)

    def registry(self, **skills):
        (self.home / "layers.json").write_text(json.dumps({"skills": skills}))

    def test_skipping_layers_is_allowed(self):
        self.skill("entry", 5, "[base](../base/SKILL.md)")
        self.skill("base", 1)
        self.registry(entry={"layer": 5, "calls": ["base"]}, base={"layer": 1, "calls": []})
        self.assertEqual([], layers.validate(self.root))

    def test_claude_only_skill_cannot_escape_registry_validation(self):
        extra = self.root / ".claude/skills/legacy"
        extra.mkdir()
        (extra / "SKILL.md").write_text("---\nname: legacy\n---\n")
        self.registry()
        self.assertTrue(any("Claude-only" in e for e in layers.validate(self.root)))

    def test_unregistered_or_dangling_claude_alias_is_rejected(self):
        (self.root / ".claude/skills/legacy").symlink_to("../../.agents/skills/missing")
        self.registry()
        self.assertTrue(any("unregistered Claude" in e for e in layers.validate(self.root)))

    def test_same_layer_and_upward_calls_are_rejected(self):
        self.skill("a", 2)
        self.skill("b", 2)
        self.registry(a={"layer": 2, "calls": ["b"]}, b={"layer": 2, "calls": ["a"]})
        self.assertEqual(2, len(layers.validate(self.root)))
        self.registry(a={"layer": 2, "calls": ["b"]}, b={"layer": 3, "calls": []})
        self.assertTrue(any("must call a lower" in e for e in layers.validate(self.root)))

    def test_undeclared_calls_missing_skills_and_broken_alias_fail(self):
        self.skill("entry", 4, "[base](../base/SKILL.md)")
        self.skill("base", 1)
        self.registry(entry={"layer": 4, "calls": []}, base={"layer": 1, "calls": ["missing"]})
        (self.root / ".claude/skills/base").unlink()
        errors = layers.validate(self.root)
        for expected in ["undeclared", "unknown", "alias"]:
            self.assertTrue(any(expected in e for e in errors), errors)


if __name__ == "__main__":
    unittest.main()
