# Proposal

## Why

Ernährungseinträge kennen nur Tag und Mahlzeit, aber keine Uhrzeit. Auswertungen über den Tagesverlauf, als Erstes die Koffein-Abbaukurve (#709), brauchen den Zeitpunkt jedes Eintrags. Die Uhrzeit gehört direkt in die Ernährung, statt ein zweites Erfassungsfenster zu bauen (Issue #711).

## What Changes

- Jeder Ernährungseintrag erhält eine lokale Uhrzeit (Stunde:Minute, Pflicht in der Datenbank).
- Standardzeiten je Mahlzeit an einer Stelle in Core: Frühstück 08:00, Mittagessen 12:00, Abendessen 19:00, Snacks 15:00.
- Migration `AddNutritionEntryTime` füllt bestehende Einträge nach Mahlzeit und schreibt je betroffenem Ernährungstag einen neuen Eintrag in den Sync-Feed, damit Apps die Tage neu ziehen.
- Der Server nimmt Einträge ohne Uhrzeit an (ältere Apps, MCP ohne Zeit): Eine am Tag schon gespeicherte Eintrags-ID behält ihre Uhrzeit, sonst gilt die Standardzeit der Mahlzeit. Kein Konflikt.
- Sync-Payload und Snapshot tragen `localTime` („HH:mm“); `NutritionEntryResponse` liefert sie.
- App: Uhrzeitfeld im Mengenschritt (heute aktuelle Zeit, sonst Standardzeit), änderbar im Bearbeiten-Sheet, dezent in der Eintragszeile. Einmaliges Neuladen der lokalen Ernährungstage ohne Verlust wartender Änderungen.
- Tagesvorlagen und Gerichte erhalten keine Uhrzeit. Beim Anwenden einer Vorlage gilt die Standardzeit der Mahlzeit, beim Einfügen eines Gerichts für heute die aktuelle Uhrzeit.
- MCP: `log_food` mit optionalem `time`, `update_nutrition_entry` ändert die Uhrzeit, `get_nutrition_days` liefert `localTime`.

### Non-Goals

- Koffein und Tageskurven (#709).
- Automatische Mahlzeitenwahl aus der Uhrzeit; die bestehende Vorwahl nach Tageszeit bleibt.
- Uhrzeiten an Vorlagen und Gerichten.
- Keine neue Sync-Ressource, daher keine neue Protokollversion.

## Capabilities

- **Geändert:** `meal-tracking`, `nutrition-day-templates`, `ai-connector`, `offline-sync`.

## Datenschutz

Die Uhrzeit ist Teil der bereits genannten Ernährungsdaten. Datenschutzerklärung und Privacy Manifeste bleiben unverändert; kein neuer Empfänger, keine neue Required-Reason-API.
