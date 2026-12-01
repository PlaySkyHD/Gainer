## MODIFIED Requirements

### Requirement: Protokoll 7 führt Trainingstypen zusammen

Ab Protokoll 7 SHALL die App fremde Änderungen an Trainingsplänen, dem Rhythmus, Trainings und eigenen Übungen zusammenführen: Planeinträge und Übungen eines Trainings je ID. Die Sätze einer Übung, die Mobilitätseinträge eines Trainings sowie Slots, Verschiebungen und Ausnahmen des Rhythmus MUST je als ein Wert gelten. Archiviert die fremde Seite einen Plan oder eine Übung mit wartenden eigenen Änderungen, MUST es ein Konflikt sein. Apps mit Protokoll 5 und 6 MUST weiter synchronisieren.

#### Scenario: Plan von beiden Seiten geändert
- **GIVEN** das Telefon hat den Plan „Push“ (Version 3) offline in „Push A“ umbenannt, und der Assistent hat danach die Arbeitssätze eines Eintrags geändert und einen Eintrag angehängt (Version 4)
- **WHEN** das Telefon synchronisiert
- **THEN** heißt der Plan auf dem Server und in der App „Push A“, enthält die geänderten Sätze und den neuen Eintrag, und es bleibt kein Konflikt

#### Scenario: Sätze derselben Übung
- **GIVEN** das Telefon hat in einem beendeten Training die Wiederholungen eines Satzes korrigiert, der Assistent das Gewicht eines anderen Satzes derselben Übung
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Training in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Plan fremd archiviert
- **GIVEN** das Telefon hat den Plan „Push“ offline umbenannt und der Assistent ihn archiviert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Plan in der Konfliktliste, statt die Umbenennung still zu verwerfen

#### Scenario: Plan auf beiden Seiten archiviert
- **GIVEN** das Telefon hat den Plan „Push“ offline archiviert und der Assistent ihn ebenfalls
- **WHEN** das Telefon synchronisiert
- **THEN** ist der Plan archiviert, es bleibt kein Konflikt und die App sendet nichts mehr

#### Scenario: Gleiche Slots, neuer Startslot
- **GIVEN** das Telefon hat offline ein Training übersprungen, und der Assistent hat den Rhythmus mit denselben Slots, aber einem anderen Startslot neu gespeichert
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste

#### Scenario: Rhythmus ersetzt, Training verlegt
- **GIVEN** das Telefon hat den Rhythmus offline durch einen neuen Zyklus ersetzt, und der Assistent hat danach ein Training des alten Rhythmus verlegt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Rhythmus in der Konfliktliste, statt die Verlegung auf den neuen Zyklus zu übertragen

#### Scenario: App mit Protokoll 6
- **GIVEN** der Server kennt Protokoll 7
- **WHEN** eine App mit Protokoll 6 sich registriert, zieht und sendet
- **THEN** nimmt der Server sie wie bisher an

#### Scenario: Mobilitätseinträge von beiden Seiten geändert
- **GIVEN** das Telefon hat in einem beendeten Training die Dauer eines Mobilitätseintrags geändert, und ein zweites Gerät hat dort einen weiteren Mobilitätseintrag angehängt
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint das Training in der Konfliktliste mit lokalem und Serverstand
