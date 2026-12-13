"""Offline tests for the stale-checkout SessionStart notice with a local bare remote."""

import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".agents/hooks/stale_checkout_notice.py"
GRAPHIFY_SCRIPT = ".agents/hooks/graphify_session_start.py"
CONFIGS = [".claude/settings.json", ".codex/hooks.json"]
hook = load_script("stale_checkout_notice", SCRIPT)

UNCONFIRMED = "nicht bestätigt"
BEHIND_ONE = "1 Commits hinter origin/main"
EVENT = "SessionStart"
HOOKS = "hooks"
COMMAND = "command"
ORIGIN = "origin"
OUTPUT = "hookSpecificOutput"
CONTEXT = "additionalContext"
SYSTEM = "systemMessage"
NESTED = "nested dir"


class StaleCheckoutNoticeTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        home = self.base / "home"
        home.mkdir()
        self.environment = dict(
            os.environ,
            HOME=str(home),
            GIT_CONFIG_NOSYSTEM="1",
            GIT_AUTHOR_NAME="Test",
            GIT_AUTHOR_EMAIL="test@example.invalid",
            GIT_COMMITTER_NAME="Test",
            GIT_COMMITTER_EMAIL="test@example.invalid",
        )
        self.environment.pop("GIT_DIR", None)
        self.remote = self.base / "remote with spaces.git"
        self.run_git(self.base, "init", "-q", "--bare", "-b", "main", str(self.remote))
        seed = self.base / "seed"
        self.run_git(self.base, "clone", "-q", str(self.remote), str(seed))
        self.commit(seed, "first")
        self.run_git(seed, "push", "-q", ORIGIN, "HEAD:main")
        self.upstream = seed
        self.clone = self.base / "clone with spaces"
        self.run_git(self.base, "clone", "-q", str(self.remote), str(self.clone))

    def run_git(self, cwd, *args):
        return subprocess.run(
            ["git", "-c", "commit.gpgsign=false", *args],
            cwd=cwd,
            env=self.environment,
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()

    def head(self, repo):
        return self.run_git(repo, "rev-parse", "HEAD")

    def commit(self, repo, name):
        (repo / f"{name}.txt").write_text(name)
        self.run_git(repo, "add", f"{name}.txt")
        self.run_git(repo, "commit", "-qm", name)

    def advance_remote(self):
        self.commit(self.upstream, "remote-change")
        self.run_git(self.upstream, "push", "-q", ORIGIN, "HEAD:main")

    def snapshot(self):
        return {
            "head": self.head(self.clone),
            "branch": self.run_git(self.clone, "symbolic-ref", "-q", "--short", "HEAD"),
            "status": self.run_git(self.clone, "status", "--porcelain", "--untracked-files=all"),
            "stash": self.run_git(self.clone, "stash", "list"),
            "reflog": self.run_git(self.clone, "reflog", "--format=%H %gs"),
        }

    def start(self, event):
        stdin = io.StringIO(event if isinstance(event, str) else json.dumps(event))
        output = io.StringIO()
        with (
            patch.object(sys, "stdin", stdin),
            patch.dict(os.environ, self.environment, clear=True),
            redirect_stdout(output),
        ):
            hook.main()
        return output.getvalue()

    def start_in(self, cwd):
        return self.start({"cwd": str(cwd), "hook_event_name": EVENT})

    def payload(self, output):
        data = json.loads(output)
        self.assertEqual(EVENT, data[OUTPUT]["hookEventName"])
        return data

    def context(self, output):
        return self.payload(output)[OUTPUT][CONTEXT]

    def assert_warning(self, output):
        data = self.payload(output)
        self.assertIn(UNCONFIRMED, data[SYSTEM])
        self.assertIn(UNCONFIRMED, data[OUTPUT][CONTEXT])
        self.assertNotIn(str(self.remote), output)
        return data

    def test_one_commit_behind_reports_count_and_keeps_checkout(self):
        (self.clone / "dirty.txt").write_text("local work")
        self.advance_remote()
        before = self.snapshot()
        data = self.payload(self.start_in(self.clone))
        context = data[OUTPUT][CONTEXT]
        self.assertIn(BEHIND_ONE, context)
        self.assertIn(before["head"][:12], context)
        self.assertIn(self.head(self.upstream)[:12], context)
        self.assertIn("Skills und Regeln", context)
        self.assertNotIn(SYSTEM, data)
        self.assertEqual(before, self.snapshot())

    def test_current_checkout_and_feature_branch_containing_main_are_silent(self):
        self.assertEqual("", self.start_in(self.clone))
        self.run_git(self.clone, "switch", "-q", "-c", "feature")
        self.commit(self.clone, "feature-work")
        self.assertEqual("", self.start_in(self.clone))

    def test_divergence_names_missing_and_own_commits_without_fast_forward(self):
        self.commit(self.clone, "local")
        self.advance_remote()
        before = self.snapshot()
        context = self.context(self.start_in(self.clone))
        self.assertIn("1 main-Commits fehlen", context)
        self.assertIn("1 eigene Commits", context)
        self.assertIn("Fast-forward ist nicht möglich", context)
        self.assertNotIn("hinter origin/main", context)
        self.assertEqual(before, self.snapshot())

    def test_subdirectory_with_spaces_resolves_repository(self):
        nested = self.clone / NESTED
        nested.mkdir()
        self.advance_remote()
        context = self.context(self.start_in(nested))
        self.assertIn(str(self.clone.resolve()), context)
        self.assertIn(BEHIND_ONE, context)

    def test_fetch_failure_warns_without_remote_url(self):
        shutil.rmtree(self.remote)
        before = self.snapshot()
        data = self.assert_warning(self.start_in(self.clone))
        self.assertIn("origin/main konnte nicht geholt werden", data[SYSTEM])
        self.assertEqual(before, self.snapshot())

    def test_fetch_timeout_warns(self):
        timeout = subprocess.TimeoutExpired("git", hook.FETCH_TIMEOUT)
        original = subprocess.run

        def fake_run(args, **kwargs):
            if args[:2] == ["git", "fetch"]:
                raise timeout
            return original(args, **kwargs)

        with patch.object(hook.subprocess, "run", side_effect=fake_run):
            data = self.assert_warning(self.start_in(self.clone))
        self.assertIn(f"nach {hook.FETCH_TIMEOUT} s abgebrochen", data[SYSTEM])

    def test_script_exits_zero_on_warning(self):
        result = subprocess.run(
            [sys.executable, str(SCRIPT)],
            cwd=self.base,
            env=self.environment,
            input="not json",
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
        self.assertEqual(0, result.returncode, result.stderr)
        self.assert_warning(result.stdout)

    def test_exhausted_total_budget_warns_before_client_timeout(self):
        self.assertLess(hook.TOTAL_BUDGET, 60)
        with patch.object(hook, "TOTAL_BUDGET", 0):
            data = self.assert_warning(self.start_in(self.clone))
        self.assertIn("Zeitbudget", data[SYSTEM])

    def test_missing_main_on_remote_or_missing_origin_warns(self):
        empty = self.base / "empty.git"
        self.run_git(self.base, "init", "-q", "--bare", str(empty))
        self.run_git(self.clone, "remote", "set-url", ORIGIN, str(empty))
        self.assert_warning(self.start_in(self.clone))
        self.run_git(self.clone, "remote", "remove", ORIGIN)
        self.assert_warning(self.start_in(self.clone))

    def test_missing_git_warns(self):
        with patch.dict(self.environment, PATH=str(self.base / "no-bin")):
            data = self.assert_warning(self.start_in(self.clone))
        self.assertIn("Git ist nicht verfügbar", data[SYSTEM])

    def test_non_repository_and_invalid_events_warn(self):
        outside = self.base / "outside"
        outside.mkdir()
        cases = [
            {"cwd": str(outside)},
            {"cwd": str(self.base / "missing")},
            {"cwd": 42},
            "[]",
            "not json",
        ]
        for event in cases:
            with self.subTest(event=event):
                self.assert_warning(self.start(event))

    def test_both_clients_run_helper_next_to_graphify_hook(self):
        local = self.clone / ".agents/hooks/stale_checkout_notice.py"
        local.parent.mkdir(parents=True)
        shutil.copyfile(SCRIPT, local)
        self.advance_remote()
        nested = self.clone / NESTED
        nested.mkdir()
        for config in CONFIGS:
            with self.subTest(config=config):
                groups = json.loads((ROOT / config).read_text())[HOOKS][EVENT]
                handlers = [handler for group in groups for handler in group[HOOKS]]
                self.assertIn(GRAPHIFY_SCRIPT, groups[0][HOOKS][0][COMMAND])
                notices = [h for h in handlers if "stale_checkout_notice.py" in h[COMMAND]]
                self.assertEqual(1, len(notices))
                group = next(g for g in groups if notices[0] in g[HOOKS])
                for source in ["startup", "resume", "clear", "compact", "fork"]:
                    self.assertTrue(re.fullmatch(group["matcher"], source))
                result = subprocess.run(  # noqa: S602 (runs the hook command as the harness does)
                    notices[0][COMMAND],
                    shell=True,
                    cwd=nested,
                    env=self.environment,
                    input=json.dumps({"cwd": str(nested)}),
                    capture_output=True,
                    text=True,
                    check=True,
                    timeout=60,
                )
                context = self.context(result.stdout)
                self.assertIn(BEHIND_ONE, context)


if __name__ == "__main__":
    unittest.main()
