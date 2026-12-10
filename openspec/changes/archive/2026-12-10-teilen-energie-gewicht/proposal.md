# Proposal

## Why

Eine geteilte Seite zeigt die Energie einer Einheit mit ihrer Herkunft. Eine Schätzung (`power`, `heartRate`, `speed`, `met`) hängt linear vom Körpergewicht ab: Krafttraining ohne Profilangaben ergibt 2,5 · Gewicht · Stunden, aus „60 min, 200 kcal“ folgen 80 kg. Wer die Seite sieht, kann so das Gewicht zurückrechnen, auch wenn der Nutzer „Körpergewicht“ nicht eingeschaltet hat (#930, Fund aus PR #925). Die Teilen-Seiten sind noch in keinem Release; die Lücke soll vor dem ersten Release geschlossen sein.

## What Changes

- Momentaufnahme und Seite von Training, Tag, Woche und Cardio lassen geschätzte Energie weg, wenn die Seite kein Körpergewicht zeigt (Schalter aus, bei Cardio immer). Gemessene und eingetragene Energie (`watch`, `imported`, `manual`) bleibt.
- In „Einheiten“ der Woche steht bei einer ausgeblendeten Schätzung „ausgeblendet“. Eine Energiesumme mit ausgeblendeter Schätzung entfällt ganz; heute zeigt keine Seite eine solche Summe.
- Der Fuß der Seite und die Zusammenfassung von `create_share_link` vor der Bestätigung nennen „geschätzte Energie“ unter „Ausgeblendet“, wenn deshalb etwas fehlt. Die Beschreibung des MCP-Tools nennt die Regel.
- Das Teilen-Sheet von Training und Tag erklärt unter dem Schalter „Körpergewicht“, dass ohne ihn auch geschätzte Energie fehlt. Die feste Zeile einer Cardio-Einheit nennt „Energie“ nur noch bei gemessener oder eingetragener Energie.
- Datenschutzseite: Der Satz zum Rückschluss auf das Körpergewicht wird ersetzt durch „Geschätzte Energie erscheint nur zusammen mit dem Körpergewicht.“; der Edge-Smoke prüft den neuen Satz und das Fehlen des alten.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `sharing`: Energie im geteilten Training erscheint als Schätzung nur mit Körpergewicht; neue Anforderungen für die Regel über alle Arten und für den Hinweis in Fuß und Sheet.
- `ai-connector`: Die Zusammenfassung von `create_share_link` nennt ausgeblendete geschätzte Energie.
- `ios-app`: Die Datenschutzseite nennt statt des Rückschlusses auf das Körpergewicht, dass geschätzte Energie nur mit dem Körpergewicht erscheint, und bei Cardio gemessene oder eingetragene Energie.

## Impact

- Server: `src/Gainer.Core/Sharing` (Momentaufnahme von Training, Cardio und Einheiten der Woche), `src/Gainer.Api/Sharing` (Fuß, Zelle in „Einheiten“), `src/Gainer.Api/Mcp/GainerShareTools.cs` (Zusammenfassung, Tool-Beschreibung).
- App: `apps/mobile/lib/ui/features/sharing/share_link_sheet.dart`, `apps/mobile/lib/domain/models/sharing/share_link_cardio.dart`, Goldens des Teilen-Sheets.
- Datenschutz: `deploy/Caddyfile`, Edge-Smoke in `.github/workflows/ci.yml`.
- Kein Sync-Protokoll, keine Migration, keine Vertragsänderung der REST-API. Bestehende Links gibt es in keinem Release.
