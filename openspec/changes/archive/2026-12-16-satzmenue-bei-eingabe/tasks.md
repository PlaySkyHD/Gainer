# Tasks

## 1. Regressionstests

- [x] 1.1 In `apps/mobile/test/ui/training/set_input_focus_test.dart` Szenario „Menü am letzten Satz bei offener Tastatur“ als Widget-Test; ohne Fix rot (das Menü nimmt dem Feld den Fokus)
- [x] 1.2 Szenarien „Eintrag beendet die Eingabe“ und „Menü ohne Auswahl schließen“ im selben Test

## 2. Umsetzung

- [x] 2.1 `_SetNumber` legt einen eigenen `FocusScope` um den `CupertinoMenuAnchor` (Test 1.1 grün)
- [x] 2.2 Die Einträge des Satzmenüs beenden vor jeder Aktion eine laufende Zahleneingabe (Test 1.2 grün)

## 3. Prüfungen

- [x] 3.1 `flutter analyze`, `dart format --set-exit-if-changed lib test`, Komplexitätsprüfung und `Verify-Mobile.ps1 -Phase FlutterChecks`
- [x] 3.2 Betroffene Tests über `scripts/affected_flutter_tests.py`; bestehende Satzmenü-Tests grün
- [x] 3.3 Goldens geprüft (Diff unter `lib/ui/`), erwartet unverändert
