## ADDED Requirements

### Requirement: Pausenvorgaben als Sync-Ressource

`TrainingRestSettings` SHALL je Konto eine Ressource unter fester ID mit `warmupRestSeconds` und `normalRestSeconds` (je 5–1800) sein. Ohne Ressource gelten 120 und 180 in Version 0, und Lesen MUST nichts speichern. `saveTrainingRestSettings` MUST mindestens ein Feld nennen, nur genannte Felder ändern und `null`, unbekannte Felder oder ungültige Werte mit `invalid_payload` ablehnen; jede angewandte Mutation erhält eine neue Version.

#### Scenario: Erste Änderung offline
- **GIVEN** Gerät A hat nie Pausenvorgaben gespeichert und ändert offline nur Aufwärmen auf 90
- **WHEN** Gerät A wieder online synchronisiert und Gerät B danach abruft
- **THEN** speichert der Server 90 und 180 in Version 1, Gerät B zeigt beide Werte, und eine Wiederholung derselben Mutation erzeugt keine weitere Version

#### Scenario: Ungültige Werte
- **WHEN** eine Mutation Aufwärmen 4, Normal 1801, `null` oder ein unbekanntes Feld sendet
- **THEN** lehnt der Server sie mit `invalid_payload` ab, und 5 sowie 1800 werden angenommen

#### Scenario: Wert bereits gleich
- **GIVEN** auf dem Telefon wartet Normal 180, und der Server hat bereits 180 in Version 2
- **WHEN** der Server die Mutation auf Basis 2 anwendet
- **THEN** quittiert er sie mit Version 3, und der Eintrag verschwindet beim nächsten Pull aus der Outbox

### Requirement: Pausenvorgaben in Protokoll 12

`TrainingRestSettings` MUST Protokoll 12 verlangen. Pull, Registrierung und Push einer App mit älterem Protokoll für ein Konto mit Pausenvorgaben MUST mit `upgrade_required` enden, ohne dass die App die Ressource erhält oder offene Änderungen verliert.

#### Scenario: App mit Protokoll 11 nach Pausenvorgaben
- **GIVEN** ein Gerät des Kontos mit Protokoll 12 hat Pausenvorgaben gespeichert
- **WHEN** eine App mit Protokoll 11 desselben Kontos abruft oder sich registriert
- **THEN** antworten Pull und Registrierung mit `upgrade_required`, und eine App mit Protokoll 12 erhält die Vorgaben

### Requirement: Pausenvorgaben zusammenführen

Für Pausenvorgaben MUST die App fremde Änderungen je Feld zusammenführen: eigene Seite sind nur die Felder ihrer wartenden Änderungen, und die zusammengeführte Änderung nennt genau diese. Hat das Gerät die Ressource nie gezogen, gilt 120/180 in Version 0 als Basis. Verschiedene Werte desselben Felds MUST als Konflikt in der Konfliktliste erscheinen.

#### Scenario: Verschiedene Felder
- **GIVEN** das Telefon hat offline Aufwärmen auf 90 geändert und der Assistent danach Normal auf 240 gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** stehen 90 und 240 auf dem Server, und die gesendete Änderung nennt nur Aufwärmen

#### Scenario: Dasselbe Feld verschieden
- **GIVEN** das Telefon hat offline Normal auf 200 und der Assistent Normal auf 240 gesetzt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheinen die Pausenvorgaben in der Konfliktliste, und nach der Auflösung sendet die App eine Änderung auf der aktuellen Basis
