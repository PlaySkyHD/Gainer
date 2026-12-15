# Design

## Context

Siehe proposal.md. Die Review-Pflichten verteilen sich auf `implement-issue` (Review vor dem Push), `pr-delivery` (PR-Review, Fixes, Main-Merge) und `merge-gate.md` (Merge-Kriterien). `code-review/SKILL.md` liefert Befunde; die Triage gehört dem Aufrufer.

## Goals / Non-Goals

- Ziel: eine einzige vollständige Fassung der Regeln zu Hinweisen und Rundengrenze.
- Kein Ziel: Delta-Brief für Fix-Nachprüfungen (#1103), Änderung an `code-review/SKILL.md` oder `review_brief.py`.

## Decisions

- **Ort der Regel:** Die vollständige Bedingung steht einmal in `implement-issue/SKILL.md` (Absatz „Review-Runden“), weil Runden vor dem Push dort beginnen und pr-delivery für Fixes ohnehin implement-issue nutzt. `pr-delivery` und `merge-gate.md` verweisen nur. Alternative: Regel in `code-review/SKILL.md` – verworfen, denn code-review ist L1-Adapter ohne Triage.
- **Bestätigter Fehler oder Merge-Blocker:** von der Triage bestätigter Befund Kritisch oder Wichtig sowie rote CI, rotes Sonar-Gate, Konflikt oder roter Check. Alles andere ist Hinweis, auch wenn ein echter Fix ohnehin einen neuen Head erzeugt (hält das Delta für #1103 klein).
- **Zählung:** jede `code-review`-Runde an einem neuen Head (Claude und Codex zusammen eine Runde), vor dem Push und im PR, Merge-Nachprüfungen eingeschlossen. Nachprüfung fehlender Regelabdeckung am selben Head und Codex-Wiederholung derselben Runde zählen nicht.
- **Eskalation:** Bräuchte es eine vierte Runde, hält der Workflow vor ihr an: agentic als Blocker mit Befund, Head, Rundenzahl und konkreter Frage, hybrid als direkte Rückfrage. Kein Merge und keine automatische vierte Runde; erst die Antwort erlaubt sie.
- **Externe Infrastruktur:** Nicht-Befund in `code-review.instructions.md`, damit Claude und Codex dieselbe Regel über den Pflichtpfad des Briefs erhalten.

## Risks / Trade-offs

- [Ein echter Fehler wird als Hinweis belassen] → Belassen nur mit Grund in der Prior-Datei und im Bericht; Folge-Issue bei klarem Nutzen.
- [Mehr Nutzerrückfragen nach Runde 3] → bewusst gewählt; der Nutzer entscheidet über Aufwand jenseits von drei Runden.
