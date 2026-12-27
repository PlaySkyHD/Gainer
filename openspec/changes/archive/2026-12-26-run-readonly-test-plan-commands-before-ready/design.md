# Design

## Context

`refinement-readiness.md` verlangt Belege für das Verhalten von Fremdwerkzeugen und den Fehlerfall bei Null-Treffer-Prüfungen, aber nicht, die Befehle des Prüfplans auszuführen. Nachgestellt mit git 2.51.2: unbekannte Option Exit 129, ungültige Regex Exit 128, gültiges Muster ohne Treffer Exit 1 ohne Ausgabe.

## Decisions

- **Eigener Punkt** hinter dem Null-Treffer-Punkt: Jener gilt nur für Prüfungen, die aus null Treffern auf Erfolg schließen; diese Regel gilt für jeden Prüfplan.
- **Nur kurze, lesende Befehle:** So bleibt das Refinement ohne Nebenwirkungen und klein. Testsuiten, Builds und schreibende Befehle werden gekennzeichnet, nicht gestartet.
- **„Größer 1“ statt nur 129:** Eine ungültige Regex endet mit 128. Dieselbe Grenze nennt schon der Punkt „Legt das Design dieselbe Regel in mehreren Zieldateien fest“.
- **Die Regel bindet das Refinement.** Eine fehlende Kennzeichnung in bereits veröffentlichten Issues ist keine materielle Lücke und macht sie nicht `blocked-needs-refinement`.
- **Verworfen: Wiederholung in `refine-issue` oder `implement-issue`.** Beide verweisen auf `refinement-readiness.md`.
- **Verworfen: ein Skript, das Befehle aus dem Issue-Text ausführt.** Es müsste lesend und schreibend unterscheiden und würde Text aus einem öffentlichen Issue ausführen.

## Risks

- Ob ein Befehl kurz und nur lesend ist, bleibt ein Urteil des Agents. Im Zweifel wird er gekennzeichnet statt ausgeführt.
