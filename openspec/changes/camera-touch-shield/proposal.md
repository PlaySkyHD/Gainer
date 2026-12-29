# Proposal: Sheet „Hinzufügen“ bleibt bei offener Kamera offen

## Why

Nach „Use Photo“ ist das Sheet „Hinzufügen“ geschlossen; Vorschlag der KI-Schätzung und Etikett-Prüfung erscheinen nicht (#1355). Ein Tipp auf den Hintergrund des Sheets bei offener Kamera ergibt im Widget-Test genau dieses Bild. iOS reicht unbehandelte Berührungen eines präsentierten View-Controllers an den präsentierenden weiter, hier an Flutter.

## What Changes

- Die iOS-App verarbeitet nur Berührungen, die in ihrer eigenen Ansicht begonnen haben.
- Solange Kamera oder Barcode-Scanner offen sind, schließt weder ein Tipp noch Wischen das Sheet „Hinzufügen“, und seine Knöpfe reagieren nicht.

**Non-Goals:** Änderungen an KI-Schätzung, Etikett-Erkennung, Server oder MCP-Tools. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderung „Berührungen fremder Ansichten“.
- `ai-meal-estimation`: neue Anforderung „Sheet bei offener Kamera“.

## Impact

- `apps/mobile/ios/Runner` (View-Controller, Storyboard, Projektdatei), `NutritionViewModel`, `NutritionScreen`. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit und Datenschutz: keine neuen Daten oder Empfänger; Fotos gehen weiter nur nach Zustimmung an den Server.
