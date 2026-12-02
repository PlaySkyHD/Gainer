## Why

`scripts/pr_wait.py` wertet Kommentare nur nach `created_at` (#499). Gitar legt zuerst einen Platzhalter mit Lade-Spinner an und schreibt das Review-Ergebnis später per Edit in denselben Kommentar (PR #510: erstellt 08:11:02Z, bearbeitet 08:11:58Z). Der wartende Lauf endet deshalb schon auf dem Platzhalter mit „action needed“, und ein `--since` nach dem Platzhalter blendet spätere Edits mit Befunden aus. Gleichzeitig meldet `--once` bereits bewertete Kommentare bei jedem Aufruf erneut; den passenden `--since`-Wert nennt weder der Bericht noch der Skill.

## What Changes

- `pr_wait.py` zählt einen Kommentar ab seiner letzten Bearbeitung (`updated_at`, sonst `created_at`).
- Ein Kommentar mit Review-Bot-Spinner (`gitar-spin.svg`) gilt als ausstehend statt als Handlung.
- Der Bericht nennt den `--since`-Wert, der die gemeldeten Kommentare ausblendet; spätere Edits melden sie erneut.
- Skill watch-pull-request und Lessons beschreiben den Ablauf.

Non-Goals: keine inhaltliche Auswertung von Bot-Urteilen (etwa „Approved“), keine Änderung an Checks, Sonar oder Mergeability. Keine Produktänderung.

## Capabilities

### Modified Capabilities
- agent-workflows: PR-Watch-Helfer berücksichtigt bearbeitete Kommentare und Review-Bot-Platzhalter.
