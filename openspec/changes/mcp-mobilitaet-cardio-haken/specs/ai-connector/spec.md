## MODIFIED Requirements

### Requirement: Cardio-Blöcke in get_workout

`get_workout` SHALL die Cardio-Blöcke eines Trainings mit „erledigt“ und Grund (`manual` oder `cardioSession`) liefern, nach derselben Regel wie die App. Abhaken und Zurücknehmen gehen über `update_workout` und beim Eintragen über `log_workout` (Anforderung „Cardio-Blöcke über MCP abhaken“).

#### Scenario: Erledigt im Training
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und am selben Tag eine Crosstrainer-Einheit von Nutzer A, Nutzer B hat am selben Tag eine Rad-Einheit
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** ist der Block erledigt mit Grund `cardioSession`

#### Scenario: Block per MCP abhaken
- **GIVEN** ein beendetes Training von Nutzer A mit einem offenen Rudergerät-Block ohne Rudergerät-Einheit am Tag
- **WHEN** die verbundene App `update_workout` mit `cardioBlocks` `[{ cardioBlockId, completed: true }]` aufruft und der Nutzer bestätigt
- **THEN** liefert `get_workout` den Block erledigt mit Grund `manual`

## ADDED Requirements

### Requirement: Dehnen & Mobilität über MCP schreiben

`log_workout` und `update_workout` SHALL mit dem Argument `mobilityEntries` den Block „Dehnen & Mobilität“ eines beendeten Trainings nach den Regeln der App schreiben: höchstens 50 Einträge aus dem Mobilitätskatalog in Reihenfolge, Dauer 5 bis 1800 s, „je Seite“ aus dem Katalog. Bei `update_workout` MUST eine Liste alle Einträge ersetzen, eine leere Liste sie entfernen und ein fehlendes Argument sie behalten; ein Eintrag mit `mobilityEntryId` behält seine ID.

#### Scenario: Eintragen
- **GIVEN** im Mobilitätskatalog eine Dehnung mit „je Seite“ und eine Mobilitätsübung ohne
- **WHEN** die verbundene App von Nutzer A `log_workout` mit `mobilityEntries` erst 60 s für die Dehnung, dann 30 s für die Mobilitätsübung aufruft
- **THEN** zeigt das Ergebnis wie `get_workout` beide Einträge in dieser Reihenfolge mit Name, Dauer und „je Seite“ bei der Dehnung sowie die Gesamtdauer 150 s
- **AND** die Trainings von Nutzer B bleiben unverändert

#### Scenario: Ersetzen und leeren
- **GIVEN** ein beendetes Training von Nutzer A mit zwei Mobilitätseinträgen
- **WHEN** die verbundene App `update_workout` nur mit einem neuen Titel aufruft und der Nutzer bestätigt
- **THEN** behält das Training beide Einträge mit ihren IDs
- **AND** mit `mobilityEntries` `[]` nennt die Bestätigungsfrage die entfernten Einträge, und nach Bestätigung hat das Training keine Mobilitätseinträge mehr

#### Scenario: Unbekannte Katalog-ID oder zu viele Einträge
- **GIVEN** ein beendetes Training von Nutzer A
- **WHEN** die verbundene App `update_workout` mit einer Katalog-ID aufruft, die es im Mobilitätskatalog nicht gibt, oder mit 51 Einträgen
- **THEN** meldet das Tool einen Fehler, der die unbekannte ID beziehungsweise die Grenze von 50 nennt, und ändert nichts

### Requirement: Cardio-Blöcke über MCP abhaken

`log_workout` mit Plan SHALL dessen Cardio-Blöcke mit neuen IDs übernehmen wie ein in der App aus dem Plan gestartetes Training und die in `completedCardioBlockIds` genannten Plan-Blöcke abhaken. `update_workout` SHALL mit `cardioBlocks` den Haken genannter Blöcke von Hand setzen oder zurücknehmen; andere bleiben. Ein durch eine Cardio-Einheit erledigter Block MUST erledigt bleiben. Blöcke anlegen oder entfernen geht nur über den Plan.

#### Scenario: Mit Plan eintragen und abhaken
- **GIVEN** Nutzer A hat den Plan „Push“ mit dem Block „Crosstrainer · 5 min vorher“ und am Tag keine Crosstrainer-Einheit
- **WHEN** die verbundene App `log_workout` mit „Push“ und der Block-ID aus `get_training_plan` in `completedCardioBlockIds` aufruft
- **THEN** hat das Training den Block mit neuer ID, erledigt mit Grund `manual`
- **AND** ohne `completedCardioBlockIds` ist der Block offen, mit einer Crosstrainer-Einheit von Nutzer A am Tag erledigt mit Grund `cardioSession`

#### Scenario: Haken zurücknehmen
- **GIVEN** ein beendetes Training von Nutzer A mit einem von Hand abgehakten Block
- **WHEN** die verbundene App `update_workout` mit `cardioBlocks` `[{ cardioBlockId, completed: false }]` aufruft
- **THEN** nennt die Bestätigungsfrage Sportart und Zieldauer des Blocks, und nach Bestätigung ist der Block offen

#### Scenario: Durch eine Cardio-Einheit erledigt
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und eine Crosstrainer-Einheit von Nutzer A am selben Tag
- **WHEN** die verbundene App `update_workout` mit `completed: false` für diesen Block aufruft
- **THEN** meldet das Tool, dass der Block durch die Cardio-Einheit vom Tag des Trainings erledigt ist, und ändert nichts

#### Scenario: Ungültige Block-IDs und fremde Trainings
- **GIVEN** Nutzer A mit einem Training und dem Plan „Push“, Nutzer B mit einem Training mit Cardio-Block
- **WHEN** die verbundene App von Nutzer A `update_workout` mit einer Block-ID aufruft, die das Training nicht hat, `log_workout` mit `completedCardioBlockIds` ohne Plan oder mit einer ID, die nicht zu „Push“ gehört, oder `update_workout` für das Training von Nutzer B
- **THEN** meldet das Tool jeweils einen Fehler und ändert nichts, und das Training von Nutzer B bleibt unverändert
