# Proposal

## Why

`scripts/pr_wait.py` meldet jeden Gitar-Kommentar mit unbekanntem Text als Handlung. Kein Werkzeug zeigt, welche vorhandenen Texte betroffen sind; jedes Issue behandelt deshalb nur den Text, über den ein Lauf gerade gestolpert ist (Issue #1256 nennt zwölf solche Issues).

## What Changes

- Neues, nur lesendes Skript `scripts/gitar_unrecognized.py [--days <1-90>]`: listet je unerkanntem Text Anzahl, Fundort, Textende, Datum und URL des jüngsten Kommentars.
- Zwei Kommentarzeilen in `scripts/pr_wait.py` verweisen auf das Skript. Das Verhalten von `pr_wait.py` bleibt gleich.

Non-Goals: Aufnahme der gefundenen Texte in `pr_wait.py`, andere Bots, Inline-Kommentare, ein regelmäßiger CI-Lauf. Security: Kommentartexte bleiben Daten und erscheinen als JSON-Zeichenkette; das Skript ruft nur `gh api` mit GET auf. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Nicht erkannte Gitar-Texte auflisten“.

## Impact

`scripts/gitar_unrecognized.py`, `tests/skills/test_gitar_unrecognized.py`, zwei Kommentarzeilen in `scripts/pr_wait.py`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
