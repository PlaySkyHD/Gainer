"""Running counters such as the sync protocol in refinement-readiness, read as text."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
READINESS = ROOT / ".agents/skills/refinement-readiness.md"
SYNC_PROTOCOL_PATH = "apps/mobile/lib/data/repositories/sync/sync_protocol.dart"
ENCODING = "utf-8"
BULLET_START = "- Gewählte Lösung mit Begründung"
RULE_PREDECESSOR = "Offline-/Sync- und Sicherheitsentscheidungen. "
RULE_START = "Erhöht ein Issue einen fortlaufenden Zähler wie `nativeSyncProtocolVersion`"
RULE_END = "die ihn ebenfalls erhöhen."
BULLET_END = "Nicht betroffene Bereiche müssen kein künstliches Design erhalten."


class RefinementSyncCounterTests(unittest.TestCase):
    def solution_bullet(self):
        text = READINESS.read_text(encoding=ENCODING)
        bullets = [line for line in text.splitlines() if line.startswith(BULLET_START)]
        self.assertEqual(len(bullets), 1, f"expected one bullet starting with {BULLET_START!r}")
        return bullets[0]

    def counter_rule(self):
        bullet = self.solution_bullet()
        predecessor_end = bullet.find(RULE_PREDECESSOR)
        self.assertGreater(predecessor_end, -1, "sync decisions sentence not found")
        rest = bullet[predecessor_end + len(RULE_PREDECESSOR):]
        self.assertEqual(rest[:len(RULE_START)], RULE_START, "counter rule must follow the sync decisions sentence")
        rule_end = rest.find(RULE_END)
        self.assertGreater(rule_end, -1, "end of the counter rule not found")
        return rest[:rule_end + len(RULE_END)]

    def test_rule_names_the_counter_and_its_file(self):
        rule = self.counter_rule()
        self.assertIn(f"(`{SYNC_PROTOCOL_PATH}`)", rule)

    def test_rule_requires_next_free_number_instead_of_fixed_one(self):
        rule = self.counter_rule()
        for needle in (
            "schreibt das Refinement keine feste Nummer fest",
            "„die beim Merge nächste freie Nummer (heute N)“ mit dem Stand N auf `origin/main`,",
            "nennt die offenen Issues, die ihn ebenfalls erhöhen.",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_bullet_keeps_its_closing_sentence(self):
        self.assertEqual(self.solution_bullet()[-len(BULLET_END):], BULLET_END)

    def test_named_file_defines_the_counter(self):
        source = (ROOT / SYNC_PROTOCOL_PATH).read_text(encoding=ENCODING)
        self.assertIn("const nativeSyncProtocolVersion = ", source)


if __name__ == "__main__":
    unittest.main()
