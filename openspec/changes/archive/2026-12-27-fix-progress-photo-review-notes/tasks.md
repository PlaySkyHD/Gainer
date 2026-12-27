# Tasks

## 1. Fortschrittsfotos

- [x] 1.1 VoiceOver nennt „nicht lesbar“ an der Kachel. Prüfung: `progress_photos_ui_test.dart`, „VoiceOver nennt „Nicht lesbar“ an der Kachel und im Vergleich“, ohne Änderung rot.
- [x] 1.2 `deleteAll` macht nach Fehlern weiter. Prüfung: `progress_photo_store_test.dart` mit jeder Teilmenge nicht entfernbarer Dateien, ohne Änderung rot.
- [x] 1.3 Hinzufügen für einen künftigen Tag wählt heute. Prüfung: „die leere Kachel eines künftigen Tages nimmt heute“ und „geht die Uhr während der Auswahl zurück“, ohne Änderung rot.
- [x] 1.4 Vergleich mit Fehlermeldung und „Erneut laden“. Prüfung: „nennt ein gescheitertes Neuladen und lädt erneut“, ohne Änderung rot.

## 2. Ernährung

- [x] 2.1 Aufnahme beim Schließen von Sheet und Formular aufgeben. Prüfung: `nutrition_capture_abandoned_test.dart`, ohne Änderung rot; alle Tests unter `test/ui/nutrition` grün.

## 3. Datenschutzseite

- [x] 3.1 Gesperrtes Konto und Serverdaten in `deploy/Caddyfile`. Prüfung: `caddy validate`; `git grep` findet „alle gespeicherten Daten“ und „aller gespeicherten Daten“ dort nicht mehr.

## 4. Abschluss

- [x] 4.1 `flutter analyze` und `tools/openspec/openspec.sh validate fix-progress-photo-review-notes --strict` ohne Befund.
