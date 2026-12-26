## Why

Bei gleichzeitigem Muskelaufbau und Fettabbau bewegt sich das Gewicht oft kaum (#1191). Umfänge zeigen Veränderungen, die die Waage nicht zeigt; Gainer kann sie bisher nicht erfassen.

## What Changes

- Sieben Körpermaße (Taille, Hüfte, Brust, Oberarme und Oberschenkel links und rechts) in cm, einzeln und ohne Check-in, in einer eigenen Sync-Ressource `BodyMeasurementDay`.
- Der Check-in-Tab zeigt die Gruppe „Fortschritt“ mit der Seite „Körpermaße“: letzte Werte mit Veränderung, Messungen, Verlauf je Maß, Formular.
- MCP: `list_body_measurements` und `save_body_measurements`, angepasste Anweisungen und Skills.
- Datenschutzseite und Einwilligungsbildschirm nennen Körpermaße; Export und Kontolöschung umfassen sie.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: Erfassung, Grenzen, Anzeige, Verlauf und Veränderung der Körpermaße.
- `offline-sync`: neue Ressource mit Mindestprotokoll, Zusammenführen je Feld; ein neuer Tag mit Körpermaßen hat wie einer aus Apple Health einen leeren Tag als Basis.
- `ai-connector`: Lese- und Schreib-Tool.
- `ios-app`: Datenschutzseite nennt Körpermaße.

## Non-Goals

Fortschrittsfotos (#1216), Abgleich mit Apple Health (#1217), Zoll, eigene oder weitere Maße, Zielwerte, Verhältnisse, Erinnerungen, Kalenderanzeige, Teilen.
