# Proposal

## Why

Nach dem Fix eines bestätigten Befunds prüft heute jede Folgerunde den ganzen PR-Diff erneut, obwohl nur wenige Zeilen neu sind. Das kostete etwa 8 % des Laufgewichts je Reviewer-Runde (#948/PR #975) und bei #1044/PR #1059 mit 12 Runden etwa 40 % für die Claude-Reviewer. `review_brief.py --merge-of` kennt eine Delta-Prüfung nur für Main-Merges; ein Fix-Commit fällt auf die volle Runde zurück. Issue #1103, Paket B aus #950, Nutzerentscheidung vom 2026-12-15, Punkt 2.

## What Changes

- `review_brief.py`: neue Option `--fix-of <vor-head>` (Pflicht `--prior`, schließt `--merge-of` aus). Sind Vor-Head Vorfahr des Heads, kein Merge-Commit dazwischen und die Merge-Basis gleich, ersetzt ein Abschnitt „Fix-Nachprüfung“ den Review-Scope durch die Dateien aus `git diff <vor-head> <head>`. Sonst verlangt der Brief die volle Runde mit Grund. Ein so geprüfter Head gilt als vollständig geprüfter Vor-Head für `--merge-of` und ein weiteres `--fix-of`.
- `code-review/SKILL.md` Schritt 4, Schritt 6 und der Absatz danach: Aufruf und Bedingung der Fix-Nachprüfung; die Ausnahme zum Zusammensetzen von Belegen gilt für Merge- und Fix-Nachprüfung.
- `pr-delivery/SKILL.md` Schritt 5 und `merge-gate.md` verweisen auf die Fix-Nachprüfung aus code-review.

Non-Goals: Wann eine Folgerunde nötig ist und die Rundengrenze (#950, Absatz „Review-Runden“ in implement-issue). Merge ohne Claude- und Codex-Review am aktuellen Head bleibt verboten. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Fix-Nachprüfung nach Korrektur eines Befunds“; „Regelabdeckung des unabhängigen Reviews“ erlaubt das Übernehmen der Abdeckung auch über eine Fix-Nachprüfung; „Review-Brief per Skript“ nimmt auch die Fix-Nachprüfung von der Pflicht aus, jede geänderte Datei am Head zu lesen.

## Impact

`.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`, `.agents/skills/code-review/SKILL.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/pr-delivery/references/merge-gate.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
