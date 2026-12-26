# Proposal

## Why

`ShareLinksCardioTests.OwnerSharesOwnRunWithTheHiddenRouteAndNobodyElseCan` sucht „47.1“, die Breite der Teststrecke, im JSON der ganzen Momentaufnahme. Darin steht auch der Erstellungszeitpunkt aus der echten Uhr. Entsteht die Momentaufnahme in Sekunde 47 mit Zehntel 1, scheitert der Test (1 von 600 Läufen), obwohl keine Koordinate enthalten ist (Issue #1278, CI-Lauf 51956733315).

## What Changes

- Der Test ersetzt vor der Textsuche nur den Wert von `createdAtUtc`. Er durchsucht weiter die ganze übrige Momentaufnahme mit denselben Suchtexten.
- Der Test läuft mit einer festen Uhr, deren Zeitpunkt „47.1“ enthält, und prüft diese Voraussetzung.
- Die Anforderung „Verdeckte Strecke“ bekommt dafür ein Szenario.

Non-Goals: Produktcode, `ShareLinkTestHost.cs`, Verhalten der Teilen-Links, weitere Tests. Security: Die Prüfung auf Koordinaten wird nicht schwächer; ausgenommen ist nur der Erstellungszeitpunkt. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Testzuverlässigkeit der bestehenden Teilen-Funktion, keine neue Funktion.

## Capabilities

### New Capabilities

### Modified Capabilities
- `sharing`: Anforderung „Verdeckte Strecke“ um das Szenario „Erstellungszeitpunkt mit den Ziffern eines Breitengrads“ ergänzt; der Anforderungstext bleibt gleich.

## Impact

`tests/Gainer.IntegrationTests/ShareLinksCardioTests.cs`; Hauptspec `openspec/specs/sharing/spec.md`.
