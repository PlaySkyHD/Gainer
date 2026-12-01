## Why

Der Bedarfsrechner `kcal-calc-v1`, die Aktivitätsvorschläge und die gespeicherte Herleitung gibt es, aber keine Oberfläche dafür (#416, Teil von #410). Nutzer sollen ihr Kalorienziel passend zum Körperziel berechnen, prüfen, anpassen und als Zielphase übernehmen können, und die Herleitung später nachlesen.

## What Changes

- Neues Rechner-Sheet am Körperziel: eine scrollbare Seite mit Profil, Aktivität (Genau/Schnell), Ziel, Ergebnis und Übernahme.
- Einstiege: Angebot „Kalorienziel berechnen?“ nach dem Sichern eines Körperziels, Zeile „Kalorienziel berechnen“ auf der Körperziel-Karte, Zeile „Aus Körperziel neu berechnen“ im Ziel-Editor unter Essen.
- Übernahme als berechnete Zielphase über den gemeinsamen Baustein der Herleitung, mit Anpassung durch den Nutzer.
- Zielkarte zeigt „Berechnet · Körperziel …“, Antippen öffnet das Herleitungs-Sheet nur lesend.
- Eingaben der aktuellen berechneten Zielphase werden beim nächsten Öffnen wiederhergestellt; dafür liest der Baustein die gespeicherte Herleitung (`EnergyDerivationRecord.fromJson`).

## Capabilities

### Modified Capabilities

- `body-tracking`: Angebot und Zeile „Kalorienziel berechnen“ am Körperziel.
- `nutrition-targets`: Oberfläche des Bedarfsrechners, Übernahme, Anzeige der Herleitung und gespeicherte Eingaben.

## Impact

Nur die App (`lib/ui/features/nutrition`, `lib/ui/features/body`, Baustein `energy_derivation_record.dart`, Verdrahtung in `mobile_auth_controller.dart`). Kein Backend, keine Migration, kein neues Sync-Protokoll. MCP liefert Herleitung, Vorschau und Übernahme schon seit #417.
