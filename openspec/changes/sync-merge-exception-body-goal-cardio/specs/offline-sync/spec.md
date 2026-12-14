## ADDED Requirements

### Requirement: Ausnahmen vom Zusammenführen fremder Änderungen

Abweichend von „Fremde Änderungen zusammenführen“ MUST die App Körperziele und Cardio-Einheiten nicht zusammenführen: Trifft eine fremde Änderung auf eine wartende lokale Änderung derselben Ressource, bleibt sie ein sichtbarer Konflikt mit lokalem und Serverstand.

#### Scenario: Cardio-Einheit von beiden Seiten
- **GIVEN** das Telefon hat die Notiz einer Cardio-Einheit offline geändert, und der Assistent hat danach mit `update_cardio_session` die Distanz geändert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint die Einheit in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Körperziel von beiden Seiten
- **GIVEN** das Telefon hat offline ein neues Körperziel gesetzt, und der Assistent hat danach mit `set_body_goal` ein anderes aktiviert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Körperziel in der Konfliktliste mit lokalem und Serverstand
