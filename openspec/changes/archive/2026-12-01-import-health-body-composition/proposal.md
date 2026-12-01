## Why

Körperfettwaagen (z. B. RENPHO) schreiben neben dem Gewicht auch Körperfett und Magermasse nach Apple Health. Gainer ignoriert diese Werte bisher. Wer in einer Diät Gewicht verliert, will sehen, ob Fett oder Magermasse sinkt.

## What Changes

- Der Check-in erhält zwei optionale Werte: Körperfett in Prozent (`bodyFatPercent`) und Magermasse in kg (`leanBodyMassKg`), je Tag ein Wert, zwei Nachkommastellen. Neue nullbare Spalten, keine Änderung bestehender Daten, kein neues Sync-Protokoll.
- Import aus Apple Health ohne Zutun: HealthKit `bodyFatPercentage` und `leanBodyMass`, je Tag und Messgröße die jüngste Probe (wie beim Gewicht im Check-in). Der Abgleich läuft beim Laden des Kalenders und des Körper-Tabs, bei der Rückkehr in die App (letzte 90 Tage, heute eingeschlossen) und nach dem Speichern eines Check-ins (dieser Tag). Werte landen nur in vorhandenen Check-ins; ein erneuter Abgleich mit gleichen Werten ändert nichts.
- Lesezugriff auf beide Typen fragt der vorhandene Check-in-Dialog mit an; der Abgleich selbst fragt nie.
- Anzeige neben dem Gewicht: Körper-Tab (heute und Verlauf), Kalendertag und Gewichtskarte (letzter Wert und Veränderung im Zeitraum).
- Server: Dashboard und `get_overview` liefern die Körperzusammensetzung des Zeitraums, `list_check_ins` die Tageswerte. Tage ohne Messung fehlen. `save_check_in` behält gespeicherte Waagenwerte.
- Bedarfsrechner (App und `preview_nutrition_targets`, dort mit `bodyFatCheckInDate`): Körperfett aus dem neuesten Check-in der letzten 30 Tage ist vorbelegt (Herkunft `checkIn`), wenn es zwischen 2 und 70 % liegt; in der App kann der Nutzer es ändern oder leeren. Körperfett ändert das Ergebnis nicht, es ergänzt die Vergleichsformel Katch-McArdle.
- Nicht übernommen: BMI (aus Gewicht und Größe ableitbar), viszerales Fett, Muskel- und Skelettmuskelmasse, Körperwasser, Knochenmasse, Protein, Grundumsatz der Waage und metabolisches Alter. Für diese Werte gibt es in HealthKit keinen Typ (BMR schreibt die Waage nicht als `basalEnergyBurned`).

## Capabilities

### Modified Capabilities

- `body-tracking`: Körperzusammensetzung aus Apple Health, Berechtigungen im Check-in-Dialog.
- `overview`: Waagenwerte in der Gewichtskarte und im Check-in des Tages.
- `ai-connector`: Körperzusammensetzung in `list_check_ins` und `get_overview`.
- `nutrition-targets`: Körperfett aus dem Check-in im Rechner und in der Herleitung.

## Impact

App (Pigeon, `NativeHealthKit.swift`, `CheckInHealthCoordinator`, `HealthBodyCompositionSync`, `BodyRepository`, Sync-Codec, Körper-Tab, Kalender, Übersicht, Bedarfsrechner), Core/Infrastructure (`DailyCheckIn`, Migration, Dashboard), API-Vertrag (optionales Feld `bodyComposition`), MCP, Fixture `energy-derivation-record.json`. Bestehende Nutzer sehen beim nächsten Öffnen des Check-ins einmal den Health-Dialog mit den beiden neuen Typen; bereits erteilte Freigaben fragt iOS nicht erneut an.
