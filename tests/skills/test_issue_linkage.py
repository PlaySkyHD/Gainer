"""Offline behavior checks for native Development linkage and published head checks."""

import io
import json
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
linkage = load_script("issue_linkage", ROOT / ".agents/skills/create-pull-request/scripts/issue_linkage.py")
import github_api  # noqa: E402 (found through the path set above)

REPO = "acme/demo"


def pr(head="a", login="human", kind="User", source=REPO):
    return {
        "node_id": "PR_node",
        "state": "open",
        "body": "Fixes #7",
        "user": {"login": login, "type": kind},
        "head": {"sha": head, "repo": {"full_name": source}},
    }


def page(numbers, next_cursor=None, repo=REPO):
    return {
        "data": {
            "repository": {
                "pullRequest": {
                    "closingIssuesReferences": {
                        "nodes": [
                            {
                                "number": n,
                                "url": f"https://github.com/{repo}/issues/{n}",
                                "repository": {"nameWithOwner": repo},
                            }
                            for n in numbers
                        ],
                        "pageInfo": {"hasNextPage": next_cursor is not None, "endCursor": next_cursor},
                    }
                }
            }
        }
    }


class LinkageTests(unittest.TestCase):
    def test_cli_returns_verifiable_result_and_failure_exit(self):
        args = ["issue_linkage.py", "check", "--repo", REPO, "--pr", "5"]
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stdout", new_callable=io.StringIO) as out,
            patch.object(linkage, "api", side_effect=[pr(), page([7]), pr()]),
        ):
            self.assertEqual(0, linkage.main())
            self.assertTrue(json.loads(out.getvalue())["ok"])
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
            patch.object(linkage, "api", side_effect=OSError("gh unavailable")),
        ):
            self.assertEqual(1, linkage.main())
            self.assertIn("gh unavailable", err.getvalue())

    def test_keywords_alone_fail_and_publish_failure_on_actual_head(self):
        calls = []

        def fake(method, endpoint, payload=None):
            calls.append((method, endpoint, payload))
            if endpoint.endswith("/pulls/5"):
                return pr()
            if endpoint == "graphql":
                self.assertIs(True, payload["variables"]["userLinkedOnly"])
                return page([])
            return {"id": 88}

        with patch.object(linkage, "api", side_effect=fake):
            result = linkage.check(REPO, 5, publish=True)
        self.assertFalse(result["ok"])
        self.assertEqual("a", calls[-1][2]["head_sha"])
        self.assertEqual("failure", calls[-1][2]["conclusion"])
        self.assertEqual("completed", calls[-1][2]["status"])

    def test_manual_link_is_created_and_verified_idempotently(self):
        issue = {"node_id": "I_node", "state": "open"}
        with patch.object(linkage, "api", side_effect=[pr(), issue, page([]), {}, page([7])]) as api:
            self.assertTrue(linkage.link(REPO, 5, 7)["manualLinkVerified"])
            self.assertEqual({"issue": "I_node", "prs": ["PR_node"]}, api.call_args_list[3].args[2]["variables"])
        with patch.object(linkage, "api", side_effect=[pr(), issue, page([7]), page([7])]) as api:
            linkage.link(REPO, 5, 7)
            self.assertFalse(any("mutation" in str(c) for c in api.call_args_list))

    def test_unverified_mutation_never_claims_success(self):
        with patch.object(
            linkage, "api", side_effect=[pr(), {"node_id": "I", "state": "open"}, page([]), {}, page([]), page([8])]
        ):
            with self.assertRaises(ValueError) as error:
                linkage.link(REPO, 5, 7)
        self.assertEqual("Manual Development linkage was not verified", str(error.exception))

    def test_body_keyword_is_named_as_cause_with_issue_replacement(self):
        issue = {"node_id": "I", "state": "open"}
        replies = [pr(), issue, page([]), {}, page([]), page([7])]
        with patch.object(linkage, "api", side_effect=replies) as api:
            with self.assertRaisesRegex(ValueError, "closes #7 by keyword; replace it with `Issue: #7`"):
                linkage.link(REPO, 5, 7)
            self.assertIs(False, api.call_args.args[2]["variables"]["userLinkedOnly"])
        args = ["issue_linkage.py", "link", "--repo", REPO, "--pr", "5", "--issue", "7"]
        with (
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
            patch.object(linkage, "api", side_effect=list(replies)),
        ):
            self.assertEqual(1, linkage.main())
        self.assertIn("Manual Development linkage was not verified: PR body closes #7", err.getvalue())

    def test_only_real_same_repository_dependabot_is_exempt(self):
        with patch.object(linkage, "api") as api:
            self.assertTrue(linkage.evaluate(REPO, 5, pr(login="dependabot[bot]", kind="Bot"))["ok"])
            api.assert_not_called()
        for item in [pr(login="dependabot[bot]"), pr(login="dependabot[bot]", kind="Bot", source="other/fork")]:
            with patch.object(linkage, "api", return_value=page([])):
                self.assertFalse(linkage.evaluate(REPO, 5, item)["ok"])

    def test_pagination_filters_foreign_issues_and_keeps_same_repo_links(self):
        with patch.object(linkage, "api", side_effect=[page([1], "next", "other/repo"), page([7])]) as api:
            self.assertEqual([7], [n["number"] for n in linkage.manual_links(REPO, 5)])
            self.assertEqual("next", api.call_args.args[2]["variables"]["after"])
        with patch.object(linkage, "api", side_effect=[page([], "same"), page([], "same")]):
            with self.assertRaisesRegex(ValueError, "pagination"):
                linkage.manual_links(REPO, 5)

    def test_head_change_and_api_failure_cannot_publish_green(self):
        for final in [pr("b"), OSError("network failed")]:
            replies: list[object] = [pr(), page([7]), final, {}]
            with patch.object(linkage, "api", side_effect=replies) as api:
                with self.assertRaises((ValueError, OSError)):
                    linkage.check(REPO, 5, publish=True)
                self.assertEqual("failure", api.call_args.args[2]["conclusion"])

    def test_publishing_failure_preserves_original_error(self):
        with (
            patch.object(
                linkage, "api", side_effect=[pr(), ValueError("original API failure"), OSError("cannot publish")]
            ),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
        ):
            with self.assertRaisesRegex(ValueError, "original API failure"):
                linkage.check(REPO, 5, publish=True)
            self.assertIn("cannot publish", err.getvalue())

    def test_wrong_targets_are_rejected_without_writes(self):
        for repo, number in [("--help", 5), (REPO, 0)]:
            with patch.object(linkage, "api") as api:
                with self.assertRaises(ValueError):
                    linkage.check(repo, number)
                api.assert_not_called()
        with patch.object(linkage, "api", side_effect=[pr(), {"state": "open", "pull_request": {}}]):
            with self.assertRaises(ValueError):
                linkage.link(REPO, 5, 7)


class TransportTests(unittest.TestCase):
    def test_encoded_search_query_with_unreserved_tilde_reaches_github(self):
        endpoint = "search/issues?q=repo%3Aacme%2Fdemo+~%2F.claude+Pfad"
        with patch.object(
            github_api.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, stdout='{"items": []}')
        ) as run:
            self.assertEqual({"items": []}, github_api.request("GET", endpoint))
        self.assertIn(endpoint, run.call_args.args[0])

    def test_payload_is_stdin_data_and_cli_failure_propagates(self):
        payload = {"query": "literal $(echo nope) `nope`"}
        with patch.object(
            github_api.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, stdout='{"data": {}}')
        ) as run:
            github_api.request("POST", "graphql", payload)
        self.assertEqual(payload, json.loads(run.call_args.kwargs["input"]))
        self.assertNotIn(payload["query"], run.call_args.args[0])
        self.assertEqual(60, run.call_args.kwargs["timeout"])
        with patch.object(github_api.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "gh")):
            with self.assertRaises(OSError):
                github_api.request("GET", "repos/acme/demo")

    def test_api_diagnostics_reach_the_cli_without_tokens_or_payloads(self):
        error = subprocess.CalledProcessError(
            1, "gh", stderr="gh: Requires GitHub App (HTTP 403); token=private-test-token"
        )
        args = ["issue_linkage.py", "check", "--repo", REPO, "--pr", "5"]
        with (
            patch.dict("os.environ", {"GH_TOKEN": "private-test-token"}),
            patch.object(github_api.subprocess, "run", side_effect=error),
            patch.object(sys, "argv", args),
            patch.object(sys, "stderr", new_callable=io.StringIO) as err,
        ):
            self.assertEqual(1, linkage.main())
        self.assertIn("Requires GitHub App (HTTP 403)", err.getvalue())
        self.assertNotIn("private-test-token", err.getvalue())

    def test_graphql_error_messages_remain_actionable_without_dumping_payloads(self):
        response = {
            "errors": [{"message": "Permission denied for private-test-token"}],
            "data": {"private": "payload-must-not-be-logged"},
        }
        with (
            patch.dict("os.environ", {"GITHUB_TOKEN": "private-test-token"}),
            patch.object(
                github_api.subprocess,
                "run",
                return_value=subprocess.CompletedProcess([], 0, stdout=json.dumps(response)),
            ),
        ):
            with self.assertRaisesRegex(ValueError, "Permission denied") as error:
                github_api.request("POST", "graphql", {"private": "request-must-not-be-logged"})
        self.assertNotIn("private-test-token", str(error.exception))
        self.assertNotIn("must-not-be-logged", str(error.exception))

    def test_invalid_routes_and_graphql_errors_fail_closed(self):
        for endpoint in ["--help", "https://evil.invalid", "repos/a b"]:
            with patch.object(github_api.subprocess, "run") as run:
                with self.assertRaises(ValueError):
                    github_api.request("GET", endpoint)
                run.assert_not_called()
        with patch.object(
            github_api.subprocess,
            "run",
            return_value=subprocess.CompletedProcess([], 0, stdout='{"errors": [{"message": "denied"}]}'),
        ):
            with self.assertRaises(ValueError):
                github_api.request("POST", "graphql", {})


if __name__ == "__main__":
    unittest.main()
