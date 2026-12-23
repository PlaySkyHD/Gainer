# Proposal

## Why

Ein Review von `gitar-bot[bot]`, das noch läuft oder hängt, hält fertige PRs unbegrenzt auf (#1173). In PR #1172 waren alle Checks grün und das Sonar-Gate OK, `python3 scripts/pr_wait.py 1172 --once` endete trotzdem mit Exit 3, weil Gitars Kommentar bis zum Merge nur einen Lade-Spinner zeigte. Der Nutzer hat am 23.12.2026 entschieden: „Ja, generell ohne Gitar mergen“.

## What Changes

- Ein Lade-Spinner im Top-Level-Kommentar von `gitar-bot[bot]` ist nie ausstehend, unabhängig vom Zeitpunkt. Ohne offenen oder unbekannten Abschnitt darunter ist er Info (`progress spinner, no review result`), sonst Handlung.
- Laufende Check-Runs und unfertige Suiten der App `gitar-bot` halten den PR nicht mehr ausstehend. Ein laufender Check steht als Info im Bericht, ein fehlgeschlagener bleibt Handlung. Hat der Head nur Gitar-Checks, bleibt er ausstehend.
- Die Commit-Zeit des Heads (`head_time`) entfällt im Snapshot; sie bleibt der Standardwert von `--since` bei `--once`.
- `code-review` und die Merge-Kriterien erlauben den Merge ohne Gitar-Ergebnis ohne Nutzerfreigabe. `pr-delivery`, `merge-pull-request`, `watch-pull-request`, `babysit-pr` und der Docstring von `pr_wait.py` beschreiben dasselbe Verhalten.

Verworfen: eine Wartezeit von 30 Minuten. Ein Zeitablauf löst beim T3-Watch kein Ereignis aus, und in den 25 zuletzt gemergten PRs stand ein Ergebnis zum Head entweder nach höchstens etwa 1,5 Minuten oder gar nicht vor dem Merge. Bewusst in Kauf genommen: Ein Befund, den Gitar erst nach dem Merge schreibt, wird nicht vorher bearbeitet. Pflicht bleibt das Claude-Review.

Non-Goals: andere Bots, Gitar abschalten, Pflicht-Checks oder Branchschutz ändern, Auswertung fertiger Gitar-Kommentare. Keine Breaking Changes. Security: Es bleiben nur lesende GitHub-Aufrufe; die Vertrauensgrenze bleibt Autor `gitar-bot[bot]` beziehungsweise App-Slug `gitar-bot`, Kommentartext bleibt Daten. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „PR-Watch wertet bearbeitete Kommentare“ nimmt den Gitar-Spinner von „ausstehend“ aus; neue Anforderung „Merge wartet nicht auf Gitar“.

## Impact

- `scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`
- `.agents/skills/code-review/SKILL.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/pr-delivery/references/merge-gate.md`, `.agents/skills/merge-pull-request/SKILL.md`, `.agents/skills/watch-pull-request/SKILL.md`, `.agents/skills/babysit-pr/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
