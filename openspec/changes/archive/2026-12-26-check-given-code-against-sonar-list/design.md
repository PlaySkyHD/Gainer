# Design

## Context

`SuperLinearRegexCheck` in sonar-python meldet S8786, wenn `RedosFinder` aus `sonar-regex-parsing` das Muster als `ALWAYS_QUADRATIC` einstuft. Der Lauf des Finders (2.35.0.15509) steht als Tabelle in #1267: Auslöser sind zwei erreichbare Wiederholungen, die dieselben Zeichen fressen, und bei Teilsuche eine Wiederholung am Anfang, jeweils wenn der Rest scheitern kann.

## Decisions

- **Eine Quelle:** Die Sonar-Liste bleibt in `agent-config.instructions.md`. Die Designphase verweist nur darauf.
- **Ort der Pflicht:** Punkt „Geordnete Umsetzungsschritte“ in `refinement-readiness.md`, weil dort die Prüfungen geplant werden. `refine-issue` und `implement-issue` lesen diese Datei und brauchen keine eigene Fassung.
- **Shell eingeschlossen:** Die Liste verweist auf `shell.instructions.md`.
- **Verworfen: „kein `.*?` vor einem Rückverweis“.** Der Finder meldet einen Rückverweis ohne `+` nicht.
- **Verworfen: lokale Prüfung.** Ein Teilmuster träfe nur diesen Fall; der Finder selbst bräuchte Java 21 für eine einzelne Regel.

## Risks

- Der Abgleich ist ein Urteil des Agents und kann Muster übersehen. Das Sonar-Gate im PR bleibt die maßgebliche Prüfung.
