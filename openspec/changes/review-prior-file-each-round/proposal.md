# Proposal

## Why

In #834 (PR #910) und #917 (PR #934) kam der Bericht von Review-Runde 1 vor einer Kontext-Zusammenfassung an. Befunde und Antworten standen nur im Gesprächsverlauf; für Runde 2 brauchte `review_brief.py` die Datei `--prior`. Der Agent durchsuchte mehrfach das eigene Transkript ohne Erfolg und baute die Datei am Ende aus der Zusammenfassung nach, mit ungefährer Zuordnung und veralteten Zeilennummern (#914). `code-review/SKILL.md` Schritt 6 verlangt `--prior`, sagt aber nicht, wann und wo der Aufrufer diesen Stand festhält.

## What Changes

- `code-review/SKILL.md` Schritt 6: Der Aufrufer schreibt direkt nach der Triage jeder Runde deren Befunde (Kennung, Datei/Zeile, Kurztext, Head) und seine Antworten (behoben mit Commit, belassen mit Grund) in `review-<issue>-prior.md` im Temp-Verzeichnis (`tempfile.gettempdir()`), ohne Issue-Nummer `review-<branch>-prior.md` (`/` im Branchnamen als `-`). Runde 1 legt sie an, jede weitere Runde hängt einen Abschnitt `## Runde <n> (<head>)` an. Diese Datei ist das `--prior` der nächsten Runde.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Review-Stand je Runde als Datei sichern“.

## Impact

- Betroffen: `.agents/skills/code-review/SKILL.md`. Keine Skriptänderung: `review_brief.py` liest `--prior` bereits aus dem Temp-Verzeichnis. Keine Produktfunktion, keine APIs, keine Daten.
- Verworfen: Befunde im Laufdatensatz `agent-delivery/<n>.json` (JSON ist kein direkter `--prior`-Inhalt, Datensatzformat gehört zu deliver-issue); Speicherung im Worktree (Gefahr des Mitcommittens).
- Non-Goals: Inhalt der Antworten zu Ursachenstellen (#868), `--merge-of` (#877), Review-Fallback per nativem Subagent (#953).
