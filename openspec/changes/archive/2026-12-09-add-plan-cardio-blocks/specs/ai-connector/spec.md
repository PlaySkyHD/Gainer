## ADDED Requirements

### Requirement: Cardio-Blöcke über MCP

`get_training_plan` und `list_training_plans` SHALL je Plan die Cardio-Blöcke in ihrer Reihenfolge mit ID, Lage, Art, Sportart samt deutschem Namen, Zieldauer und Intensitätshinweis liefern. `save_training_plan` SHALL `cardioBlocks` annehmen: Eine Liste MUST alle Blöcke ersetzen, eine bekannte `cardioBlockId` behält den Block und ausgelassene Felder seine Werte; ohne Argument MUST die Blöcke unverändert bleiben. Die Bestätigungsfrage nennt geänderte Blöcke.

#### Scenario: Cardio setzen und lesen
- **GIVEN** Nutzer A hat den Plan „Push“ ohne Cardio-Blöcke, Nutzer B einen eigenen Plan
- **WHEN** die verbundene App von Nutzer A `save_training_plan` für „Push“ mit `cardioBlocks` „vorher, Aufwärmen, Elliptical, 5 min, locker“ aufruft und der Nutzer bestätigt
- **THEN** liefert `get_training_plan` den Block mit dem Namen „Crosstrainer“
- **AND** `get_training_plan` mit der Plan-ID von Nutzer B meldet, dass der Plan nicht gefunden wurde

#### Scenario: Plan ohne Cardio-Argument ändern
- **GIVEN** der Plan „Push“ mit einem Cardio-Block
- **WHEN** die verbundene App `save_training_plan` nur mit einem neuen Namen aufruft
- **THEN** behält der Plan seinen Cardio-Block

### Requirement: Cardio-Blöcke in get_workout

`get_workout` SHALL die Cardio-Blöcke eines Trainings mit „erledigt“ und Grund (`manual` oder `cardioSession`) liefern, nach derselben Regel wie die App. Es gibt kein Tool zum Abhaken.

#### Scenario: Erledigt im Training
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und am selben Tag eine Crosstrainer-Einheit von Nutzer A, Nutzer B hat am selben Tag eine Rad-Einheit
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** ist der Block erledigt mit Grund `cardioSession`
