# Proposal

## Why

Gainer zeigt ein Trainingsjahr nur als Statistik und Wochenrückschau. Es fehlt ein Rückblick, den man gern durchklickt und teilt (#1332). Vertippte Sätze (80 statt 8 Wiederholungen) würden einen Rückblick verfälschen, denn die App fragt bisher nirgends nach.

## What Changes

- „Dein <Jahr>“: bis zu zehn bildschirmfüllende Karten aus den lokalen Trainingsdaten des letzten abgeschlossenen Kalenderjahres.
- Davor fragt eine Prüfseite nach Sätzen, die stark vom üblichen Wert abweichen. Offene Sätze zählen im Rückblick nicht mit.
- Einstieg: Karte in der Übersicht vom 1. bis 31. Januar, ganzjährig eine Zeile in der Statistik.
- Teilen als PNG (1080 × 1920) über das iOS-Teilen-Menü, ohne Körpergewicht und Kontodaten.

Non-Goals: öffentlicher Link, Video, Musik, Ranglisten, MCP-Tool, Serverberechnung, Auswahl älterer Jahre, Mitteilung, Ernährung, Rückfrage bei der Eingabe (#1334).

Security: Alle Daten kommen aus der lokalen Datenbank des angemeldeten Kontos. Bestätigungen und Merker liegen je Konto auf dem Gerät und werden nicht synchronisiert. Das Bild verlässt die App nur über das Systemmenü; die temporäre Datei wird danach gelöscht. Datenschutzseite und Privacy Manifeste bleiben unverändert: keine neue Datenkategorie, kein neuer Empfänger. Keine Breaking Changes.

## Capabilities

### New Capabilities
- `year-review`: Zeitraum, Satzprüfung, Karten, Bedienung und Teilen des Jahresrückblicks.

### Modified Capabilities
- `overview`: „Deine Woche“ steht oben statt an erster Stelle; neue Anforderung „Karte Dein Jahr“.
- `training-statistics`: Zeile „Dein <Vorjahr>“ unter „Wochenrückschau“.
- `app-design`: eigene Farbrollen des Jahresrückblicks.
- `ios-app`: Text für „Bild sichern“ in der `Info.plist`.

## Impact

Nur die App (Produktausbau nach der Kernjourney): neue Dateien unter `lib/domain/models`, `lib/data/repositories/insights` und `lib/ui/features/year_review`, Einbau in Übersicht und Statistik, `Info.plist`. Backend, API, Datenbankschema und Sync-Protokoll sind nicht betroffen. `backend.instructions.md` erhält die Ausnahme von der MCP-Parität.
