## Why

Beim Auflösen der Lessons-Datei (PR #523) landeten zunächst host-spezifische Angaben in Regeln und Skills (SDK-Pfad, „Dienst auf dem Host“, fehlendes Werkzeug auf dem Host, Shell-Eigenheit eines Harness) und mussten nachträglich entfernt werden. Mehrere Personen arbeiten am Repository; keine Regel nennt bisher, dass Regeln und Skills umgebungsneutral sein müssen, und die Retro prüft das bei ihren Vorschlägen nicht (#526).

## What Changes

- `.agents/instructions/agent-config.instructions.md` erhält nach „Eine Regel gehört dorthin …“ die Regel, dass Regeln und Skills für alle Mitwirkenden gelten: keine Host-Pfade und keine Schritte für eine bestimmte Maschine oder Agent-Umgebung; solche Einrichtung gehört in die eigene Umgebung.
- `.agents/skills/retro/SKILL.md` Schritt 4 („Check the proposed text“) erhält eine kurze Prüfung, die auf diese Regel verweist.

Non-Goals: keine weiteren Dateien, keine automatische Prüfung, keine Bereinigung anderer Regeln.

## Capabilities

### Modified Capabilities
- agent-workflows: Regeln und Skills sind umgebungsneutral formuliert; die Retro prüft das bei Vorschlägen.
