## ADDED Requirements

### Requirement: Koffein-Schlafhinweis über MCP

`get_caffeine` SHALL in den Hinweisen `exceedsToleranceAtBedtime` liefern: true genau dann, wenn die gerundete Restmenge zur Schlafenszeit über der Toleranz liegt, wie in der App. Die Tool-Beschreibung SHALL die Studienwerte zur Schlafwirkung als Durchschnitt mit Quelle (Gardiner et al. 2023) nennen und persönliche Minutenangaben zum Schlaf untersagen.

#### Scenario: Über der Toleranz nur für den eigenen Tag
- **GIVEN** Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00, Toleranz 30 mg; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool zur Schlafenszeit 38 mg und `exceedsToleranceAtBedtime` true, ohne Werte von Nutzer B

#### Scenario: Gleichstand
- **GIVEN** die gerundete Restmenge zur Schlafenszeit ist gleich der Toleranz
- **WHEN** `get_caffeine` aufgerufen wird
- **THEN** ist `exceedsToleranceAtBedtime` false
