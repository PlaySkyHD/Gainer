# Proposal

## Why

Issue #707 belegt eine Lücke: Ein unabhängiger Reviewer kann keine Befunde melden, obwohl er erforderliche Regeldateien nicht gelesen hat. Der Abschluss muss neben Head und Diff auch die Anwendung dieser Regeln abdecken.

## What Changes

- Der Review-Brief benennt erforderliche Regeldateien einzeln; der Bericht bestätigt Lesen und Anwendung je Pfad.
- Fehlende oder negative Bestätigungen halten das Review offen. Eine neue unabhängige Task-Runde prüft den betroffenen ursprünglichen Diff unter den fehlenden Regeln.
- Vorhandene Head-Abdeckung und der Fallback mit neuem Claude-Subagent bleiben erhalten. Nachweislich fehlende optionale Einstiegsdateien erzeugen keine Pflichtlücke.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: Neue Anforderung „Regelabdeckung des unabhängigen Reviews“ ergänzt die bestehenden Review-Verträge.

## Impact

Betroffen sind `.agents/skills/code-review/SKILL.md` und genau dieser archivierte OpenSpec-Change mit Sync in die Hauptspec. Keine neuen Dependencies oder Layer-Kanten. APIs, Datenmodelle, Backend, UI, Sync und private Kernjourney bleiben unverändert. Keine Breaking Changes und keine geänderte Datenverarbeitung oder Security-Regeln.

Nichtziele: neue Review-Werkzeuge, Freitext-Parser, kopierte Fachregeln, öffentliche Kommentare oder rückwirkende Prüfung von PR #706.
