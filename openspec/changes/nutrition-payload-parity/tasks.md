# Tasks

## 1. Paritätstest

- [x] 1.1 Zuordnungstabellen (direkt, `per100Grams`-Abflachung gemeinsam für beide Modelle, Auslassung `totals`) und Prüfhelfer mit Feldpfad-Abweichungen in `apps/mobile/test/data/sync/nutrition_payload_parity_test.dart` anlegen. Prüfung: Negativtests für unbekannten Top-Level-/Nährwertschlüssel, verwaiste Regel und veränderten Wert grün.
- [x] 1.2 Vollständig befüllten Eintrag (150 g = 2 × 75 g, Koffein, Marke, `source`, `localTime`) über `nutrition-day` mit `saveNutritionDay` prüfen, denselben Eintrag über `NutritionDayTemplate` mit `saveNutritionDayTemplate` (ohne `localTime`). Prüfung: `flutter test test/data/sync/nutrition_payload_parity_test.dart`.
- [x] 1.3 Vollständigen Gerichtsbestandteil über `reusable-meal` mit `saveReusableMeal` prüfen. Prüfung: wie 1.2.
- [x] 1.4 Minimalfälle je Modell, 0-Nährwerte sowie fehlende vs. `null` ältere JSON-Formen prüfen. Prüfung: wie 1.2.

## 2. Abgleich

- [x] 2.1 Gegenproben einzeln (Codec ohne `localTime`, ohne `fiberGramsPer100Grams` im Tageszweig, ohne Ballaststoffe im Gerichtszweig): neuer Test rot, danach vollständig zurückgenommen. Prüfung: Testlauf je Gegenprobe, `git diff lib` leer. Ergebnis: ohne `localTime` rot (Vollparität Tageseintrag), ohne `fiberGramsPer100Grams` im Tageszweig rot (Tageseintrag, 0-Werte, Vorlage), ohne Ballaststoffe im Gerichtszweig rot (Gerichtsbestandteil); jeweils zurückgenommen.
- [x] 2.2 `flutter test --reporter failures-only test/data/sync/nutrition_payload_parity_test.dart test/data/sync/nutrition_entry_time_codec_test.dart test/data/sync/sync_payload_codec_test.dart`, `flutter analyze --fatal-infos`, `dart format --output=none --set-exit-if-changed lib test pigeons` grün.
