## MODIFIED Requirements

### Requirement: Erfüllung

Ein geplantes Training MUST als erledigt gelten, wenn am selben lokalen Tag ein beendetes, nicht gelöschtes Training aus genau diesem Plan gestartet wurde. Gelöschte Trainings MUST NOT zählen. Cardio-Einheiten erfüllen keinen Plan mit Übungen; für Pläne nur aus Cardio gilt „Cardio-Plan ohne Krafttraining erledigen“.

#### Scenario: Training gelöscht
- **GIVEN** gestern war Pull geplant und ein Pull-Training wurde beendet
- **WHEN** der Nutzer dieses Training löscht
- **THEN** gilt Pull gestern als verpasst

### Requirement: Maßgebliche Trainings der Reihenfolge

Für „als Nächstes dran“ MUST nur ein beendetes, nicht gelöschtes Krafttraining oder ein erledigter Cardio-Plan aus der Liste zählen, auch vor dem Gültig-ab-Datum oder beliebig lange zurück. Trainings ohne Plan oder aus anderen Plänen MUST NOT zählen. Archivierte Pläne MUST übersprungen werden; ohne aktiven Plan ist nichts dran.

#### Scenario: Plan archiviert
- **GIVEN** die Reihenfolge A, B, C, B ist archiviert
- **WHEN** der Nutzer A beendet
- **THEN** ist C als Nächstes dran

#### Scenario: Freies Training
- **GIVEN** die Reihenfolge A, B, C und zuletzt wurde A beendet
- **WHEN** der Nutzer ein Training ohne Plan beendet
- **THEN** bleibt B als Nächstes dran

## ADDED Requirements

### Requirement: Cardio-Plan ohne Krafttraining erledigen

Ein Plan ohne Übungen MUST als erledigt gelten, sobald an einem lokalen Tag jeder seiner Cardio-Blöcke eine daraus gestartete Einheit hat. Die Einheit, die das erreicht, MUST den Plan dauerhaft tragen; spätere Planänderungen ändern das nicht, ihr Löschen nimmt es zurück. Einheiten ohne Start aus dem Plan MUST NOT zählen. Tagesart und Wochenziel MUST unverändert bleiben.

#### Scenario: Geplanter Cardio-Tag
- **GIVEN** heute ist „Cardio“ mit nur einem Block „Laufen · 30 min“ geplant
- **WHEN** der Nutzer den Block aus dem Plan startet und beendet
- **THEN** zeigt die Karte „Heute erledigt: Cardio“, ohne dass ein Krafttraining entsteht

#### Scenario: Zwei Blöcke
- **GIVEN** ein Cardio-Plan mit zwei Blöcken
- **WHEN** nur eine Einheit daraus beendet ist
- **THEN** ist der Plan noch offen

#### Scenario: Plan mit Übungen
- **GIVEN** heute ist „Push“ mit Übungen und einem Cardio-Block geplant
- **WHEN** der Nutzer nur den Cardio-Block aus dem Plan startet und beendet
- **THEN** bleibt „Push“ offen

#### Scenario: Reihenfolge
- **GIVEN** die Reihenfolge „Push“, „Cardio“, „Pull“, und „Cardio“ ist dran
- **WHEN** der Nutzer alle Blöcke von „Cardio“ aus dem Plan erledigt
- **THEN** ist „Pull“ als Nächstes dran
