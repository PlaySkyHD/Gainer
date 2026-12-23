# Proposal

## Why

Reviewer lesen Pflichtdateien des Review-Briefs oft nicht selbst, sondern verlassen sich auf automatisch geladene Fassungen (#1179). In 39 von 72 gemessenen Review-Läufen vom 15. bis 23.12.2026 fehlte mindestens eine Pflichtdatei, fast immer `security.instructions.md`, `CLAUDE.md` oder `.claude/CLAUDE.md`. Dann gilt die Regelabdeckung als unvollständig, und eine Nachprüfung am selben Head wird fällig. Einen wörtlich genannten Befehl führten dagegen alle 71 Reviewer aus, die einen bekamen.

## What Changes

- `review_brief.py` gibt im Abschnitt „Pflichtpfade“ nach der Pfadliste fertige `cat`-Befehle aus, je Gruppe einen `bash`-Codeblock mit höchstens 20.000 Bytes Dateiinhalt. Eine größere Einzeldatei bekommt ihren eigenen Befehl. Fehlende Einstiegsdateien stehen in keinem Befehl.
- Volle Runde und Fix-Nachprüfung nennen alle vorhandenen Pflichtpfade, die Merge-Nachprüfung nur die von main geänderten. Gibt es keine, entfallen Befehle und Anweisung.
- Der Einleitungstext verlangt, jeden Befehl einzeln auszuführen, auch bei geladenen Regeln, und gekürzte oder ausgelagerte Ausgaben nachzulesen.

Verworfen: ein einziger `cat` über alle Pfade, weil fünf Regeldateien mit zusammen 33 KB nur eine Vorschau von 2 KB lieferten. Verworfen: automatisch geladene Fassungen als gelesen werten, weil der Brief nicht belegen kann, dass sie dem geprüften Stand entsprechen.

Non-Goals: Berichtsformat, Auswahl der Pflichtpfade, Dateiliste und Diff des Briefs, `code-review/SKILL.md`, Symlinks unter `.claude/rules/`. Keine Breaking Changes. Security: Das Skript liest zusätzlich nur Dateigrößen bereits gewählter Repository-Pfade; Pfade werden für die Shell gequotet. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Aktives Lesen der Pflichtpfade“ verlangt fertige `cat`-Befehle; neue Anforderung „Aufteilung der Lesebefehle im Review-Brief“.

## Impact

- `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
