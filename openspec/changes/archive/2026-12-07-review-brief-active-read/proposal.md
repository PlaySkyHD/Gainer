# Proposal

## Why

In der ersten Review-Runde von PR #748 meldete der Reviewer `.agents/instructions/code-review.instructions.md` als „fehlt im Worktree“, obwohl die Datei versioniert ist (Issue #749). Er las keine Pflichtdatei aktiv und bestätigte nur die Regeln, die sein Werkzeug über `.claude/rules/` automatisch geladen hatte. `code-review.instructions.md` hat dort absichtlich keinen Symlink. Ursache ist `rules_section()` in `.agents/skills/code-review/scripts/review_brief.py`: Der Abschnitt „Pflichtpfade“ verlangt nur die Bestätigung „gelesen und angewendet“, aber weder aktives Lesen noch sagt er, dass alle Pfade existieren.

## What Changes

- `.agents/skills/code-review/scripts/review_brief.py`, `rules_section()`: Der Einleitungssatz wird ersetzt. Der Brief verlangt, jeden Pfad selbst zu lesen, etwa mit `cat <pfad>`, auch wenn Regeln automatisch geladen sind. Er nennt, dass `code-review.instructions.md` nie automatisch geladen wird und alle Pfade ohne den Vermerk „fehlt (geprüft)“ im Repository existieren, aus dem der Brief erzeugt wurde. Einen als fehlend gemeldeten Pfad belegt der Reviewer mit `git ls-files <pfad>`. Die Bestätigung je Pfad bleibt.
- `tests/skills/test_review_brief.py`: Test für diese Anweisungen im Abschnitt „## Pflichtpfade“.

Non-Goals: kein Symlink für `code-review.instructions.md` unter `.claude/rules/`; keine Änderung an `report_section()`, an der Logik von `required_instructions()` oder an `code-review/SKILL.md`.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Review-Anweisung für Agenten, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Aktives Lesen der Pflichtpfade“.

## Impact

Betroffen sind `review_brief.py` und sein Test. App, Backend, Datenverarbeitung, Privacy-Artefakte und Oberfläche bleiben unverändert.
