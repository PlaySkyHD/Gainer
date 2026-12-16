# Proposal

## Why

Seit #931 zeigt eine geteilte Seite ohne Körpergewicht die Makroziele eines Ziels mit Herkunft „Manual“. Der Ziel-Editor der App und `set_nutrition_targets` speichern aber auch ein nur in kcal, Salz, Ballaststoffen oder Ruhetag geändertes berechnetes Ziel als „Manual“. Es behält dann das gewichtsabhängige Fettziel (0,8 g je kg), aus dem sich das verborgene Körpergewicht zurückrechnen lässt (#935).

## What Changes

- Ohne Körpergewicht enthält die Momentaufnahme von Tag, Woche und Monat für jeden Tag nur das kcal-Ziel, unabhängig von der Herkunft des Ziels. Die Ausnahme für von Hand gesetzte Ziele aus #931 entfällt.
- Woche und Monat folgen über die bestehende Regel je Tag: mittleres Ziel nur kcal, „Kurz erklärt“ ohne Eiweiß- und Fettziel, „Eiweiß erreicht“ ohne Tage, Fuß „Makroziele“, Kartenhinweis.
- Die Beschreibung des MCP-Tools `create_share_link` nennt die neue Regel.
- Mit Körpergewicht ändert sich nichts; gegessene Kalorien und Makros bleiben.

Non-Goals: Ziel-Editor und Herkunft in der App, Sync, ein neues Feld „Makro-Herkunft“, der Hinweistext im Teilen-Sheet der App, bestehende Links (Teilen-Links sind in keinem Release enthalten).

Security: Die Seite zeigt weniger; keine neuen Daten oder Empfänger. Kein Breaking Change an API oder Datenmodell; das Feld `targetMacrosHidden` der Momentaufnahme bleibt.

Phase: private Kernjourney (Teilen-Links).

## Capabilities

### New Capabilities

### Modified Capabilities
- `sharing`: „Makroziele nur mit Körpergewicht“, „Makroziele im Zeitraum“ und „Hinweis auf ausgeblendete Makroziele“ blenden Makroziele ohne Körpergewicht auch bei von Hand gesetzten Zielen aus.
- `ai-connector`: „Makroziele beim Teilen über den Connector“ – die Beschreibung von `create_share_link` nennt die Regel ohne Einschränkung auf berechnete Ziele; die Zusammenfassung nennt „Makroziele“ auch bei einem von Hand gesetzten Ziel.

## Impact

- Backend: `SharedMacros.TargetMacrosHidden` und `VisibleTarget` in `src/Gainer.Core/Sharing/ShareSnapshot.cs` ohne Parameter für die Herkunft; Aufrufer in `ShareSnapshotBuilder` (Tag) und `SharePeriodSources.NutritionDay` (Woche, Monat); `ShareDaySources.IsManual` entfällt. Die Zusammensetzung mit Körpergewicht („Ziel von Hand festgelegt“) nutzt die Herkunft weiter.
- MCP: Beschreibung von `create_share_link` in `src/Gainer.Api/Mcp/GainerShareTools.cs`.
- Tests: `ShareSnapshotTests`, `SharePageTests`, `SharePeriodSnapshotsTests`, `ConnectorFlowTests.ShareLinks`.
