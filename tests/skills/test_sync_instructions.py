"""Scope of the coalescing rule in sync.instructions.md, read as text."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SYNC = ROOT / ".agents/instructions/sync.instructions.md"
RECOVERY = ROOT / "apps/mobile/lib/data/repositories/sync/local_conflict_recovery.dart"
ENCODING = "utf-8"


def coalescing_rule():
    lines = SYNC.read_text(encoding=ENCODING).splitlines()
    matches = [line for line in lines if line.startswith("- Ein wartender Stand je Ressource.")]
    if len(matches) != 1:
        raise AssertionError(f"expected one coalescing rule, found {len(matches)}")
    return matches[0]


class SyncCoalescingRuleTests(unittest.TestCase):
    def test_rule_names_scope_and_spec_exception(self):
        rule = coalescing_rule()
        for needle in (
            "`forceableAggregateTypes`",
            "`local_conflict_recovery.dart`",
            "dessen Mutationsbody der Arbeitskopie entspricht, kommt in diese Menge",
            "Jeder Typ außerhalb",
            "`user-profile`",
            "wartet je Änderung einzeln",
            "Spec `offline-sync`",
            "Anforderung „Ein wartender Stand je Ressource“",
        ):
            with self.subTest(needle=needle):
                self.assertIn(needle, rule)

    def test_named_set_exists_in_named_file(self):
        source = RECOVERY.read_text(encoding=ENCODING)
        self.assertRegex(source, re.compile(r"^const forceableAggregateTypes = \{", re.MULTILINE))


if __name__ == "__main__":
    unittest.main()
