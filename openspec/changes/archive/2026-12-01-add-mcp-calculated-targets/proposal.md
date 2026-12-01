## Why

Der Bedarfsrechner, die persönlichen Daten und die Aktivitätsvorschläge liegen auf dem Server, ein verbundener Assistent kann sie aber nicht nutzen (#417). Außerdem müssen App (#416) und MCP dieselbe erweiterte Herleitung speichern.

## What Changes

- Gemeinsamer Baustein „gespeicherte Herleitung“ als reine Funktion in Backend und App (Fixture `contracts/fixtures/energy-derivation-record.json`): `formulaResults`, endgültige `results`, Anpassung des Nutzers, Zieltempo, Herkunft der Eingaben und Körperziel-Snapshot.
- MCP-Tool `preview_nutrition_targets` (lesend) und `apply_calculated_nutrition_targets` (schreibend mit Bestätigung, Schreibgerät ab Protokoll 8).
- Skill und Server-Anweisungen: Berechnen nur auf ausdrücklichen Wunsch.
- Fehlerbehebung: `set_nutrition_targets` konnte ein heute begonnenes Ziel nicht ersetzen. Die neue Version behält jetzt dessen ID; ein nicht mehr entfernbares geplantes Ziel wird vor der Rückfrage erklärt.

## Capabilities

### Modified Capabilities

- `ai-connector`: Vorschau und Übernahme berechneter Ziele, Regeln für Assistenten, Ersetzen eines Ziels von heute.
- `nutrition-targets`: gespeicherte Herleitung berechneter Ziele.

## Impact

Backend (`Gainer.Core`, `Gainer.Api/Mcp`) und ein reiner Baustein in der App ohne Oberfläche. Keine Migration, kein neues Sync-Protokoll, keine geänderte HTTP-API.
