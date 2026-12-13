"""Exercise both client entrypoints against isolated Git repos and a fake CLI."""

import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from contextlib import chdir, redirect_stdout
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from tests.skills.script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".agents/hooks/graphify_session_start.py"
hook = load_script("graphify_session_start", SCRIPT)

SEEDED = "AST-Cache aus aktuellstem Checkout übernommen"
BACKGROUND = "läuft im Hintergrund weiter"
WARNING_KEY = "systemMessage"
EMPTY_JSON = "{}"
GRAPH_JSON = "graphify-out/graph.json"
REAL_START_WORKER = hook.start_worker

FAKE_CLI = """#!/usr/bin/env python3
import json, os, sys, time
from pathlib import Path
assert sys.argv[1:] == ['extract', '.', '--code-only', '--no-cluster', '--max-workers', '2']
assert os.environ['GRAPHIFY_NO_AUTO_REFRESH'] == '1'
out = Path('graphify-out')
cache = out / 'cache' / 'ast'
seen = sorted(entry.name for entry in cache.iterdir()) if cache.is_dir() else []
(out / 'seen-cache').write_text(','.join(seen))
busy = out / 'building'
busy.mkdir()
time.sleep(float(Path('slow').read_text()) if Path('slow').exists() else 0.1)
if Path('fail').exists():
    print('extraction failed')
    busy.rmdir()
    sys.exit(7)
nodes = [{'id': f.name, 'label': f.read_text()} for f in Path('.').glob('*.py')]
(out / 'graph.json').write_text(json.dumps({'nodes': nodes, 'edges': []}))
with (out / 'calls').open('a') as calls:
    calls.write(str(Path.cwd()) + '\\n')
busy.rmdir()
"""


class GraphifySessionStartTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.repo = self.base / "repo with spaces"
        self.repo.mkdir()
        self.git("init", "-q")
        (self.repo / ".gitignore").write_text("graphify-out/\nslow\nfail\n")
        (self.repo / "sample.py").write_text("def before(): pass\n")
        (self.repo / "notes.md").write_text("not code")
        local_script = self.repo / ".agents/hooks/graphify_session_start.py"
        local_script.parent.mkdir(parents=True)
        shutil.copyfile(SCRIPT, local_script)
        self.bin = self.base / "bin"
        self.bin.mkdir()
        executable = self.bin / "graphify"
        executable.write_text(FAKE_CLI)
        executable.chmod(0o755)
        self.environment = dict(os.environ, PATH=str(self.bin) + os.pathsep + os.environ["PATH"])
        environment = patch.dict(os.environ, self.environment)
        environment.start()
        self.addCleanup(environment.stop)
        # Workers run as threads of the test process, so coverage measures them.
        self.workers = []
        self.addCleanup(self.join_workers)
        in_process = patch.object(hook, "start_worker", side_effect=self.start_thread)
        self.in_process = in_process.start()
        self.addCleanup(in_process.stop)

    def start_thread(self, root, run_id):
        thread = threading.Thread(target=hook.run_worker, args=(root, run_id))
        thread.start()
        self.workers.append(thread)

    def join_workers(self):
        for thread in self.workers:
            thread.join(timeout=30)

    def git(self, *args, cwd=None):
        return subprocess.run(["git", *args], cwd=cwd or self.repo, check=True, capture_output=True, text=True)

    def start(self, cwd=None):
        cwd = cwd or self.repo
        event = io.StringIO(json.dumps({"cwd": str(cwd), "hook_event_name": "SessionStart"}))
        output = io.StringIO()
        with patch.object(sys, "stdin", event), redirect_stdout(output):
            self.assertEqual(0, hook.main([]))
        return SimpleNamespace(stdout=output.getvalue())

    def wait(self, cwd=None):
        output = io.StringIO()
        with chdir(cwd or self.repo), redirect_stdout(output):
            code = hook.main(["--wait"])
        return code, output.getvalue()

    def context(self, result):
        return json.loads(result.stdout)["hookSpecificOutput"]["additionalContext"]

    def status(self, root=None):
        return json.loads(((root or self.repo) / "graphify-out/session-start.status").read_text())

    def test_both_client_commands_work_from_subdirectory_with_spaces(self):
        subdir = self.repo / "nested"
        subdir.mkdir()
        for config in [".claude/settings.json", ".codex/hooks.json"]:
            data = json.loads((ROOT / config).read_text())
            handler = data["hooks"]["SessionStart"][0]["hooks"][0]
            result = subprocess.run(  # noqa: S602 (runs the hook command as the harness does)
                handler["command"],
                shell=True,
                cwd=subdir,
                env=self.environment,
                input=json.dumps({"cwd": str(subdir)}),
                capture_output=True,
                text=True,
                check=True,
                timeout=60,
            )
            self.assertIn("Code-only aktualisiert", self.context(result))
        self.assertTrue((self.repo / GRAPH_JSON).is_file())
        self.assertFalse((subdir / "graphify-out").exists())

    def test_detached_worker_outlives_the_hook(self):
        (self.repo / "slow").write_text("1")
        with patch.object(hook, "start_worker", new=REAL_START_WORKER), patch.object(hook, "SYNC_BUDGET", 0.2):
            result = self.start()
        self.assertIn(BACKGROUND, self.context(result))
        self.assertFalse((self.repo / GRAPH_JSON).exists())
        code, output = self.wait()
        self.assertEqual(0, code, output)
        self.assertTrue((self.repo / GRAPH_JSON).is_file())

    def test_success_hint_separates_code_navigation_from_markdown(self):
        context = self.context(self.start())
        self.assertIn("Zur Code-Navigation graphify query verwenden", context)
        self.assertIn("dort direkt git grep", context)
        (self.repo / "fail").touch()
        warning = self.context(self.start())
        self.assertNotIn("Code-Navigation", warning)
        self.assertNotIn("git grep", warning)

    def test_both_clients_refresh_for_all_session_start_sources(self):
        for config in [".claude/settings.json", ".codex/hooks.json"]:
            data = json.loads((ROOT / config).read_text())
            groups = data["hooks"]["SessionStart"]
            for source in ["startup", "resume", "clear", "compact", "fork"]:
                with self.subTest(config=config, source=source):
                    self.assertTrue(any(re.fullmatch(group["matcher"], source) for group in groups))

    def test_fresh_clone_and_changed_or_deleted_code_are_refreshed(self):
        self.start()
        (self.repo / "sample.py").unlink()
        (self.repo / "new.py").write_text("def after(): pass\n")
        self.start()
        graph = json.loads((self.repo / GRAPH_JSON).read_text())
        self.assertEqual([{"id": "new.py", "label": "def after(): pass\n"}], graph["nodes"])
        self.assertEqual("", self.git("ls-files", "graphify-out").stdout)
        self.assertEqual("", self.git("status", "--short", "--untracked-files=all", "--", "graphify-out").stdout)

    def test_missing_ignore_or_tracked_graph_prevents_extraction(self):
        (self.repo / ".gitignore").write_text("")
        result = self.start()
        self.assertIn("muss unversioniert", self.context(result))
        self.assertFalse((self.repo / "graphify-out").exists())
        (self.repo / ".gitignore").write_text("graphify-out/\n")
        self.start()
        self.git("add", "-f", GRAPH_JSON)
        self.assertIn("muss unversioniert", self.context(self.start()))

    def test_cli_failure_warns_about_stale_graph_and_wait_fails(self):
        self.start()
        before = (self.repo / GRAPH_JSON).read_bytes()
        (self.repo / "fail").touch()
        result = self.start()
        self.assertIn("nicht als aktuell bestätigt", self.context(result))
        self.assertIn("Exit 7", json.loads(result.stdout)[WARNING_KEY])
        self.assertEqual(before, (self.repo / GRAPH_JSON).read_bytes())
        self.assertIn("extraction failed", (self.repo / "graphify-out/session-start.log").read_text())
        code, output = self.wait()
        self.assertEqual(1, code)
        self.assertIn("Exit 7", output)

    def test_missing_cli_and_unexpected_error_report_explicit_failure(self):
        for error in [RuntimeError("Graphify fehlt"), subprocess.TimeoutExpired("git", 10)]:
            with (
                self.subTest(error=type(error).__name__),
                patch.object(hook, "session_start", side_effect=error),
                patch.object(sys, "stdin", io.StringIO(EMPTY_JSON)),
                patch.object(hook, "report") as report,
            ):
                self.assertEqual(0, hook.main([]))
                self.assertIsNotNone(report.call_args.args[1])

    def test_cli_fallback_and_missing_installation(self):
        home = self.base / "home"
        with patch.object(hook.shutil, "which", return_value=None), patch.object(hook.Path, "home", return_value=home):
            with self.assertRaises(RuntimeError):
                hook.graphify_command()
            local = home / ".local/bin" / ("graphify.exe" if os.name == "nt" else "graphify")
            local.parent.mkdir(parents=True)
            local.touch()
            self.assertEqual(str(local), hook.graphify_command())

    def test_slow_build_continues_in_background_and_wait_returns_it(self):
        (self.repo / "slow").write_text("1.5")
        began = time.monotonic()
        with patch.object(hook, "SYNC_BUDGET", 0.3):
            result = self.start()
        self.assertLessEqual(time.monotonic() - began, 0.3 + 3)
        self.assertIn(BACKGROUND, self.context(result))
        self.assertIn("--wait", json.loads(result.stdout)[WARNING_KEY])
        self.assertNotIn("aktualisiert", self.context(result))
        code, output = self.wait()
        self.assertEqual(0, code, output)
        self.assertTrue((self.repo / GRAPH_JSON).is_file())
        run_id = (self.repo / "graphify-out/session-start.run").read_text()
        self.assertEqual({"run_id": run_id, "state": "done"}, {k: self.status()[k] for k in ("run_id", "state")})

    def test_build_timeout_in_worker_fails_wait(self):
        (self.repo / "slow").write_text("2")
        with patch.object(hook, "BUILD_TIMEOUT", 0.3):
            result = self.start()
            code, output = self.wait()
        self.assertIn("abgebrochen", json.loads(result.stdout)[WARNING_KEY])
        self.assertEqual("failed", self.status()["state"])
        self.assertEqual(1, code)
        self.assertIn("abgebrochen", output)

    def test_parallel_sessions_do_not_overlap_extraction(self):
        (self.repo / "slow").write_text("0.3")
        results = []
        sessions = [threading.Thread(target=lambda: results.append(hook.session_start(self.repo))) for _ in range(2)]
        for session in sessions:
            session.start()
        for session in sessions:
            session.join(timeout=30)
        self.join_workers()
        self.assertEqual(2, len(results))
        for context, warning in results:
            self.assertIsNone(warning)
            self.assertIn("Code-only aktualisiert", context)
        # The older run skips its extract when the newer one already finished.
        calls = (self.repo / "graphify-out/calls").read_text().splitlines()
        self.assertIn(len(calls), (1, 2))

    def test_older_run_skips_extract_after_newer_run_finished(self):
        directory = self.repo / "graphify-out"
        directory.mkdir()
        older, newer = "a" * 32, "b" * 32
        (directory / "session-start.run").write_text(newer)
        hook.publish(directory, newer, {"state": "done", "nodes": 1, "edges": 0})
        hook.run_worker(self.repo, older)
        self.assertFalse((directory / "calls").exists())
        self.assertEqual(newer, self.status()["run_id"])
        self.assertEqual(newer, hook.wait_for_run(directory, older, 0)["run_id"])
        self.assertEqual(0, self.wait()[0])

    def test_older_run_still_builds_after_newer_run_failed_to_start(self):
        directory = self.repo / "graphify-out"
        directory.mkdir()
        older, newer = "a" * 32, "b" * 32
        (directory / "session-start.run").write_text(newer)
        hook.publish(directory, newer, {"state": "failed", "error": "Graphify fehlt"})
        self.assertIsNone(hook.wait_for_run(directory, older, 0))
        hook.run_worker(self.repo, older)
        self.assertTrue((directory / "calls").exists())
        self.assertEqual({"run_id": older, "state": "done"}, {k: self.status()[k] for k in ("run_id", "state")})

    def test_missing_cli_replaces_older_success_for_wait(self):
        self.start()
        home = self.base / "empty home"
        with patch.object(hook.shutil, "which", return_value=None), patch.object(hook.Path, "home", return_value=home):
            result = self.start()
        self.assertIn("Graphify fehlt", json.loads(result.stdout)[WARNING_KEY])
        code, output = self.wait()
        self.assertEqual(1, code)
        self.assertIn("Graphify fehlt", output)

    def test_start_failure_keeps_result_of_later_started_run(self):
        newer = "b" * 32

        def overtaken(root, run_id):
            directory = root / "graphify-out"
            (directory / "session-start.run").write_text(newer)
            hook.publish(directory, newer, {"state": "done", "nodes": 1, "edges": 0})
            raise OSError("spawn failed")

        self.in_process.side_effect = overtaken
        self.assertIn("spawn failed", json.loads(self.start().stdout)[WARNING_KEY])
        self.assertEqual(newer, self.status()["run_id"])
        self.assertEqual(0, self.wait()[0])

    def test_status_replace_retries_while_a_reader_holds_the_file(self):
        target = self.base / "status"
        replace = os.replace
        attempts = []

        def busy_once(source, destination):
            attempts.append(source)
            if len(attempts) == 1:
                raise PermissionError("in use")
            replace(source, destination)

        with patch.object(hook.os, "replace", side_effect=busy_once):
            hook.write_atomic(target, "ok")
        self.assertEqual("ok", target.read_text())
        with (
            patch.object(hook.os, "replace", side_effect=PermissionError("in use")),
            patch.object(hook, "REPLACE_ATTEMPTS", 2),
            self.assertRaises(PermissionError),
        ):
            hook.write_atomic(target, "lost")
        self.assertEqual(["status"], [entry.name for entry in self.base.glob("status*")])

    def test_wait_without_run_or_with_lost_worker_fails(self):
        code, output = self.wait()
        self.assertEqual(1, code)
        self.assertIn("Kein Graphify-Sessionstart", output)
        directory = self.repo / "graphify-out"
        directory.mkdir()
        (directory / "session-start.run").write_text("lost")
        with patch.object(hook, "LOST_GRACE", 0.2):
            code, output = self.wait()
        self.assertEqual(1, code)
        self.assertIn("ohne Ergebnis", output)

    def test_wait_times_out_while_lock_is_held(self):
        directory = self.repo / "graphify-out"
        directory.mkdir()
        (directory / "session-start.run").write_text("busy")
        with (
            hook.refresh_lock(directory),
            patch.object(hook, "BUILD_TIMEOUT", 0.2),
            patch.object(hook, "LOCK_TIMEOUT", 0),
        ):
            code, output = self.wait()
        self.assertEqual(1, code)
        self.assertIn("Kein Ergebnis", output)

    def test_wait_outside_repository_fails(self):
        outside = self.base / "outside"
        outside.mkdir()
        self.assertEqual(1, self.wait(outside)[0])

    def test_worker_entrypoint_validates_run_id(self):
        run_id = "0" * 32
        with chdir(self.repo):
            self.assertEqual(0, hook.main(["--worker", run_id]))
        self.assertEqual(run_id, self.status()["run_id"])
        with chdir(self.repo), self.assertRaises(ValueError):
            hook.main(["--worker", "../escape"])

    def test_linked_worktree_gets_its_own_graph(self):
        linked = self.linked_worktree()
        (linked / "sample.py").write_text("def linked(): pass\n")
        self.start()
        self.start(linked)
        primary = json.loads((self.repo / GRAPH_JSON).read_text())
        secondary = json.loads((linked / GRAPH_JSON).read_text())
        self.assertNotEqual(primary["nodes"], secondary["nodes"])

    def linked_worktree(self, name="linked worktree"):
        if subprocess.run(
            ["git", "rev-parse", "-q", "--verify", "HEAD"], cwd=self.repo, capture_output=True, check=False
        ).returncode:
            self.git("add", ".")
            self.git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "fixture")
        linked = self.base / name
        self.git("worktree", "add", "--detach", str(linked), "HEAD")
        return linked

    def cache(self, root, entry, age=0):
        cache = root / "graphify-out/cache/ast"
        (cache / "nested").mkdir(parents=True)
        (cache / entry).write_text(EMPTY_JSON)
        (cache / "nested" / entry).write_text(EMPTY_JSON)
        (cache / "pending.tmp").write_text("{")
        graph = root / GRAPH_JSON
        graph.write_text('{"nodes": ["foreign"], "edges": []}')
        stamp = time.time() - age
        os.utime(graph, (stamp, stamp))
        return cache

    def seen_cache(self, root):
        return (root / "graphify-out/seen-cache").read_text()

    def test_fresh_worktree_links_cache_of_newest_checkout(self):
        fresh = self.linked_worktree()
        self.cache(self.repo, "main.json", age=10)
        newest = self.cache(self.linked_worktree("newest"), "newest.json", age=1)
        self.cache(self.linked_worktree("older"), "older.json", age=5)
        result = self.start(fresh)
        self.assertEqual("nested,newest.json", self.seen_cache(fresh))
        self.assertIn(SEEDED, self.context(result))
        self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
        linked = fresh / "graphify-out/cache/ast/nested/newest.json"
        self.assertEqual((newest / "nested/newest.json").stat().st_ino, linked.stat().st_ino)
        self.assertNotIn("foreign", json.loads((fresh / GRAPH_JSON).read_text())["nodes"])
        self.assertEqual("", self.git("status", "--short", "--untracked-files=all", cwd=fresh).stdout)

    def test_link_error_copies_files(self):
        fresh = self.linked_worktree()
        source = self.cache(self.repo, "entry.json")
        with patch.object(hook.os, "link", side_effect=OSError(18, "cross-device link")):
            result = self.start(fresh)
        self.assertEqual("entry.json,nested", self.seen_cache(fresh))
        self.assertIn(SEEDED, self.context(result))
        self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
        copied = fresh / "graphify-out/cache/ast/entry.json"
        self.assertNotEqual((source / "entry.json").stat().st_ino, copied.stat().st_ino)

    def test_vanished_entries_are_skipped(self):
        target = self.base / "target"
        for side_effect in [FileNotFoundError(), OSError(18, "cross-device link")]:
            with (
                patch.object(hook.os, "link", side_effect=side_effect),
                patch.object(hook.shutil, "copy2", side_effect=FileNotFoundError()),
            ):
                hook.link_or_copy(self.repo / "missing", target)
        self.assertFalse(target.exists())

    def test_staging_error_falls_back_to_cold_extract_and_logs(self):
        fresh = self.linked_worktree()
        self.cache(self.repo, "entry.json")

        def fail(source, staging):
            staging.mkdir(parents=True)
            (staging / "partial.json").write_text("{")
            raise OSError("disk full")

        with patch.object(hook, "link_tree", side_effect=fail):
            result = self.start(fresh)
        self.assertEqual("", self.seen_cache(fresh))
        self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
        self.assertIn("Code-only aktualisiert", self.context(result))
        log = (fresh / "graphify-out/session-start.log").read_text()
        self.assertIn("AST-Cache nicht übernommen: disk full", log)
        self.assertFalse((fresh / "graphify-out/cache/ast.seeding").exists())

    def test_leftover_staging_and_unreachable_worktrees_are_ignored(self):
        fresh = self.linked_worktree()
        gone = self.linked_worktree("gone")
        shutil.rmtree(gone)
        garbled = self.repo / ".git/worktrees/garbled"
        garbled.mkdir()
        (garbled / "gitdir").write_bytes(b"\0/invalid\n")
        self.cache(self.repo, "entry.json")
        leftover = fresh / "graphify-out/cache/ast.seeding"
        leftover.mkdir(parents=True)
        (leftover / "partial.json").write_text("{")
        result = self.start(fresh)
        self.assertEqual("entry.json,nested", self.seen_cache(fresh))
        self.assertIn(SEEDED, self.context(result))
        self.assertFalse(leftover.exists())

    def test_without_source_cache_the_extract_runs_cold_without_warning(self):
        linked = self.linked_worktree()
        for root in [linked, self.repo]:
            with self.subTest(root=root.name):
                result = self.start(root)
                self.assertEqual("", self.seen_cache(root))
                self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
                self.assertNotIn(SEEDED, self.context(result))

    def test_main_checkout_does_not_link_its_own_cache(self):
        self.cache(self.repo, "entry.json")
        result = self.start()
        self.assertEqual("entry.json,nested,pending.tmp", self.seen_cache(self.repo))
        self.assertNotIn(SEEDED, self.context(result))

    def test_existing_worktree_cache_is_not_replaced(self):
        linked = self.linked_worktree()
        self.cache(self.repo, "main.json")
        own = linked / "graphify-out/cache/ast"
        own.mkdir(parents=True)
        (own / "own.json").write_text(EMPTY_JSON)
        result = self.start(linked)
        self.assertEqual("own.json", self.seen_cache(linked))
        self.assertNotIn(SEEDED, self.context(result))


if __name__ == "__main__":
    unittest.main()
