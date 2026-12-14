# Proposal

## Why

Drei Läufe desselben Tages (PR #1029, #1031, #1033) starteten die erste Claude-Review-Runde mit einem unersetzten Brief-Platzhalter (`$(Brief folgt)`), weil der Prompt im Tool-Parameter eine Shell-Substitution enthielt; jede verworfene Runde kostete 7–10 % des Laufs (#1032). In PR #1016 übernahm der Agent einen Gitar-Befund zu git-Verhalten ungeprüft; das Nachstellen widerlegte ihn erst zwei Review-Runden und sechs Commits später (#1018). `code-review/SKILL.md` regelt weder die Übergabe des Briefs noch, wann ein Bot-Befund als bestätigt gilt.

## What Changes

- `code-review/SKILL.md`, Schritt 4: Die Ausgabe von `review_brief.py` per Umleitung in `review-<issue>-brief-round<n>.md` im Temp-Verzeichnis schreiben (ohne Issue-Nummer `review-<branch>-brief-round<n>.md`), Ergänzungen anhängen. Der Reviewer-Prompt nennt nur den Pfad und verlangt `cat <datei>` als ersten Schritt. Vor dem Start prüft der Aufrufer den Prompt auf `$(` und spitze Platzhalter.
- Abschnitt „Zusätzliches Codex-Review“, Zeile „Brief“: dieselbe Brief-Datei wie für Claude.
- Abschnitt „Optionale PR-Bots“: Ein Bot-Befund gilt erst nach eigener Prüfung als bestätigt; behauptetes Werkzeugverhalten wird vor dem Fix nachgestellt, Befehl und Ergebnis stehen in der Antwort, sonst wird der Befund mit Beleg abgelehnt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Review-Brief als Datei an den Reviewer“ und „Bot-Befund zu Werkzeugverhalten vor dem Fix nachstellen“.

## Impact

- Betroffen: nur `.agents/skills/code-review/SKILL.md`. Keine APIs, Datenmodelle oder Backend-Komponenten; kein Produktverhalten, daher keine Zuordnung zur Kernjourney.
- Non-Goals: `review_brief.py` (kein `--output`-Parameter; die Umleitung genügt, der Fehler entsteht beim Prompt), Regeln für neue Review-Runden (#950), Aufrufer-Skills `implement-issue` und `pr-delivery`.
- Security: Die Brief-Datei liegt im Temp-Verzeichnis wie die bestehende Prior-Datei und enthält nur Diff-Metadaten, Regelpfade und PR-Text, keine Secrets. Breaking Changes: keine.
- Fremdwerkzeug belegt: Ein Codex-Kind liest das Temp-Verzeichnis im Standard-Sandbox (`codex sandbox -- cat <TMPDIR>/…`, codex-cli 0.175.0); der native Claude-Subagent las die Brief-Datei per `cat` in PR #1029.
