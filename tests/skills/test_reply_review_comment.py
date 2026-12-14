"""The reply script resolves only the thread that contains the answered comment, and only after a posted reply."""

import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from typing import Any
from unittest.mock import patch

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
SKILL_DIR = ROOT / ".agents/skills/leaving-pr-comments"
replier = load_script("reply_review_comment", SKILL_DIR / "scripts/reply_review_comment.py")
REPLY_URL = "https://github.com/acme/demo/pull/7#discussion_r12"
REPLY_ENDPOINT = "repos/acme/demo/pulls/7/comments/12/replies"
RESOLVE = "--resolve"


def arguments(body, repo="acme/demo", pr="7", comment="12"):
    return ["--repo", repo, "--pr", pr, "--comment-id", comment, "--body-file", body]


def thread(node_id, comment_ids, resolved=False):
    return {"id": node_id, "isResolved": resolved, "comments": {"nodes": [{"databaseId": c} for c in comment_ids]}}


def threads_page(nodes, cursor=None):
    return {
        "repository": {
            "pullRequest": {
                "reviewThreads": {
                    "nodes": nodes,
                    "pageInfo": {"hasNextPage": cursor is not None, "endCursor": cursor},
                }
            }
        }
    }


RESOLVED = {"resolveReviewThread": {"thread": {"id": "T1", "isResolved": True}}}


class ReplyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(dir=tempfile.gettempdir())
        self.addCleanup(self.tmp.cleanup)
        self.body = os.path.join(self.tmp.name, "reply.md")
        with open(self.body, "w", encoding="utf-8") as handle:
            handle.write("> [!NOTE]\n> 🤖 **Model responding on behalf of user**\n\nFixed.\n")

    def run_main(self, *extra):
        argv = [*arguments(self.body), *extra]
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = replier.main(argv)
        return code, out.getvalue(), err.getvalue()

    def test_resolves_only_the_thread_containing_the_comment(self):
        pages = [threads_page([thread("T0", [99]), thread("T1", [12, 13])])]
        with (
            patch.object(replier, "request", return_value={"html_url": REPLY_URL}) as rest,
            patch.object(replier, "graphql", side_effect=[*pages, RESOLVED]) as gql,
        ):
            code, out, _ = self.run_main(RESOLVE)
        self.assertEqual(0, code)
        self.assertEqual({"reply_url": REPLY_URL, "thread_id": "T1", "resolved": True}, json.loads(out))
        method, endpoint, payload = rest.call_args.args
        self.assertEqual(("POST", REPLY_ENDPOINT), (method, endpoint))
        self.assertIn("Fixed.", payload["body"])
        self.assertTrue(payload["body"].startswith("> [!NOTE]"))
        mutation = gql.call_args_list[-1]
        self.assertIn("resolveReviewThread", mutation.args[0])
        self.assertEqual({"thread": "T1"}, mutation.args[1])

    def test_reply_without_resolve_does_not_query_threads(self):
        with (
            patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
            patch.object(replier, "graphql") as gql,
        ):
            code, out, _ = self.run_main()
        self.assertEqual(0, code)
        self.assertEqual({"reply_url": REPLY_URL, "thread_id": None, "resolved": False}, json.loads(out))
        gql.assert_not_called()

    def test_rejected_reply_resolves_nothing(self):
        with (
            patch.object(replier, "request", side_effect=OSError("GitHub API POST failed: token ghp_x")),
            patch.object(replier, "graphql") as gql,
        ):
            code, out, err = self.run_main(RESOLVE)
        self.assertEqual(1, code)
        self.assertEqual("", out)
        self.assertIn("reply was not posted", err)
        gql.assert_not_called()

    def test_reply_with_unknown_status_resolves_nothing(self):
        outcomes: dict[str, dict[str, Any]] = {
            "timeout": {"side_effect": subprocess.TimeoutExpired("gh", 60)},
            "unparseable": {"side_effect": json.JSONDecodeError("Expecting value", "<html>", 0)},
            "no html_url": {"return_value": {"id": 5}},
            "empty": {"return_value": None},
        }
        for name, outcome in outcomes.items():
            with self.subTest(name):
                with patch.object(replier, "request", **outcome), patch.object(replier, "graphql") as gql:
                    code, out, err = self.run_main(RESOLVE)
                self.assertEqual(1, code)
                self.assertEqual("", out)
                self.assertIn("status unknown", err)
                gql.assert_not_called()

    def test_missing_or_ambiguous_thread_resolves_nothing(self):
        cases = {
            "missing": [threads_page([thread("T0", [99])])],
            "ambiguous": [threads_page([thread("T0", [12]), thread("T1", [12])])],
        }
        for name, pages in cases.items():
            with self.subTest(name):
                with (
                    patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
                    patch.object(replier, "graphql", side_effect=pages) as gql,
                ):
                    code, out, err = self.run_main(RESOLVE)
                self.assertEqual(1, code)
                self.assertEqual(REPLY_URL, json.loads(out)["reply_url"])
                self.assertFalse(json.loads(out)["resolved"])
                self.assertIn("thread", err)
                self.assertEqual(len(pages), gql.call_count)
                self.assertNotIn("resolveReviewThread", gql.call_args.args[0])

    def test_finds_thread_on_second_page(self):
        pages = [threads_page([thread("T0", [99])], cursor="C1"), threads_page([thread("T1", [12])])]
        with (
            patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
            patch.object(replier, "graphql", side_effect=[*pages, RESOLVED]) as gql,
        ):
            code, out, _ = self.run_main(RESOLVE)
        self.assertEqual(0, code)
        self.assertEqual("T1", json.loads(out)["thread_id"])
        self.assertIsNone(gql.call_args_list[0].args[1]["after"])
        self.assertEqual("C1", gql.call_args_list[1].args[1]["after"])
        self.assertEqual({"owner": "acme", "name": "demo", "number": 7, "after": "C1"}, gql.call_args_list[1].args[1])

    def test_already_resolved_thread_is_not_resolved_again(self):
        with (
            patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
            patch.object(replier, "graphql", side_effect=[threads_page([thread("T1", [12], resolved=True)])]) as gql,
        ):
            code, out, _ = self.run_main(RESOLVE)
        self.assertEqual(0, code)
        self.assertEqual({"reply_url": REPLY_URL, "thread_id": "T1", "resolved": True}, json.loads(out))
        self.assertEqual(1, gql.call_count)

    def test_unconfirmed_resolution_fails(self):
        unconfirmed = {"resolveReviewThread": {"thread": {"id": "T1", "isResolved": False}}}
        with (
            patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
            patch.object(replier, "graphql", side_effect=[threads_page([thread("T1", [12])]), unconfirmed]),
        ):
            code, out, err = self.run_main(RESOLVE)
        self.assertEqual(1, code)
        self.assertEqual({"reply_url": REPLY_URL, "thread_id": "T1", "resolved": False}, json.loads(out))
        self.assertIn("not confirmed", err)

    def test_graphql_failure_after_reply_reports_reply_url(self):
        for failure in (ValueError("GitHub GraphQL request failed: denied"), subprocess.TimeoutExpired("gh", 60)):
            with self.subTest(failure=type(failure).__name__):
                with (
                    patch.object(replier, "request", return_value={"html_url": REPLY_URL}),
                    patch.object(replier, "graphql", side_effect=failure) as gql,
                ):
                    code, out, err = self.run_main(RESOLVE)
                self.assertEqual(1, code)
                self.assertEqual(REPLY_URL, json.loads(out)["reply_url"])
                self.assertIn("thread not resolved", err)
                self.assertEqual(1, gql.call_count)

    def test_invalid_input_makes_no_api_call(self):
        cases = [
            arguments(self.body, repo="acme/demo/../x"),
            arguments(self.body, pr="0"),
            arguments(self.body, comment="-3"),
            arguments(self.body + ".missing"),
        ]
        for argv in cases:
            with self.subTest(argv=argv):
                err = io.StringIO()
                with (
                    patch.object(replier, "request") as rest,
                    patch.object(replier, "graphql") as gql,
                    redirect_stderr(err),
                    redirect_stdout(io.StringIO()),
                ):
                    code = replier.main(argv)
                self.assertEqual(1, code)
                self.assertTrue(err.getvalue())
                rest.assert_not_called()
                gql.assert_not_called()

    def test_existing_body_outside_allowed_dirs_makes_no_api_call(self):
        work, temp, outside = (os.path.join(self.tmp.name, name) for name in ("work", "temp", "outside"))
        for directory in (work, temp, outside):
            os.makedirs(directory)
        body = os.path.join(outside, "reply.md")
        with open(body, "w", encoding="utf-8") as handle:
            handle.write("Fixed.\n")
        err = io.StringIO()
        with (
            patch.object(replier.os, "getcwd", return_value=work),
            patch.object(replier.tempfile, "gettempdir", return_value=temp),
            patch.object(replier, "request") as rest,
            patch.object(replier, "graphql") as gql,
            redirect_stderr(err),
        ):
            code = replier.main([*arguments(body), RESOLVE])
        self.assertEqual(1, code)
        self.assertIn("outside the working and temp directories", err.getvalue())
        rest.assert_not_called()
        gql.assert_not_called()

    def test_empty_body_makes_no_api_call(self):
        with open(self.body, "w", encoding="utf-8") as handle:
            handle.write("  \n")
        with patch.object(replier, "request") as rest, patch.object(replier, "graphql") as gql:
            code, _, err = self.run_main(RESOLVE)
        self.assertEqual(1, code)
        self.assertIn("empty", err)
        rest.assert_not_called()
        gql.assert_not_called()


if __name__ == "__main__":
    unittest.main()
