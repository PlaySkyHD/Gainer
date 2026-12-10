"""Issue search retains scope and makes incomplete searches explicit."""
import importlib.util
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("search_issue", ROOT / ".agents/skills/search-issue/scripts/search_issue.py")
searcher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(searcher)
SKILL = ROOT / ".agents/skills/search-issue/SKILL.md"
READ_KEYS = {"complete", "searches", "issues"}


def item(number, state="open", repo="acme/demo", is_pr=False):
    result = {"number": number, "html_url": f"https://github.com/{repo}/issues/{number}",
              "repository_url": f"https://api.github.com/repos/{repo}", "title": "Existing cause",
              "body": "Evidence", "state": state, "updated_at": "now", "labels": [{"name": "idea"}]}
    if is_pr:
        result["pull_request"] = {}
    return result


def page(items, total=None, incomplete=False):
    return {"total_count": len(items) if total is None else total,
            "incomplete_results": incomplete, "items": items}


class SearchTests(unittest.TestCase):
    def test_multiple_variants_deduplicate_and_include_closed_results(self):
        with patch.object(searcher, "request", side_effect=[page([item(7)]), page([item(7), item(8, "closed")])]) as api:
            result = searcher.search("acme/demo", ["cause", "synonym"], labels=["agent-retro"])
        self.assertEqual([7, 8], [i["number"] for i in result["issues"]])
        self.assertEqual(["cause", "synonym"], result["issues"][0]["matchedQueries"])
        self.assertEqual("closed", result["issues"][1]["state"])
        self.assertTrue(result["complete"])
        query = parse_qs(urlsplit(api.call_args.args[1]).query)["q"][0]
        self.assertIn('label:"agent-retro"', query)
        self.assertNotIn("is:open", query)

    def test_pagination_keeps_page_size_stable_at_partial_final_limit(self):
        with patch.object(searcher, "request", side_effect=[
                page([item(n) for n in range(1, 101)], 200),
                page([item(n) for n in range(101, 201)], 200)]) as api:
            result = searcher.search("acme/demo", ["cause"], limit=150)
        self.assertEqual(150, len(result["issues"]))
        self.assertEqual(150, result["issues"][-1]["number"])
        self.assertFalse(result["complete"])
        for call in api.call_args_list:
            self.assertEqual(["100"], parse_qs(urlsplit(call.args[1]).query)["per_page"])

    def test_search_cap_is_explicit_and_never_fetches_page_eleven(self):
        def fake(method, endpoint):
            number = int(parse_qs(urlsplit(endpoint).query)["page"][0])
            return page([item(n) for n in range((number - 1) * 100, number * 100)], 1200)
        with patch.object(searcher, "request", side_effect=fake) as api:
            result = searcher.search("acme/demo", ["cause"], limit=1000)
        self.assertEqual(10, api.call_count)
        self.assertFalse(result["complete"])

    def test_foreign_repositories_and_pull_requests_are_not_returned(self):
        with patch.object(searcher, "request", return_value=page([item(1, repo="other/repo"), item(2, is_pr=True), item(3)])):
            self.assertEqual([3], [i["number"] for i in searcher.search("acme/demo", ["cause"])["issues"]])

    def test_api_errors_incomplete_and_inconsistent_pages_fail_closed(self):
        for replies in [[OSError("API unavailable")], [page([], incomplete=True)],
                        [page([item(1)], 2), page([], 2)], [page([item(1)], 2), page([item(2)], 3)]]:
            with patch.object(searcher, "request", side_effect=replies):
                with self.assertRaises((ValueError, OSError)):
                    searcher.search("acme/demo", ["cause"], limit=10)

    def test_invalid_queries_and_scope_flags_do_not_call_github(self):
        for query in ["", "repo:other/repo cause", "is:pr", 'cause label:other',
                      '(is:pr)', '(repo:other/repo)', '(LABEL:other)', '(-state:open)', 'cause OR(is:pr)']:
            with patch.object(searcher, "request") as api:
                with self.assertRaises(ValueError):
                    searcher.search("acme/demo", [query])
                api.assert_not_called()
        with self.assertRaises(ValueError):
            searcher.search("acme/demo", ["cause"], limit=1001)

    def test_cli_encodes_terms_as_data_and_reports_failures(self):
        args = ["search_issue.py", "--repo", "acme/demo", "--query", "literal $(echo hi)", "--state", "open"]
        with patch.object(sys, "argv", args), patch.object(sys, "stdout", new_callable=io.StringIO) as out, \
                patch.object(searcher, "request", return_value=page([])) as api:
            self.assertEqual(0, searcher.main())
            self.assertEqual([], json.loads(out.getvalue())["issues"])
            self.assertIn("is:open", parse_qs(urlsplit(api.call_args.args[1]).query)["q"][0])
        with patch.object(sys, "argv", args), patch.object(sys, "stderr", new_callable=io.StringIO) as err, \
                patch.object(searcher, "request", side_effect=subprocess.CalledProcessError(1, "gh")):
            self.assertEqual(1, searcher.main())
            self.assertIn("Issue search failed", err.getvalue())


class SearchOutputDocumentationTests(unittest.TestCase):
    def test_skill_names_exactly_the_output_keys(self):
        with patch.object(searcher, "request", return_value=page([item(7)])):
            result = searcher.search("acme/demo", ["cause"])
        sentence = re.search(r"Die Ausgabe ist JSON:[^.]*\.", SKILL.read_text(encoding="utf-8"))
        self.assertIsNotNone(sentence, "search-issue/SKILL.md must describe the output form")
        self.assertIn("(nicht `items`)", sentence.group())
        names = re.findall(r"`([^`]+)`", sentence.group())
        self.assertLessEqual({"searches[]", "issues[]"}, set(names))
        searches, issues = names.index("searches[]"), names.index("issues[]")
        top_level = {name.removesuffix("[]") for name in names[:searches] + [names[searches], names[issues]]}
        self.assertLessEqual(READ_KEYS, set(result))
        self.assertEqual(READ_KEYS, top_level)
        self.assertEqual(set(result["searches"][0]), set(names[searches + 1:issues]))
        self.assertEqual(set(result["issues"][0]), set(names[issues + 1:]) - {"items"})


if __name__ == "__main__":
    unittest.main()
