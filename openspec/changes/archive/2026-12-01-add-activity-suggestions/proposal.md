## Why

Der Bedarfsrechner braucht Alltagsstufe und Einheiten. Beides liegt in Gainer schon vor: Schritte in den Check-ins, Training in Workouts und Cardio-Einheiten. Ohne Vorschläge müsste der Nutzer die Werte schätzen (#415, Teil von #410).

## What Changes

- Reine Funktion in C# und Dart mit gemeinsamer Fixture `contracts/fixtures/activity-suggestions.json`: Alltagsstufe aus den Schritten und je Art eine Einheit aus den letzten 28 Tagen bis gestern, mit Abzug der Schritte erfasster Geh- und Lauf-Einheiten.
- Datensammler auf dem Server (für die MCP-Berechnung, #417) und in der App (für das Rechner-Sheet, #416, offline).
- Kein MCP-Tool, keine neue Oberfläche und keine neuen Cardio-Arten: Die weiteren Arten sind #421; bis dahin greift der Geh- und Lauf-Abzug in echten Daten nicht.

## Capabilities

### Modified Capabilities

- `nutrition-targets`: Aktivitätsvorschläge für den Bedarfsrechner.
