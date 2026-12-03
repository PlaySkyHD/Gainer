## ADDED Requirements

### Requirement: Tagesart in der Reihenfolge

Im Rhythmus-Modus Reihenfolge plant der Rhythmus keinen Tag. Die automatische Tagesart MUST deshalb nur dann Trainingstag sein, wenn an dem Tag ein nicht gelöschtes Krafttraining gestartet und beendet wurde; ein laufendes Training zählt nicht. Eine vom Nutzer festgelegte Tagesart MUST Vorrang behalten. App, API und Assistent MUST dieselbe Tagesart und dasselbe Ziel liefern.

#### Scenario: Tag ohne Training
- **GIVEN** die Reihenfolge A, B, C mit B als Nächstes und ein Ziel mit Ruhetag-Ziel
- **WHEN** die App die Tagesart eines Tages ohne beendetes Krafttraining bestimmt
- **THEN** ist der Tag ein Ruhetag mit dem Ruhetag-Ziel

#### Scenario: Tag mit Training
- **GIVEN** die Reihenfolge A, B, C
- **WHEN** der Nutzer heute ein Training aus B beendet
- **THEN** ist heute ein Trainingstag

#### Scenario: Festgelegter Trainingstag
- **GIVEN** die Reihenfolge A, B, C und der Nutzer hat heute als Trainingstag festgelegt, aber noch nicht trainiert
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** gilt das Trainingstag-Ziel
