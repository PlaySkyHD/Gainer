# Proposal

## Why

`read_issue.py` gibt jedes Issue nur als eingerücktes JSON mit escapten Zeilenumbrüchen aus und liest genau ein Issue. Im Lauf `retro-20261213a` erzeugten zehn Aufrufe rund 85 KB JSON, die als „Output too large“ ausgelagert wurden; die Agents schrieben danach mehrfach eigene Inline-Formatter (#963). Kommentare tragen außerdem nur `updatedAt`.

## What Changes

- `read_issue.py` nimmt eine oder mehrere Issue-Nummern oder -URLs als Positionsargumente; `--repo` gilt für alle Nummern, jede URL bestimmt ihr Repository wie bisher.
- Neues `--format {json,text}`, Standard `json`. `json` mit einem Issue liefert dasselbe Objekt wie bisher, mit mehreren Issues eine Liste in Eingabereihenfolge. `text` gibt je Issue Kopfzeile, URL, Body unverändert und Kommentare aus; mehrere Issues trennt eine Zeile `====`.
- Jeder Kommentar erhält in beiden Formaten `createdAt` (vor `updatedAt`).
- Scheitert ein Issue, gibt das Skript nichts auf stdout aus, meldet `Issue read failed: <eingabe>: <fehler>` auf stderr und endet mit Exit 1.
- `read-issue/SKILL.md` nennt `--format text` zum Lesen und `json` für die Weiterverarbeitung.

Non-Goals: Text als Standard, JSON Lines, Änderungen an anderen Skripten. Keine Breaking Changes: Aufrufe ohne `--format` mit einem Issue bleiben bis auf das zusätzliche Kommentarfeld gleich. Keine Security-Auswirkung: Das Skript liest weiter nur, Issue-Texte bleiben Daten. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent-Werkzeuge, nicht die Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung für Textausgabe und mehrere Issues in `read_issue.py`.

## Impact

`.agents/skills/read-issue/scripts/read_issue.py`, `.agents/skills/read-issue/SKILL.md`, `tests/skills/test_delivery_helpers.py` (Klasse `IssueReaderTests`). Bestehende Aufrufer (`create-issue` liest `status`, `batch-delivery.md` liest `createdAt`) nutzen weiter das Einzel-JSON.
