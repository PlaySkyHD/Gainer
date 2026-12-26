## ADDED Requirements

### Requirement: Datenschutzseite nennt Fortschrittsfotos

Die Datenschutzseite SHALL sagen, dass Fortschrittsfotos freiwillig sind, nur auf dem iPhone und im eigenen iPhone-Backup liegen, nicht an Gainer oder Dritte gehen, nicht im Datenexport stehen und sich in der App löschen lassen. Sie MUST Apple als Anbieter eines iCloud-Backups und die Grenzen der Löschung mit dem Konto nennen.

#### Scenario: Abschnitt lesen
- **GIVEN** ein Nutzer öffnet `/datenschutz`
- **WHEN** er „Fortschrittsfotos“ liest
- **THEN** erfährt er Speicherort, Backup und wie er die Fotos löscht

### Requirement: Kamera-Hinweis nennt Fortschrittsfotos

Der Systemtext zur Kamera-Freigabe SHALL Barcode, Lebensmittelfoto und Fortschrittsfoto nennen.

#### Scenario: Erste Aufnahme
- **GIVEN** die Kamera ist noch nicht freigegeben
- **WHEN** der Nutzer „Foto aufnehmen“ wählt
- **THEN** nennt die Systemfrage Fortschrittsfotos als Zweck
