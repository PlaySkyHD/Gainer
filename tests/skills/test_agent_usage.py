"""Offline checks for scripts/agent-usage.py with small synthetic Claude and Codex transcripts."""

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

from tests.skills.script_module import load_script

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
agent_usage = load_script("agent_usage", ROOT / "scripts/agent-usage.py")


def claude_line(message_id, output, timestamp="2026-12-01T10:00:00Z", input_tokens=100):
    return {
        "type": "assistant",
        "timestamp": timestamp,
        "uuid": message_id + "-u",
        "message": {
            "id": message_id,
            "model": "claude-opus-test",
            "usage": {
                "input_tokens": input_tokens,
                "cache_read_input_tokens": 1000,
                "cache_creation_input_tokens": 0,
                "output_tokens": output,
            },
        },
    }


def codex_usage(input_tokens, cached, output, reasoning=0):
    return {
        "input_tokens": input_tokens,
        "cached_input_tokens": cached,
        "cache_write_input_tokens": 0,
        "output_tokens": output,
        "reasoning_output_tokens": reasoning,
        "total_tokens": input_tokens + output,
    }


def codex_record(response_id, usage, thread_usage, timestamp="2026-12-01T11:00:00Z"):
    return {
        "type": "token_usage_record",
        "timestamp": timestamp,
        "payload": {
            "response_id": response_id,
            "usage": usage,
            "turn_token_usage": usage,
            "thread_token_usage": thread_usage,
        },
    }


def token_count(last, total, timestamp="2026-12-01T11:00:00Z"):
    return {
        "type": "event_msg",
        "timestamp": timestamp,
        "payload": {"type": "token_count", "info": {"last_token_usage": last, "total_token_usage": total}},
    }


CODEX_HEAD = [
    {"type": "session_meta", "timestamp": "2026-12-01T11:00:00Z", "payload": {"id": "synthetic"}},
    {"type": "turn_context", "timestamp": "2026-12-01T11:00:00Z", "payload": {"model": "gpt-test"}},
]


class AgentUsageTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, name, records):
        path = self.dir / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(
            "".join((record if isinstance(record, str) else json.dumps(record)) + "\n" for record in records),
            encoding="utf-8",
        )
        return path

    def run_main(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = agent_usage.main([str(arg) for arg in args])
        return code, out.getvalue()

    def test_claude_streaming_counts_last_line_once(self):
        path = self.write("s.jsonl", [claude_line("m1", 1), claude_line("m1", 50), claude_line("m2", 10)])
        result = agent_usage.analyse(str(path))
        self.assertEqual(("claude", True, 2), (result["provider"], result["covered"], result["turns"]))
        # 100 + 0.1 * 1000 + 5 * 50, then 100 + 100 + 5 * 10
        self.assertAlmostEqual(450 + 250, result["weight"])

    def test_single_claude_session_call_is_unchanged(self):
        self.write("s.jsonl", [claude_line("m1", 10)])
        self.write("s/subagents/agent-a.jsonl", [claude_line("a1", 20)])
        code, out = self.run_main(self.dir / "s")
        self.assertEqual(0, code)
        self.assertIn("2 Transkripte", out)
        self.assertIn("main", out)
        self.assertIn("agent-a", out)
        self.assertNotIn("Unvollständig", out)

    def test_single_subagent_transcript_counts_only_itself(self):
        self.write("s.jsonl", [claude_line("m1", 10, "2026-12-01T10:00:00Z")])
        own = self.write("s/subagents/agent-a.jsonl", [claude_line("a1", 20, "2026-12-01T12:00:00Z")])
        self.write("s/subagents/agent-b.jsonl", [claude_line("b1", 30, "2026-12-01T11:00:00Z")])
        code, out = self.run_main(own)
        self.assertEqual(0, code)
        self.assertIn("1 Transkripte,", out)
        self.assertIn("2026-12-01T12", out)
        self.assertNotIn("2026-12-01T10", out)
        self.assertNotIn("2026-12-01T11", out)

    def test_codex_records_counted_once_per_response(self):
        first = codex_usage(1000, 800, 100, reasoning=40)
        second = codex_usage(1500, 1000, 50)
        path = self.write(
            "c.jsonl",
            CODEX_HEAD
            + [
                codex_record("r1", first, first),
                codex_record("r1", first, first),
                token_count(first, first),
                codex_record("r2", second, codex_usage(2500, 1800, 150)),
                token_count(second, codex_usage(2500, 1800, 150)),
            ],
        )
        result = agent_usage.analyse(str(path))
        self.assertEqual(("codex", True, 2), (result["provider"], result["covered"], result["turns"]))
        # Uncached input + 0.1 * cached + 5 * output; reasoning is already inside output.
        expected = (200 + 80 + 500) + (500 + 100 + 250)
        self.assertAlmostEqual(expected, result["weight"])
        self.assertEqual("gpt-test", result["model"])
        self.assertEqual(1500, result["max_context"])

    def test_codex_large_uncached_input_counts_as_rebuild(self):
        miss = codex_usage(150_000, 10_000, 10)
        hit = codex_usage(150_000, 140_000, 10)
        path = self.write("c.jsonl", CODEX_HEAD + [codex_record("r1", miss, miss), codex_record("r2", hit, hit)])
        self.assertEqual(1, agent_usage.analyse(str(path))["rebuilds"])

    def test_codex_token_count_fallback_ignores_cumulative_totals_and_repeats(self):
        first = codex_usage(1000, 0, 100)
        second = codex_usage(2000, 1000, 100)
        total_1 = first
        total_2 = codex_usage(3000, 1000, 200)
        path = self.write(
            "c.jsonl",
            CODEX_HEAD
            + [
                token_count(first, total_1),
                token_count(first, total_1),
                {"type": "event_msg", "payload": {"type": "token_count", "info": None}},
                token_count(second, total_2),
            ],
        )
        result = agent_usage.analyse(str(path))
        self.assertEqual(2, result["turns"])
        self.assertAlmostEqual((1000 + 500) + (1000 + 100 + 500), result["weight"])

    def test_mixed_providers_show_both_and_provider_share(self):
        claude = self.write("claude.jsonl", [claude_line("m1", 10)])
        usage = codex_usage(1000, 0, 100)
        codex = self.write("codex.jsonl", CODEX_HEAD + [codex_record("r1", usage, usage)])
        code, out = self.run_main(claude, codex)
        self.assertEqual(0, code)
        self.assertIn("2 Transkripte", out)
        self.assertIn("Provideranteil", out)
        self.assertIn("claude", out)
        self.assertIn("codex", out)
        self.assertIn("keine Abrechnung", out)

    def test_unknown_format_and_missing_usage_are_not_measured_zero(self):
        claude = self.write("claude.jsonl", [claude_line("m1", 10)])
        unknown = self.write("other.jsonl", ["not json", {"kind": "something"}])
        empty_codex = self.write("codex.jsonl", CODEX_HEAD)
        self.assertEqual("unknown", agent_usage.analyse(str(unknown))["provider"])
        code, out = self.run_main(claude, unknown, empty_codex)
        self.assertEqual(0, code)
        self.assertIn("Unvollständige Abdeckung: 2 von 3", out)
        self.assertIn("other: unbekanntes Format", out)
        self.assertIn("codex: codex ohne Nutzungsdaten", out)

    def test_no_usage_at_all_fails_instead_of_reporting_zero(self):
        unknown = self.write("other.jsonl", [{"kind": "something"}])
        code, out = self.run_main(unknown)
        self.assertEqual(1, code)
        self.assertIn("Keine Nutzungsdaten", out)
        self.assertNotIn("Gewicht gesamt", out)

    def test_missing_input_and_usage_errors(self):
        with self.assertRaises(SystemExit):
            agent_usage.main([])
        with self.assertRaises(SystemExit):
            agent_usage.main([str(self.dir / "missing")])

    def test_codex_big_tool_output_counted(self):
        usage = codex_usage(10, 0, 1)
        path = self.write(
            "c.jsonl",
            CODEX_HEAD
            + [
                {"type": "response_item", "payload": {"type": "function_call_output", "output": "x" * 20_001}},
                {"type": "response_item", "payload": {"type": "custom_tool_call_output", "output": "short"}},
                {
                    "type": "response_item",
                    "payload": {
                        "type": "custom_tool_call_output",
                        "output": [{"type": "input_text", "text": "y" * 20_001}],
                    },
                },
                codex_record("r1", usage, usage),
            ],
        )
        self.assertEqual(2, agent_usage.analyse(str(path))["big_results"])

    def test_missing_input_among_several_is_listed_as_missing_coverage(self):
        claude = self.write("claude.jsonl", [claude_line("m1", 10)])
        code, out = self.run_main(claude, self.dir / "typo-rollout.jsonl")
        self.assertEqual(0, code)
        self.assertIn("2 Transkripte, 1 mit Nutzungsdaten", out)
        self.assertIn("typo-rollout: Datei nicht gefunden", out)


if __name__ == "__main__":
    unittest.main()
