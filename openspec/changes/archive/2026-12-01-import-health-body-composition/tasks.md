## 1. App

- [x] 1.1 `CheckInHealthCoordinator.readBodyComposition`: jüngste Probe je Tag, alle Werte des Tages, Plausibilität wie im Formular, zwei Nachkommastellen
- [x] 1.2 `BodyRepository.updateBodyComposition`; fettfreie Masse nur unter dem Gewicht
- [x] 1.3 `HealthBodyCompositionSync` im Kalender, im Körper-Tab (nach dem Laden) und nach dem Speichern des Check-ins; Eingaben bleiben
- [x] 1.4 Gewichtskarte mit letztem Wert und Veränderung; heute nicht doppelt im Check-in des Kalenders

## 2. Server und MCP

- [x] 2.1 Dashboard-Vertrag `bodyComposition`, OpenAPI neu erzeugt
- [x] 2.2 `get_overview` mit Körperzusammensetzung, Test mit zwei Nutzern

## 3. Bedarfsrechner

- [x] 3.1 App und `CalculatedTargetPlanner`: Körperfett aus dem neuesten Check-in der letzten 30 Tage, Herkunft `checkIn`
- [x] 3.2 Herleitung (Dart, C#, Fixture) erlaubt `checkIn` für Körperfett

## 4. Prüfung

- [x] 4.1 `flutter analyze`, Format, betroffene Tests; volle Suiten
- [x] 4.2 `openspec validate --specs --strict`
