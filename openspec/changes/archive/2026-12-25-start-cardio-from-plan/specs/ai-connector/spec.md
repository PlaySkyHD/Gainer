## MODIFIED Requirements

### Requirement: Cardio-Blöcke über MCP

`get_training_plan` und `list_training_plans` SHALL je Plan die Cardio-Blöcke in ihrer Reihenfolge mit ID, Lage, Art, Sportart samt deutschem Namen, Zieldauer, Ziel und Intensitätshinweis liefern. `save_training_plan` SHALL `cardioBlocks` annehmen: Eine Liste MUST alle Blöcke ersetzen, eine bekannte `cardioBlockId` behält den Block und ausgelassene Felder seine Werte; ohne Argument MUST die Blöcke unverändert bleiben. Die Bestätigungsfrage nennt geänderte Blöcke.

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

`get_workout` SHALL die Cardio-Blöcke eines Trainings mit Ziel, „erledigt“, Grund (`manual` oder `cardioSession`) und ID der erledigenden Einheit liefern, nach derselben Regel wie die App. Abhaken und Zurücknehmen gehen über `update_workout` und beim Eintragen über `log_workout` (Anforderung „Cardio-Blöcke über MCP abhaken“).

#### Scenario: Erledigt im Training
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und am selben Tag eine Crosstrainer-Einheit von Nutzer A, Nutzer B hat am selben Tag eine Rad-Einheit
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** ist der Block erledigt mit Grund `cardioSession`

#### Scenario: Block per MCP abhaken
- **GIVEN** ein beendetes Training von Nutzer A mit einem offenen Rudergerät-Block ohne Rudergerät-Einheit am Tag
- **WHEN** die verbundene App `update_workout` mit `cardioBlocks` `[{ cardioBlockId, completed: true }]` aufruft und der Nutzer bestätigt
- **THEN** liefert `get_workout` den Block erledigt mit Grund `manual`

## ADDED Requirements

### Requirement: Ziel von Cardio-Blöcken über MCP

`save_training_plan` SHALL je Cardio-Block ein Ziel annehmen (keins, Zone, Bereich oder Vorlage); ausgelassen MUST es beim bekannten Block bleiben. Eine unbekannte oder fremde Vorlage und ein ungültiges Ziel MUST ein Tool-Fehler sein. Die Bestätigungsfrage MUST ein geändertes Ziel nennen.

#### Scenario: Ziel setzen
- **GIVEN** Nutzer A hat den Plan „Push“ mit einem Crosstrainer-Block, Nutzer B eine eigene Vorlage
- **WHEN** die verbundene App von Nutzer A für den Block Zone 2 setzt und der Nutzer bestätigt
- **THEN** liefert `get_training_plan` das Ziel „Zone 2“
- **AND** mit der Vorlage von Nutzer B meldet das Tool einen Fehler und ändert nichts

### Requirement: Blockbezug und Cardio-Pläne über MCP

`get_cardio_session` und `list_cardio_sessions` SHALL den Cardio-Block, aus dem eine Einheit gestartet wurde, und den dadurch erledigten Plan liefern. `get_training_schedule` und `get_training_today` SHALL bei einem erledigten Cardio-Plan die erledigenden Cardio-Einheiten nennen, getrennt von Trainings.

#### Scenario: Erledigter Cardio-Plan
- **GIVEN** Nutzer A hat heute den geplanten Cardio-Plan aus dem Plan erledigt, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** ist der Plan erledigt mit der Einheit von Nutzer A, ohne Trainings-ID und ohne Daten von Nutzer B
