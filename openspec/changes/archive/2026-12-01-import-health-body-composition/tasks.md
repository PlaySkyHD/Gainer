## 1. Native und Plattform

- [x] 1.1 Pigeon: `PlatformBodyCompositionSample`, `readBodyCompositionSamples`; Dart neu generiert und formatiert
- [x] 1.2 Swift: Lesen von `bodyFatPercentage` (Anteil × 100) und `leanBodyMass` (kg); beide Typen im Check-in-Dialog
- [x] 1.3 Dart-Port `HealthPlatform.readBodyCompositionSamples` mit Fakes und Adaptertest

## 2. App-Daten

- [x] 2.1 `DailyCheckIn` um `bodyFatPercent` und `leanBodyMassKg`; Sync-Codec sendet sie nur gesetzt
- [x] 2.2 `BodyRepository.updateBodyComposition`; Speichern, Schritte, Ruhewerte und Health-Gewicht behalten die Werte
- [x] 2.3 `CheckInHealthCoordinator.readBodyComposition`: jüngste Probe je Tag, Plausibilität, zwei Nachkommastellen
- [x] 2.4 `HealthBodyCompositionSync` im Kalender, im Körper-Tab und nach dem Speichern des Check-ins

## 3. Anzeige

- [x] 3.1 Körper-Tab: Zeilen heute, Verlauf mit Körperfett und Magermasse
- [x] 3.2 Kalendertag und Gewichtskarte mit letztem Wert und Veränderung im Zeitraum

## 4. Server und MCP

- [x] 4.1 Spalten mit Migration (nur hinzufügen), Validierung, Sync und Abfragen
- [x] 4.2 Dashboard-Vertrag `bodyComposition`, OpenAPI neu erzeugt
- [x] 4.3 `list_check_ins`, `get_overview`; `save_check_in` behält Waagenwerte
- [x] 4.4 `ConnectorFlowTests` mit zwei Nutzern, Persistenz- und Dashboardtests

## 5. Bedarfsrechner

- [x] 5.1 App und `CalculatedTargetPlanner`: Körperfett aus dem neuesten Check-in der letzten 30 Tage, Herkunft `checkIn`
- [x] 5.2 Herleitung (Dart, C#, Fixture) erlaubt `checkIn` für Körperfett

## 6. Prüfung

- [x] 6.1 `flutter analyze`, Format, betroffene Tests; volle Suiten
- [x] 6.2 `openspec validate --specs --strict` nach dem Archivieren
