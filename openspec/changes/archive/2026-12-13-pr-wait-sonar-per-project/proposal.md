# Proposal

## Why

Ein PR, der nur Skills, Regeln, Skripte oder Skill-Tests ändert, startet nur den Backend-Sonar-Job; `scripts/ci_changes.py` setzt `mobile` nur für App-Pfade. `scripts/pr_wait.py --once` meldete in PR #857 dann `ready` mit nur der Backend-Zeile und schwieg zum App-Projekt. Die Merge-Kriterien verlangen Sonar für alle betroffenen Projekte; der Agent rief deshalb `read_sonar.py` für die App auf (HTTP 404) und belegte die Nichtbetroffenheit von Hand (Issue #862).

## What Changes

- `sonar_lines` gibt bei mindestens einem erwarteten Projekt und ohne offene Checks je nicht erwartetem Projekt die Info `Sonar <key>: not expected, no Sonar job or check on <sha7>` aus.
- Ohne erwartetes Projekt bleibt die Ausgabe genau wie bisher (eine Zeile `Sonar: not expected, …`). Verdikt, Blocker und Pending ändern sich nicht.
- read-sonar-issues nennt die Zeile je Projekt als Beleg der Nichtbetroffenheit.
- Kein Breaking Change.

Non-Goals: Erkennung, welches Projekt erwartet wird (`expected_sonar`, `skips_sonar`, `ci_changes.py`), `merge-gate.md`, Verdiktlogik.

## Capabilities

### New Capabilities

(keine)

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Sonar-Nichtbetroffenheit je Projekt im PR-Bericht“.

## Impact

- Code: `scripts/pr_wait.py` (`sonar_lines`).
- Tests: `tests/skills/test_pr_wait.py` (`EvaluateTests`).
- Skill: `.agents/skills/read-sonar-issues/SKILL.md`.
- Keine APIs, Datenmodelle oder Produktkomponenten; Agent-Werkzeug außerhalb der Produkt-Journey. Security: keine Auswirkung.
