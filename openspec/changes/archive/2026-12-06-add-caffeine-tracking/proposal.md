# Proposal

## Why

Wer Kaffee, Tee, Cola oder Energy Drinks trinkt, weiß nicht, wie viel Koffein zur Schlafenszeit noch im Körper ist. Gainer erfasst Ernährung mit Nährwerten und seit #711 mit Uhrzeit je Eintrag. Koffein wird ein weiterer optionaler Nährwert, und die App zeigt eine geschätzte Abbaukurve über den Tag (Issue #709).

## What Changes

- Einträge, Tagesvorlagen-Einträge und Gerichtsbestandteile speichern optional Koffein in mg pro 100 g (0–100 000) und je Eintrag in mg, wie Ballaststoffe; leer heißt unbekannt. Migration `AddCaffeineTracking` mit nur nullbaren Spalten und Check-Constraints.
- Tagessumme `CaffeineMilligrams` nur aus Einträgen mit Angabe.
- Quellen: Open Food Facts `caffeine_100g` (g → mg), eine Richtwerttabelle in der App für sieben BLS-Codes (BfR/EFSA), manuelles Feld. KI-Schätzung und Etiketten-Scan bleiben ohne Koffein.
- Eine Abbauformel in Core und App mit gemeinsamer Fixture `contracts/fixtures/caffeine-curve.json`: Restmenge aus Einträgen des Tags und des Vortags, Halbwertszeit h, Rundung auf ganze mg.
- Profil `UserProfile` erhält drei optionale Einstellungen: Halbwertszeit (1,5–10 h, 0,5-h-Schritte, Standard 5 h), Schlafenszeit (Standard 23:00), Toleranz (0–200 mg, 5-mg-Schritte, Standard 30 mg). Leer heißt Standard; synchronisiert wie die übrigen Profilfelder.
- App: Zeile „Koffein“ in der Tageskarte, Sheet mit eigenem Diagramm (Schlafenszeit, Toleranzlinie), Hinweise über Toleranz und über 400 mg, Schätzungshinweis, Einstellungen auf „Persönliche Daten“ und aus dem Sheet.
- MCP: `get_nutrition_days` mit Koffein, neues Lese-Tool `get_caffeine`, `log_food`/`update_nutrition_entry` mit Koffein pro 100 g, `get_profile`/`set_profile` mit den drei Einstellungen; Skill `fitness-data-principles`.

### Non-Goals

- Assistent zum Schätzen der persönlichen Halbwertszeit (Folge-Issue).
- Koffein in KI-Schätzung, Etiketten-Scan, Durchschnitten und Kalender.
- Hinweis „letzter Kaffee bis“, Verknüpfung mit Schlafdaten, Benachrichtigungen.
- Keine neue Sync-Ressource und keine neue Protokollversion.

## Capabilities

- **Geändert:** `meal-tracking`, `food-catalog`, `body-tracking`, `ai-connector`.

## Datenschutz

Koffein ist Teil der bereits genannten Ernährungsdaten; die Einstellungen gehören zum Profil. Datenschutzerklärung und Privacy Manifeste bleiben unverändert: kein neuer Empfänger, keine neue Datenkategorie, keine Required-Reason-API. Open Food Facts erhält keine zusätzlichen Daten.
