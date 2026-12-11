"""Exercise both client entrypoints against isolated Git repos and a fake CLI."""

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
from types import SimpleNamespace
from unittest.mock import patch

from script_module import load_script

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".agents/hooks/graphify_session_start.py"
hook = load_script("graphify_session_start", SCRIPT)

SEEDED = "AST-Cache aus Hauptcheckout übernommen"
WARNING_KEY = "systemMessage"
EMPTY_JSON = "{}"
GRAPH_JSON = "graphify-out/graph.json"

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
time.sleep(0.1)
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
        (self.repo / ".gitignore").write_text("graphify-out/\n")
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

    def git(self, *args):
        return subprocess.run(["git", *args], cwd=self.repo, check=True, capture_output=True, text=True)

    def start(self, cwd=None):
        cwd = cwd or self.repo
        event = io.StringIO(json.dumps({"cwd": str(cwd), "hook_event_name": "SessionStart"}))
        output = io.StringIO()
        with patch.object(sys, "stdin", event), patch.dict(os.environ, self.environment), redirect_stdout(output):
            self.assertEqual(0, hook.main())
        return SimpleNamespace(stdout=output.getvalue())

    def context(self, result):
        return json.loads(result.stdout)["hookSpecificOutput"]["additionalContext"]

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
                timeout=20,
            )
            self.assertIn("Code-only aktualisiert", self.context(result))
        self.assertTrue((self.repo / GRAPH_JSON).is_file())
        self.assertFalse((subdir / "graphify-out").exists())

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

    def test_cli_failure_warns_about_stale_graph_and_keeps_diagnostics(self):
        self.start()
        before = (self.repo / GRAPH_JSON).read_bytes()
        (self.repo / "fail").touch()
        result = self.start()
        self.assertIn("nicht als aktuell bestätigt", self.context(result))
        self.assertIn("Exit 7", json.loads(result.stdout)[WARNING_KEY])
        self.assertEqual(before, (self.repo / GRAPH_JSON).read_bytes())
        self.assertIn("extraction failed", (self.repo / "graphify-out/session-start.log").read_text())

    def test_missing_cli_and_timeout_report_explicit_failure(self):
        for error in [RuntimeError("Graphify fehlt"), subprocess.TimeoutExpired("graphify", 180)]:
            with (
                self.subTest(error=type(error).__name__),
                patch.object(hook, "git_root", return_value=self.repo),
                patch.object(hook, "refresh", side_effect=error),
                patch.object(sys, "stdin") as stdin,
                patch.object(hook, "report") as report,
            ):
                stdin.read.return_value = EMPTY_JSON
                self.assertEqual(0, hook.main())
                self.assertTrue(report.call_args.kwargs["warning"])

    def test_cli_fallback_and_missing_installation(self):
        home = self.base / "home"
        with patch.object(hook.shutil, "which", return_value=None), patch.object(hook.Path, "home", return_value=home):
            with self.assertRaises(RuntimeError):
                hook.graphify_command()
            local = home / ".local/bin" / ("graphify.exe" if os.name == "nt" else "graphify")
            local.parent.mkdir(parents=True)
            local.touch()
            self.assertEqual(str(local), hook.graphify_command())

    def test_parallel_sessions_do_not_overlap_extraction(self):
        commands = [
            subprocess.Popen(
                [sys.executable, str(SCRIPT)],
                cwd=self.repo,
                env=self.environment,
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
            for _ in range(2)
        ]
        for process in commands:
            assert process.stdin is not None
            process.stdin.write(json.dumps({"cwd": str(self.repo)}))
            process.stdin.close()
            process.stdin = None
        for process in commands:
            output, error = process.communicate(timeout=20)
            self.assertEqual(0, process.returncode, error)
            self.assertNotIn(WARNING_KEY, json.loads(output))
        calls = (self.repo / "graphify-out/calls").read_text().splitlines()
        self.assertEqual(2, len(calls))

    def test_linked_worktree_gets_its_own_graph(self):
        linked = self.linked_worktree()
        (linked / "sample.py").write_text("def linked(): pass\n")
        self.start()
        self.start(linked)
        primary = json.loads((self.repo / GRAPH_JSON).read_text())
        secondary = json.loads((linked / GRAPH_JSON).read_text())
        self.assertNotEqual(primary["nodes"], secondary["nodes"])

    def linked_worktree(self):
        self.git("add", ".")
        self.git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "fixture")
        linked = self.base / "linked worktree"
        self.git("worktree", "add", "--detach", str(linked), "HEAD")
        return linked

    def main_cache(self):
        cache = self.repo / "graphify-out/cache/ast"
        cache.mkdir(parents=True)
        (cache / "entry.json").write_text(EMPTY_JSON)
        (cache / "pending.tmp").write_text("{")
        (self.repo / GRAPH_JSON).write_text('{"nodes": ["main only"], "edges": []}')

    def seen_cache(self, root):
        return (root / "graphify-out/seen-cache").read_text()

    def test_fresh_worktree_takes_ast_cache_from_main_checkout_before_extract(self):
        linked = self.linked_worktree()
        self.main_cache()
        result = self.start(linked)
        self.assertEqual("entry.json", self.seen_cache(linked))
        self.assertIn(SEEDED, self.context(result))
        self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
        graph = json.loads((linked / GRAPH_JSON).read_text())
        self.assertNotIn("main only", graph["nodes"])
        self.assertEqual(
            "",
            subprocess.run(
                ["git", "status", "--short", "--untracked-files=all"],
                cwd=linked,
                check=True,
                capture_output=True,
                text=True,
            ).stdout,
        )

    def test_without_source_cache_the_extract_runs_cold_without_warning(self):
        linked = self.linked_worktree()
        for root in [linked, self.repo]:
            with self.subTest(root=root.name):
                result = self.start(root)
                self.assertEqual("", self.seen_cache(root))
                self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
                self.assertNotIn(SEEDED, self.context(result))

    def test_main_checkout_does_not_copy_its_own_cache(self):
        self.main_cache()
        result = self.start()
        self.assertEqual("entry.json,pending.tmp", self.seen_cache(self.repo))
        self.assertNotIn(SEEDED, self.context(result))

    def test_copy_error_falls_back_to_cold_extract_and_logs(self):
        linked = self.linked_worktree()
        self.main_cache()

        def fail(source, target, **_):
            Path(target).mkdir(parents=True)
            (Path(target) / "partial.json").write_text("{")
            raise OSError("disk full")

        with patch.object(hook.shutil, "copytree", side_effect=fail):
            result = self.start(linked)
        self.assertEqual("", self.seen_cache(linked))
        self.assertNotIn(WARNING_KEY, json.loads(result.stdout))
        self.assertIn("Code-only aktualisiert", self.context(result))
        log = (linked / "graphify-out/session-start.log").read_text()
        self.assertIn("AST-Cache aus Hauptcheckout nicht übernommen: disk full", log)
        self.assertFalse((linked / "graphify-out/cache/ast.seeding").exists())

    def test_leftover_staging_from_killed_copy_is_replaced(self):
        linked = self.linked_worktree()
        self.main_cache()
        leftover = linked / "graphify-out/cache/ast.seeding"
        leftover.mkdir(parents=True)
        (leftover / "partial.json").write_text("{")
        result = self.start(linked)
        self.assertEqual("entry.json", self.seen_cache(linked))
        self.assertIn(SEEDED, self.context(result))
        self.assertFalse(leftover.exists())

    def test_existing_worktree_cache_is_not_replaced(self):
        linked = self.linked_worktree()
        self.main_cache()
        own = linked / "graphify-out/cache/ast"
        own.mkdir(parents=True)
        (own / "own.json").write_text(EMPTY_JSON)
        result = self.start(linked)
        self.assertEqual("own.json", self.seen_cache(linked))
        self.assertNotIn(SEEDED, self.context(result))


if __name__ == "__main__":
    unittest.main()
