"""Offline behavioural checks: fresh Git bases, preserved edits, full API pagination."""

import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]


def module(name, relative):
    return load_script(name, ROOT / relative)


reader = module("issue_reader", ".agents/skills/read-issue/scripts/read_issue.py")
worktrees = module("worktree_helper", ".agents/skills/prepare-worktree/scripts/prepare_worktree.py")
sonar = module("sonar_reader", ".agents/skills/read-sonar-issues/scripts/read_sonar.py")
layers = module("skill_layers", "scripts/check_skill_layers.py")
HEAD = "a" * 40
OLD = "b" * 40
USER_EDITS = "user edits"
NESTED = ".worktrees"


def listing(sha):
    return {"pullRequests": [{"key": "42", "analysisDate": "2026-12-01T10:00:00+0000", "commit": {"sha": sha}}]}


def issue_payload(number, body='Zeile 1\n"Zitat" ä', **extra):
    return dict(
        number=number,
        html_url=f"https://github.com/acme/demo/issues/{number}",
        title=f"Titel {number}",
        body=body,
        state="open",
        created_at="2026-12-01T10:00:00Z",
        updated_at="2026-12-02T10:00:00Z",
        **extra,
    )


def comment_payload(n):
    return dict(
        html_url=f"url/{n}",
        user={"login": "author"},
        body=f"Kommentar {n}\nzweite Zeile",
        created_at=f"2026-12-0{n}T08:00:00Z",
        updated_at=f"2026-12-0{n}T09:00:00Z",
    )


def run_reader(argv, responses):
    out, err = io.StringIO(), io.StringIO()
    with (
        patch.object(reader, "gh_json", side_effect=responses),
        contextlib.redirect_stdout(out),
        contextlib.redirect_stderr(err),
    ):
        code = reader.main(argv)
    return code, out.getvalue(), err.getvalue()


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
        with (
            patch.object(sys, "argv", ["read_issue.py", "42", "--repo", "acme/demo"]),
            patch.object(reader.subprocess, "run", side_effect=FileNotFoundError("gh missing")),
            patch.object(sys, "stderr") as stderr,
        ):
            self.assertEqual(1, reader.main())
        self.assertIn("Issue read failed", str(stderr.write.call_args_list))
        self.assertIn("gh missing", str(stderr.write.call_args_list))

    def test_reads_all_comment_pages_and_preserves_body(self):
        issue = dict(
            number=42,
            html_url="https://github.com/acme/demo/issues/42",
            title="Fehler",
            body="Text",
            state="open",
            created_at="2026-12-09T22:59:52Z",
            updated_at="now",
        )
        comment = lambda n: dict(
            html_url=f"url/{n}", user={"login": "author"}, body=f"comment {n}", created_at="then", updated_at="now"
        )
        with patch.object(reader, "gh_json", side_effect=[issue, [[comment(1)], [comment(2)]]]) as api:
            result = reader.read_issue("42", "acme/demo")
        self.assertEqual(["comment 1", "comment 2"], [c["body"] for c in result["comments"]])
        self.assertEqual("Text", result["body"])
        self.assertEqual("2026-12-09T22:59:52Z", result["createdAt"])
        self.assertIn("--paginate", api.call_args.args)
        self.assertNotIn("--slurp", api.call_args.args)
        self.assertIsNone(result["status"])

    def test_native_issue_status_is_preserved_separately_from_open_closed(self):
        issue = dict(
            number=42,
            html_url="url",
            title="Issue",
            state="open",
            created_at="then",
            updated_at="now",
            status={"id": 4, "name": "In progress", "category": "started"},
            assignees=[{"login": "someone"}],
        )
        with patch.object(reader, "gh_json", side_effect=[issue, [[]]]):
            result = reader.read_issue("42", "acme/demo")
        self.assertEqual("open", result["state"])
        self.assertEqual(issue["status"], result["status"])
        self.assertEqual(["someone"], result["assignees"])

    def test_decodes_consecutive_pages_from_installed_gh_without_slurp(self):
        response = subprocess.CompletedProcess([], 0, stdout='[{"id": 1}]\n[{"id": 2}]\n')
        with patch.object(reader.subprocess, "run", return_value=response):
            self.assertEqual([[{"id": 1}], [{"id": 2}]], reader.gh_json("api", "--paginate", "example"))
        with (
            patch.object(reader.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, stdout="")),
            self.assertRaises(ValueError),
        ):
            reader.gh_json("api", "--paginate", "example")

    def test_url_repository_mismatch_and_pr_are_rejected(self):
        with self.assertRaises(ValueError):
            reader.resolve_issue("https://github.com/acme/demo/issues/42", "other/repo")
        with patch.object(reader, "gh_json", return_value={"pull_request": {}}), self.assertRaises(ValueError):
            reader.read_issue("42", "acme/demo")

    def test_single_issue_json_keeps_shape_and_adds_comment_created_at(self):
        code, out, err = run_reader(["42", "--repo", "acme/demo"], [issue_payload(42), [[comment_payload(1)]]])
        self.assertEqual((0, ""), (code, err))
        result = json.loads(out)
        self.assertEqual(
            ["repository", "number", "url", "title", "body", "state", "createdAt", "updatedAt", "status"]
            + ["labels", "assignees", "comments"],
            list(result),
        )
        self.assertEqual(["url", "author", "body", "createdAt", "updatedAt"], list(result["comments"][0]))
        self.assertEqual("2026-12-01T08:00:00Z", result["comments"][0]["createdAt"])
        self.assertEqual(json.dumps(result, ensure_ascii=False, indent=2) + "\n", out)

    def test_text_format_prints_header_and_unescaped_body(self):
        issue = issue_payload(
            42,
            status={"id": 4, "name": "In progress", "category": "started"},
            labels=[{"name": "agent-retro"}, {"name": "bug"}],
            assignees=[{"login": "someone"}],
        )
        code, out, _ = run_reader(["42", "--repo", "acme/demo", "--format", "text"], [issue, [[comment_payload(1)]]])
        self.assertEqual(0, code)
        self.assertEqual(
            [
                "#42 Titel 42 | state=open | status=In progress | assignees=someone | labels=agent-retro,bug"
                " | created=2026-12-01T10:00:00Z | updated=2026-12-02T10:00:00Z",
                "https://github.com/acme/demo/issues/42",
                "",
                "Zeile 1",
                '"Zitat" ä',
                "--- Kommentar author 2026-12-01T08:00:00Z url/1",
                "Kommentar 1",
                "zweite Zeile",
            ],
            out.splitlines(),
        )

    def test_multiple_issues_form_a_json_list_or_separated_text_blocks(self):
        responses: list[object] = [issue_payload(42), [[]], issue_payload(43, body=""), [[]]]
        code, out, _ = run_reader(["42", "https://github.com/acme/demo/issues/43", "--repo", "acme/demo"], responses)
        self.assertEqual(0, code)
        self.assertEqual([42, 43], [issue["number"] for issue in json.loads(out)])
        code, out, _ = run_reader(["42", "43", "--repo", "acme/demo", "--format", "text"], list(responses))
        self.assertEqual(0, code)
        blocks = out.split("\n====\n")
        self.assertEqual(2, len(blocks))
        self.assertTrue(blocks[0].startswith("#42 Titel 42 | state=open | status=null | assignees=- | labels=- |"))
        self.assertTrue(blocks[1].startswith("#43 Titel 43 |"))

    def test_failing_issue_prints_nothing_to_stdout(self):
        responses: list[object] = [issue_payload(42), [[]], subprocess.CalledProcessError(1, ["gh"])]
        code, out, err = run_reader(["42", "43", "--repo", "acme/demo", "--format", "text"], responses)
        self.assertEqual((1, ""), (code, out))
        self.assertIn("Issue read failed: 43: ", err)

    def test_invalid_inputs_never_call_github(self):
        for value in ["0", "-1", "42;echo nope", "https://example.com/a/b/issues/42"]:
            with self.subTest(value=value), patch.object(reader, "gh_json") as api:
                with self.assertRaises(ValueError):
                    reader.resolve_issue(value, "acme/demo")
                api.assert_not_called()


class SonarTests(unittest.TestCase):
    def test_http_request_has_timeout_encodes_parameters_and_keeps_auth_in_header(self):
        with (
            patch.dict(sonar.os.environ, {"SONAR_TOKEN": "test-only-token"}),
            patch.object(sonar.urllib.request, "urlopen", return_value=io.BytesIO(b'{"ok": true}')) as http,
        ):
            self.assertEqual({"ok": True}, sonar.request("issues/search", {"componentKeys": "a/b", "p": 1}))
        request = http.call_args.args[0]
        self.assertIn("componentKeys=a%2Fb", request.full_url)
        self.assertNotIn("test-only-token", request.full_url)
        self.assertTrue(request.get_header("Authorization").startswith("Basic "))
        self.assertEqual(30, http.call_args.kwargs["timeout"])

    def test_cli_reports_successful_snapshot_and_network_failure(self):
        args = ["read_sonar.py", "--project", "demo", "--pr", "42", "--head", HEAD]
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
            patch.object(
                sonar,
                "request",
                side_effect=[
                    listing(HEAD),
                    {"projectStatus": {"status": "OK"}},
                    {"issues": [], "paging": {"pageIndex": 1, "total": 0}},
                    {"hotspots": [], "paging": {"pageIndex": 1, "total": 0}},
                ],
            ),
        ):
            self.assertEqual(0, sonar.main())
            result = json.loads(out.getvalue())
            self.assertTrue(result["headShaVerified"])
            self.assertEqual(HEAD, result["headSha"]["analysed"])
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
            patch.object(sonar, "request", side_effect=OSError("network failed")),
        ):
            self.assertEqual(1, sonar.main())
            self.assertIn("network failed", err.getvalue())

    def test_issues_and_hotspots_both_paginate(self):
        def response(endpoint, params):
            if endpoint.startswith("project_pull_requests"):
                return listing(HEAD)
            if endpoint.startswith("qualitygates"):
                return {"projectStatus": {"status": "OK"}}
            key = "issues" if endpoint.startswith("issues") else "hotspots"
            page = params["p"]
            return {key: [{"key": f"{key}-{page}"}], "paging": {"pageIndex": page, "total": 2}}

        with patch.object(sonar, "request", side_effect=response):
            result = sonar.read_sonar("demo", 42, HEAD)
        self.assertEqual(2, len(result["issues"]))
        self.assertEqual(2, len(result["hotspots"]))
        self.assertTrue(result["headShaVerified"])

    def test_incomplete_paging_and_http_failure_cannot_look_green(self):
        with (
            patch.object(sonar, "request", return_value={"issues": [], "paging": {"pageIndex": 1, "total": 2}}),
            self.assertRaises(ValueError),
        ):
            sonar.pages("issues/search", {}, "issues")
        with patch.object(sonar, "request", side_effect=OSError("unavailable")), self.assertRaises(OSError):
            sonar.read_sonar("demo", 42, HEAD)

    def test_head_sha_is_verified_only_for_the_identical_analysed_commit(self):
        cases = [
            (listing(HEAD), "verified", HEAD),
            (listing(OLD), "stale", OLD),
            ({"pullRequests": [{"key": "41", "commit": {"sha": HEAD}}]}, "unknown", None),
            ({"pullRequests": [{"key": "42", "commit": None}]}, "unknown", None),
            ({"pullRequests": [{"key": "42"}]}, "unknown", None),
        ]
        for response, expected, analysed in cases:
            with (
                self.subTest(expected=expected, analysed=analysed),
                patch.object(sonar, "request", return_value=response),
            ):
                check = sonar.head_check(sonar.pull_request_analysis("demo", 42), HEAD)
            self.assertEqual((expected, analysed, HEAD), (check["result"], check["analysed"], check["expected"]))
        self.assertEqual(
            "2026-12-01T10:00:00+0000", sonar.head_check(listing(HEAD)["pullRequests"][0], HEAD)["analysisDate"]
        )

    def test_green_gate_of_a_stale_analysis_is_not_verified(self):
        def response(endpoint, params):
            if endpoint.startswith("project_pull_requests"):
                return listing(OLD)
            if endpoint.startswith("qualitygates"):
                return {"projectStatus": {"status": "OK"}}
            key = "issues" if endpoint.startswith("issues") else "hotspots"
            return {key: [], "paging": {"pageIndex": 1, "total": 0}}

        with patch.object(sonar, "request", side_effect=response):
            result = sonar.read_sonar("demo", 42, HEAD)
        self.assertEqual("OK", result["projectStatus"]["status"])
        self.assertEqual(("stale", False), (result["headSha"]["result"], result["headShaVerified"]))

    def test_listing_failure_and_invalid_head_fail_the_cli(self):
        args = ["read_sonar.py", "--project", "demo", "--pr", "42", "--head", HEAD]
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
            patch.object(sonar, "request", side_effect=OSError("listing down")),
        ):
            self.assertEqual(1, sonar.main())
            self.assertIn("listing down", err.getvalue())
        with patch.object(sys, "argv", args[:-1] + ["abc123"]), patch.object(sys, "stderr", new_callable=io.StringIO):
            with self.assertRaises(SystemExit):
                sonar.main()


class WorktreeTests(unittest.TestCase):
    def test_cli_creates_worktree_and_reports_collision_without_traceback(self):
        args = self.cli_args(self.home / "cli")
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
        (self.clone / "file").write_text(USER_EDITS)

    def cli_args(self, target):
        return ["prepare_worktree.py", "--repo", str(self.clone), "--branch", "fix/cli", "--path", str(target)]

    def exclude(self, rules):
        (self.clone / ".git" / "info" / "exclude").write_text(rules)

    def run_git(self, cwd, *args):
        return subprocess.run(["git", "-C", str(cwd), *args], check=True, capture_output=True, text=True).stdout.strip()

    def test_uses_fresh_remote_sha_without_touching_user_branch_or_edits(self):
        previous = self.run_git(self.clone, "rev-parse", "HEAD")
        target = self.home / "issue"
        result = worktrees.prepare_worktree(self.clone, "fix/issue-42", target)
        self.assertEqual(self.latest, result["baseSha"])
        self.assertEqual(self.latest, self.run_git(target, "rev-parse", "HEAD"))
        self.assertEqual("second", (target / "file").read_text())
        self.assertEqual(previous, self.run_git(self.clone, "rev-parse", "HEAD"))
        self.assertEqual("main", self.run_git(self.clone, "branch", "--show-current"))
        self.assertEqual(USER_EDITS, (self.clone / "file").read_text())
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
        self.assertEqual(USER_EDITS, (self.clone / "file").read_text())

    def assert_rejected_before_fetch(self, target, branch, error=ValueError):
        status = self.run_git(self.clone, "status", "--short")
        stale = self.run_git(self.clone, "rev-parse", "refs/remotes/origin/main")
        with patch.object(worktrees, "git", wraps=worktrees.git) as spy, self.assertRaises(error) as raised:
            worktrees.prepare_worktree(self.clone, branch, target)
        self.assertNotIn("fetch", [call.args[1] for call in spy.call_args_list])
        self.assertEqual(stale, self.run_git(self.clone, "rev-parse", "refs/remotes/origin/main"))
        self.assertFalse(Path(target).exists())
        self.assertNotIn(branch, self.run_git(self.clone, "branch"))
        self.assertEqual(status, self.run_git(self.clone, "status", "--short"))
        self.assertEqual(USER_EDITS, (self.clone / "file").read_text())
        return raised.exception

    def test_unignored_target_inside_repository_is_rejected_before_fetch(self):
        target = self.clone / NESTED / "nested"
        error = self.assert_rejected_before_fetch(target, "fix/unignored")
        self.assertIn("must be git-ignored", str(error))
        self.assertFalse((self.clone / NESTED).exists())
        args = self.cli_args(target)
        with patch.object(sys, "argv", args), patch.object(sys, "stderr", new_callable=io.StringIO) as err:
            self.assertEqual(1, worktrees.main())
            self.assertIn("must be git-ignored", err.getvalue())

    def test_ignored_target_with_spaces_is_created_from_fresh_remote(self):
        self.exclude("my worktrees/\n")
        target = self.clone / "my worktrees" / "issue 1"
        result = worktrees.prepare_worktree(self.clone, "fix/ignored", target)
        self.assertEqual(self.latest, result["baseSha"])
        self.assertEqual(self.latest, self.run_git(target, "rev-parse", "HEAD"))
        self.assertEqual("M file", self.run_git(self.clone, "status", "--short"))

    def test_negated_ignore_rule_rejects_target(self):
        self.exclude(".worktrees/*\n!.worktrees/keep\n")
        self.assert_rejected_before_fetch(self.clone / NESTED / "keep", "fix/negated")

    def test_newline_in_path_cannot_smuggle_an_ignored_path(self):
        # Newline-separated stdin would read "ignored/x" as a second, ignored path.
        self.exclude("ignored/\n")
        self.assert_rejected_before_fetch(self.clone / "plain\nignored" / "x", "fix/newline")

    def test_symlinks_are_checked_at_their_real_target(self):
        outside = self.home / "outside"
        outside.mkdir()
        self.exclude("link\n")
        (self.clone / "link").symlink_to(outside)
        result = worktrees.prepare_worktree(self.clone, "fix/external-real", self.clone / "link" / "wt")
        self.assertEqual(str(outside / "wt"), result["worktree"])
        alias = self.home / "alias"
        alias.symlink_to(self.clone)
        self.assert_rejected_before_fetch(alias / "unignored", "fix/internal-real")

    def test_ignore_check_errors_never_count_as_approval(self):
        real_run = subprocess.run

        def failing(code=None, timeout=False):
            def run(args, **kwargs):
                if args[:2] != ["git", "check-ignore"]:
                    return real_run(args, **kwargs)
                self.assertEqual(["git", "check-ignore", "-q", "--no-index", "--stdin", "-z"], args)
                self.assertTrue(kwargs["input"].endswith("\0"))
                if timeout:
                    raise subprocess.TimeoutExpired(args, kwargs["timeout"])
                return subprocess.CompletedProcess(args, code, "", "fatal: broken")

            return run

        target = self.clone / NESTED / "x"
        self.exclude(".worktrees/\n")
        with patch.object(worktrees.subprocess, "run", side_effect=failing(code=128)):
            self.assert_rejected_before_fetch(target, "fix/code-128", subprocess.CalledProcessError)
        with patch.object(worktrees.subprocess, "run", side_effect=failing(timeout=True)):
            self.assert_rejected_before_fetch(target, "fix/timeout", subprocess.TimeoutExpired)
        args = self.cli_args(target)
        with (
            patch.object(worktrees.subprocess, "run", side_effect=failing(timeout=True)),
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
        ):
            self.assertEqual(1, worktrees.main())
            self.assertIn("timed out", err.getvalue())
        with (
            patch.object(worktrees.subprocess, "run", side_effect=failing(code=128)),
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
        ):
            self.assertEqual(1, worktrees.main())
            self.assertIn("check-ignore", err.getvalue())
            self.assertIn("fatal: broken", err.getvalue())


class LayerTests(unittest.TestCase):
    def test_invalid_metadata_and_missing_sources_fail_closed(self):
        self.skill("a", 1)
        self.registry(a={"layer": 1, "calls": []}, absent={"layer": 2, "calls": []})
        path = self.home / "a/SKILL.md"
        original = path.read_text()
        path.write_text(original.replace('layer: "1"', "layer: true"))
        errors = layers.validate(self.root)
        self.assertTrue(any("layer must be an integer" in e for e in errors))
        self.assertTrue(any("has no SKILL.md" in e for e in errors))
        path.write_text(original.replace("direct_skills: []", 'direct_skills: "not-a-list"'))
        self.assertTrue(any("list of nonempty strings" in e for e in layers.validate(self.root)))
        path.write_text(original.replace("direct_skills: []", 'direct_skills: ["missing", "missing"]'))
        self.assertTrue(any("duplicate calls" in e for e in layers.validate(self.root)))

    def test_missing_frontmatter_broken_links_and_identity_mismatch_are_reported(self):
        self.skill("a", 1)
        self.registry(a={"layer": 1, "calls": []})
        skill = self.home / "a/SKILL.md"
        skill.write_text("no frontmatter")
        self.assertTrue(any("missing YAML" in e for e in layers.validate(self.root)))
        skill.write_text(
            '---\nname: wrong\nmetadata:\n  layer: "2"\n  direct_skills: []\n  direct_scripts: []\n---\n[broken](../missing/SKILL.md)\n'
        )
        errors = layers.validate(self.root)
        for expected in ["name disagree", "differs from skill metadata", "broken skill link"]:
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
            f'---\nname: {name}\nmetadata:\n  layer: "{layer}"\n  direct_skills: []\n  direct_scripts: []\n---\n{body}\n'
        )
        (self.root / ".claude/skills" / name).symlink_to("../../.agents/skills/" + name)

    def registry(self, **skills):
        for name, spec in skills.items():
            spec.setdefault("scripts", [])
            path = self.home / name / "SKILL.md"
            if path.exists():
                path.write_text(
                    path.read_text().replace("direct_skills: []", "direct_skills: " + json.dumps(spec["calls"]))
                )
        (self.home / "layers.json").write_text(json.dumps({"version": 2, "skills": skills}))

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

    def test_graph_exports_only_direct_edges_and_is_order_independent(self):
        self.skill("entry", 5)
        self.skill("base", 1)
        self.skill("other", 1)
        runner = self.root / "scripts/run.py"
        runner.parent.mkdir()
        runner.write_text("import helper\n")
        (runner.parent / "helper.py").write_text("# imported, not invoked by a skill\n")
        self.registry(
            entry={"layer": 5, "calls": ["base", "other"]},
            other={"layer": 1, "calls": []},
            base={"layer": 1, "calls": [], "scripts": ["scripts/run.py"]},
        )
        path = self.home / "base/SKILL.md"
        path.write_text(path.read_text().replace("direct_scripts: []", 'direct_scripts: ["scripts/run.py"]'))
        registry, errors = layers.load_registry(self.root)
        self.assertEqual([], errors)
        graph = layers.call_graph(registry)
        self.assertEqual(4, len(graph["nodes"]))
        self.assertEqual(
            [("skill:base", "script:scripts/run.py"), ("skill:entry", "skill:base"), ("skill:entry", "skill:other")],
            [(e["source"], e["target"]) for e in graph["edges"]],
        )
        permuted = dict(registry, skills=dict(reversed(list(registry["skills"].items()))))
        permuted["skills"]["entry"] = dict(registry["skills"]["entry"], calls=["other", "base"])
        self.assertEqual(json.dumps(graph), json.dumps(layers.call_graph(permuted)))
        self.assertEqual(layers.mermaid(graph), layers.mermaid(layers.call_graph(permuted)))
        self.assertIn('subgraph scripts["Skripte"]', layers.mermaid(graph))
        self.assertNotIn("helper.py", layers.mermaid(graph))

    def test_missing_duplicate_or_malformed_call_lists_are_rejected(self):
        self.skill("a", 1)
        path = self.home / "a/SKILL.md"
        original = path.read_text()
        for value in ["{}", "null", "[true]", '[""]', "['not-json']", '["x", "x"]']:
            with self.subTest(value=value):
                path.write_text(original.replace("direct_scripts: []", "direct_scripts: " + value))
                self.assertTrue(layers.load_registry(self.root)[1])
        for replacement in ["", "  direct_scripts: []\n  direct_scripts: []"]:
            path.write_text(original.replace("  direct_scripts: []", replacement))
            self.assertTrue(layers.load_registry(self.root)[1])
        path.write_text(original.replace("direct_scripts: []", 'direct_scripts: [\n    "scripts/run.py"\n  ]'))
        self.assertEqual(["scripts/run.py"], layers.read_metadata("a", path.read_text())["scripts"])

    def test_script_paths_cannot_escape_repository_or_hide_missing_files(self):
        outside = self.root.parent / (self.root.name + "-outside.py")
        outside.write_text("# outside\n")
        self.addCleanup(outside.unlink)
        (self.root / "escape.py").symlink_to(outside)
        for script in [
            "../outside.py",
            str(outside),
            "escape.py",
            "missing.py",
            "./escape.py",
            "scripts/*.py",
            "x.py --arg",
        ]:
            with self.subTest(script=script):
                self.assertTrue(layers.validate_scripts("a", [script], self.root))

    def test_cli_detects_drift_regenerates_and_exports_without_mutating_sources(self):
        self.skill("a", 1)
        self.registry(a={"layer": 1, "calls": []})
        script = self.copy_cli()
        registry_path = self.home / "layers.json"
        registry_path.write_text('{"version": 1, "skills": {}}')

        def run(*args):
            return subprocess.run([sys.executable, str(script), *args], capture_output=True, text=True, check=False)

        result = run("--format", "json")
        self.assertEqual(1, result.returncode)
        self.assertEqual("", result.stdout)
        self.assertIn("--write-registry", result.stderr)
        self.assertEqual('{"version": 1, "skills": {}}', registry_path.read_text())
        self.assertEqual(0, run("--write-registry").returncode)
        before = registry_path.read_bytes()
        result = run("--format", "json")
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("skill:a", json.loads(result.stdout)["nodes"][0]["id"])
        self.assertEqual(result.stdout, run("--format", "json").stdout)
        self.assertEqual(0, run("--format", "mermaid").returncode)
        self.assertEqual(before, registry_path.read_bytes())
        path = self.home / "a/SKILL.md"
        path.write_text(path.read_text().replace("direct_scripts: []", 'direct_scripts: ["missing.py"]'))
        self.assertEqual(1, run("--write-registry").returncode)
        self.assertEqual(before, registry_path.read_bytes())

    def copy_cli(self):
        script = self.root / "scripts/check_skill_layers.py"
        script.parent.mkdir(exist_ok=True)
        script.write_bytes((ROOT / "scripts/check_skill_layers.py").read_bytes())
        (script.parent / "skill_graph.html").write_bytes((ROOT / "scripts/skill_graph.html").read_bytes())
        return script

    def test_html_snapshot_refreshes_from_metadata_and_cli_rejects_stale_output(self):
        self.skill("a", 1)
        self.registry(a={"layer": 1, "calls": []})
        script = self.copy_cli()

        def run(*args):
            return subprocess.run([sys.executable, str(script), *args], capture_output=True, text=True, check=False)

        self.assertEqual(0, run("--write-registry").returncode)
        snapshot = self.root / "docs/skill-graph.html"
        before = snapshot.read_bytes()
        exported = run("--format", "html")
        self.assertEqual(0, exported.returncode, exported.stderr)
        self.assertEqual(before, exported.stdout.encode())
        self.assertEqual(0, run("--write-registry").returncode)
        self.assertEqual(before, snapshot.read_bytes())
        self.skill("b", 2)
        self.registry(a={"layer": 1, "calls": []}, b={"layer": 2, "calls": []})
        result = run("--format", "html")
        self.assertEqual(1, result.returncode)
        self.assertEqual("", result.stdout)
        self.assertIn("docs/skill-graph.html", result.stderr)
        self.assertEqual(before, snapshot.read_bytes())
        self.assertEqual(0, run("--write-registry").returncode)
        after = snapshot.read_bytes()
        self.assertNotEqual(before, after)
        self.assertIn(b'"id":"skill:b"', after)
        snapshot.unlink()
        self.assertEqual(1, run().returncode)
        self.assertEqual(0, run("--write-registry").returncode)
        self.assertEqual(after, snapshot.read_bytes())
        template = script.parent / "skill_graph.html"
        template.write_text(template.read_text() + "\n<!-- template update -->\n")
        self.assertEqual(1, run().returncode)
        self.assertEqual(0, run("--write-registry").returncode)
        self.assertTrue(snapshot.read_text().endswith("<!-- template update -->\n"))
        registry_before = (self.home / "layers.json").read_bytes()
        snapshot_before = snapshot.read_bytes()
        template.write_text(template.read_text().replace("__SKILL_GRAPH_DATA__", "missing"))
        self.assertEqual(1, run("--write-registry").returncode)
        self.assertEqual(registry_before, (self.home / "layers.json").read_bytes())
        self.assertEqual(snapshot_before, snapshot.read_bytes())

    def test_html_embeds_inert_roundtrippable_json_without_network_dependencies(self):
        graph = {
            "version": 1,
            "nodes": [
                {
                    "id": "skill:example",
                    "kind": "skill",
                    "layer": 1,
                    "name": "</script><img src=x onerror=alert(1)> & \u2028\u2029",
                }
            ],
            "edges": [],
        }
        rendered = layers.render_html(graph)
        data = rendered.split('<script id="graph-data" type="application/json">', 1)[1].split("</script>", 1)[0]
        self.assertEqual(graph, json.loads(data))
        self.assertNotIn("<", data)
        self.assertNotIn("&", data)
        self.assertNotIn("\u2028", data)
        self.assertNotIn("\u2029", data)
        self.assertNotIn("<script src=", rendered)
        self.assertNotIn("https://", rendered)

    def test_cli_cannot_redirect_registry_writes_to_another_repository(self):
        script = self.copy_cli()
        with tempfile.TemporaryDirectory() as foreign:
            outside_registry = Path(foreign) / ".agents/skills/layers.json"
            outside_registry.parent.mkdir(parents=True)
            outside_registry.write_text("keep this registry")
            result = subprocess.run(
                [sys.executable, str(script), "--root", foreign, "--write-registry"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(2, result.returncode, result.stderr)
            self.assertIn("unrecognized arguments", result.stderr)
            self.assertEqual("keep this registry", outside_registry.read_text())


if __name__ == "__main__":
    unittest.main()
