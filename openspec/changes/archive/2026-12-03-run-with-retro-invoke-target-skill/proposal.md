## Why

Bei der eigenständigen Ideenaufnahme für #560 lud ein Agent `run-with-retro` mit dem Ziel `create-idea`, las danach aber nur `create-idea/SKILL.md` und legte das Issue direkt an. Der Nutzer brach den Schreibaufruf ab; Suche und Anlage mussten nach dem eigentlichen Skill-Aufruf wiederholt werden (#561). Ursache: `run-with-retro` Schritt 2 sagt nur „Führe den Zielskill aus.“ und lässt offen, dass der Zielskill über den Skill-Mechanismus der Laufzeit aufgerufen wird.

## What Changes

- `run-with-retro` Schritt 2: Der erste Satz wird ersetzt durch „Rufe den Zielskill über den Skill-Mechanismus der Laufzeit mit dem Originalauftrag auf. Nur SKILL.md zu lesen und die Schritte nachzubauen ersetzt den Aufruf nicht.“ Der Rest von Schritt 2 bleibt unverändert.
- Der Satz nennt keine laufzeitspezifischen Toolnamen und gilt damit für alle Agent-Laufzeiten.

Non-Goals: keine Änderung an anderen Skills, an den Schichtmetadaten oder an layers.json.

## Capabilities

### Modified Capabilities
- agent-workflows: run-with-retro ruft den Zielskill über den Skill-Mechanismus der Laufzeit auf.
