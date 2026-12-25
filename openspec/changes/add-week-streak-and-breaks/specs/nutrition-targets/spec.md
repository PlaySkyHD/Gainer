## MODIFIED Requirements

### Requirement: Tagesart automatisch bestimmen

Die App MUST für jeden lokalen Tag automatisch bestimmen, ob er Trainingstag oder Ruhetag ist:

1. Ein nicht gelöschtes Krafttraining wurde an dem Tag gestartet und beendet: **Trainingstag**.
2. Laut Rhythmus steht ein Training an, das weder verschoben noch übersprungen ist noch in einer Pause entfällt, auch erledigt, verpasst oder hierher verschoben: **Trainingstag**.
3. Sonst, auch ohne Rhythmus: **Ruhetag**.

Cardio MUST NOT die Tagesart beeinflussen.

#### Scenario: Geplantes Training
- **GIVEN** der Rhythmus sieht heute Push vor und es wurde noch nicht trainiert
- **WHEN** die App die Tagesart von heute bestimmt
- **THEN** ist heute ein Trainingstag

#### Scenario: Training an einem Ruhetag
- **GIVEN** laut Rhythmus ist heute Ruhetag
- **WHEN** der Nutzer heute ein Training aus „Beine“ beendet
- **THEN** ist heute ein Trainingstag

#### Scenario: Training verschoben
- **GIVEN** feste Tage mit Mo Push und Di Pull, und Push wurde von Montag auf Dienstag verschoben
- **WHEN** die App Montag und Dienstag bestimmt
- **THEN** ist Montag ein Ruhetag und Dienstag ein Trainingstag

#### Scenario: Verpasstes Training
- **GIVEN** gestern war Pull geplant und es wurde nichts trainiert
- **WHEN** die App die Tagesart von gestern bestimmt
- **THEN** ist gestern ein Trainingstag

#### Scenario: Ohne Rhythmus
- **GIVEN** der Nutzer hat keinen Rhythmus
- **WHEN** die App einen Tag ohne beendetes Krafttraining bestimmt
- **THEN** ist der Tag ein Ruhetag

#### Scenario: Gelöschtes Training
- **GIVEN** laut Rhythmus war gestern Ruhetag und ein dort beendetes Training wurde gelöscht
- **WHEN** die App die Tagesart von gestern bestimmt
- **THEN** ist gestern ein Ruhetag

#### Scenario: Pause
- **GIVEN** heute ist Push geplant, und eine Pause schließt heute ein
- **WHEN** die App die Tagesart von heute ohne beendetes Krafttraining bestimmt
- **THEN** ist heute ein Ruhetag, die Zielwerte bleiben unverändert, und eine selbst gewählte Tagesart hat weiter Vorrang
