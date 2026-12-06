# Tasks

## 1. Backend

- [x] 1.1 Koffein in `NutritionPer100Grams`/`NutritionTotals`, Berechnung, `NutritionEntryValues` inkl. `CopyValuesFrom`, Gerichtsbestandteile, Grenzen (D1); Unit-Tests für Skalierung, leere Werte, Grenzen und Tagessumme.
- [x] 1.2 `CaffeineCurve` in Core (D4); Unit-Test gegen `contracts/fixtures/caffeine-curve.json`.
- [x] 1.3 Profil-Einstellungen `CaffeineHalfLifeHours`, `CaffeineBedtime`, `CaffeineToleranceMilligrams` mit Validierung und wirksamen Standardwerten (D5); Unit-Tests für Grenzen, Schritte und Standard.
- [x] 1.4 Migration `AddCaffeineTracking` (nur nullbare Spalten, Check-Constraints), Sync-Payloads, Snapshots, Verträge, OpenAPI (D1, D2, D5); Integrationstests mit Postgres: Sync mit und ohne Koffein, Profilfelder mit älterem Payload, zwei Nutzer.
- [x] 1.5 Open Food Facts `caffeine_100g` (D3); Test mit Fixture für 0,032 → 32 mg und ungültige Werte.
- [x] 1.6 MCP: `caffeineMilligrams` in `get_nutrition_days`, `get_caffeine`, Koffein in `log_food`/`update_nutrition_entry`, Einstellungen in `get_profile`/`set_profile`, Skill `fitness-data-principles` (D7); `ConnectorFlowTests` mit zwei Nutzern.

## 2. App

- [x] 2.1 Modell, Sync-Codec (Koffein nur mit Wert), API-Modelle, Tagessumme; Codec-Test, dass Koffein im Sync-Payload ankommt und ohne Wert fehlt.
- [x] 2.2 `caffeine_curve.dart` (D4); Test gegen dieselbe Fixture.
- [x] 2.3 Richtwerttabelle für BLS-Codes und Lizenzhinweis (D3); Tests für Espresso und entkoffeinierten Kaffee.
- [x] 2.4 Feld „Koffein (mg pro 100 g)“ im Formular, Anzeige im Mengenschritt nur mit Wert; Widget-Tests inkl. Grenzen.
- [x] 2.5 Profil-Einstellungen im Modell und Sync, Gruppe „Koffein“ auf „Persönliche Daten“ (D5, D6); Tests für Grenzen, Schritte und gesendete Felder.
- [x] 2.6 Zeile „Koffein“ unter der Tageskarte mit Vortag, Sheet mit `CustomPainter`, Hinweisen, Schätzungshinweis, Einstellungen-Weg, VoiceOver-Zusammenfassung (D6); Widget-Tests für Zeile, Sheet, Hinweise (400/401 mg, Toleranz), große Schrift, Semantik; Goldens bei Textgröße 1 und 2 über `goldens.yml`.

## 3. Abschluss

- [x] 3.1 `openspec validate add-caffeine-tracking --strict`, lokal Build, Format, betroffene Unit-, Integrations- und Flutter-Tests grün; CI-Jobs (Backend, Mobile, Goldens im linux-tests-Job, Sonar) belegt pr-delivery am Head.
