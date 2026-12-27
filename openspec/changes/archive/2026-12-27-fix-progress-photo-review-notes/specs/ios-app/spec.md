# Delta: ios-app

## ADDED Requirements

### Requirement: Datenschutzseite grenzt Serverdaten ab

Die Angaben der Datenschutzseite zu Hosting-Anbieter und Backup-Speicher SHALL sich nur auf die Daten auf dem Gainer-Server beziehen. Sie MUST NOT sagen, dass dort alle gespeicherten Daten liegen, denn Fortschrittsfotos liegen nur auf dem iPhone.

#### Scenario: Empfänger lesen
- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt „Empfänger und Drittländer“ bei Hosting und Backups die Daten auf dem Gainer-Server, und die Seite enthält weder „alle gespeicherten Daten“ noch „aller gespeicherten Daten“

## MODIFIED Requirements

### Requirement: Datenschutzseite nennt Fortschrittsfotos

Die Datenschutzseite SHALL sagen, dass Fortschrittsfotos freiwillig sind, nur auf dem iPhone und im eigenen iPhone-Backup liegen, nicht an Gainer oder Dritte gehen, nicht im Datenexport stehen und sich in der App löschen lassen. Sie MUST Apple als Anbieter eines iCloud-Backups und die Grenzen der Löschung mit dem Konto nennen, auch bei einem gesperrten Konto.

#### Scenario: Abschnitt lesen
- **GIVEN** ein Nutzer öffnet `/datenschutz`
- **WHEN** er „Fortschrittsfotos“ liest
- **THEN** erfährt er Speicherort, Backup und wie er die Fotos löscht

#### Scenario: Gesperrtes Konto
- **GIVEN** ein Nutzer will seine Einwilligung widerrufen
- **WHEN** er „Fortschrittsfotos“ liest
- **THEN** erfährt er, dass die Fotos bei einem gesperrten Konto auf dem iPhone bleiben, wann die App sie entfernt und wie er sie früher entfernt
