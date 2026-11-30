# Proposal

## Why

Das UI-Audit nach den Human Interface Guidelines fand in Cardio, Körper, Übersicht und Kalender stille Aktionen und verlorene Daten: Eine laufende HRV-Messung ging beim Zurückwischen ohne Rückfrage verloren, Gewichte standen trotz Kontoeinheit lbs fest in kg, das Zieldatum ließ sich nur per langem Drücken entfernen, eigene Tippflächen reagierten nicht beim Drücken, Start, Stopp und Löschen gaben keine Haptik und Fehler standen weit weg von der Aktion oder fehlten ganz.

## What Changes

- HRV-Messung: Abbrechen, Zurück und Wiederholen fragen nach, wenn dabei eine laufende Messung oder ein ungesichertes Ergebnis verloren ginge. Das Ende der Messung ist spürbar und wird angesagt.
- Haptik bei Start und Ende der Cardio-Aufzeichnung, beim Verwerfen und Löschen einer Einheit, beim Sichern von Check-in und Ziel; Bestätigungen bei Duplizieren und Löschen von Vorlagen.
- Eigene Tippflächen (laufende Karte, Zonen-Chips, Hinweise zu den Einstellungen, Kalendertage, Vorlagen- und Phasenzeilen) laufen über `GainerPressable`: Druckzustand, Button-Semantik, 44 pt, langes Drücken mit Haptik und als VoiceOver-Aktion.
- Gewicht überall in der Kontoeinheit (Körper, Gewichtskarte, Kalender, Health-Import), ohne überflüssige Nachkommastelle.
- Körper: „Zieldatum entfernen“ als sichtbare rote Zeile; Verlaufszeilen öffnen den Check-in des Tages.
- Fehler an der Aktion (Ergometer, Notiz, Start, Live, Einstellungen, Statistik mit „Erneut versuchen“), Textalternativen für Puls-, Ruhe- und Gewichtsdiagramme, kcal an den Kalorienzahlen der Ernährungskarte, Rhythmus-Symbol statt „…“, Scrollen im Kalender ohne Gleiten bei reduzierter Bewegung, Karten ohne Ziel ohne Pfeil.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: neue Anforderungen „Rückmeldung bei Aufzeichnung und Messung“, „Tippflächen im Cardio-Bereich“ und „Fehler und Textalternativen im Cardio-Bereich“.
- `body-tracking`: neue Anforderungen „Gewicht in der Kontoeinheit“ und „Zieldatum und Verlauf direkt bedienbar“.
- `overview`: neue Anforderungen „Rückmeldung im Monatskalender“ und „Beschriftung in der Übersicht“.

## Impact

Nur App: `lib/ui/features/cardio`, `body`, `progress`, `calendar`, neue Formatierung `lib/domain/models/body/body_weight_format.dart`; `BodyViewModel` und `HealthReviewViewModel` erhalten die Gewichtseinheit (Verdrahtung in `mobile_auth_controller.dart`). Keine Änderung an Core-Bausteinen, Server, Sync oder Daten; der MCP-Server liefert dieselben Werte in kg wie bisher. Löschen eines Check-ins gibt es weder im Datenmodell noch im Sync und bleibt offen.
