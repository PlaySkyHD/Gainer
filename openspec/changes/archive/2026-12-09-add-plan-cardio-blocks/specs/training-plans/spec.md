## ADDED Requirements

### Requirement: Cardio-Blöcke im Plan

Ein Plan SHALL getrennt von den Planeinträgen höchstens 10 Cardio-Blöcke in einer Reihenfolge enthalten können. Ein Block MUST ID, Lage (vor oder nach dem Kraftteil), Art (Aufwärmen, Cool-down, eigenständig), eine bekannte Cardio-Sportart, eine Zieldauer von 1 bis 180 Minuten und optional einen Intensitätshinweis mit höchstens 200 Zeichen haben. Pläne ohne Blöcke MUST unverändert bleiben; ihre Notizen werden nicht umgewandelt.

#### Scenario: Ungültiger Block
- **WHEN** ein Plan mit einem Block von 0 Minuten oder einer unbekannten Sportart gespeichert wird
- **THEN** lehnt der Server ihn mit einem Feldfehler ab und behält den vorherigen Stand

#### Scenario: Bestehender Plan
- **GIVEN** ein Plan von vor dieser Änderung mit Cardio als Freitext in der Notiz
- **WHEN** der Nutzer ihn öffnet oder daraus startet
- **THEN** hat er keine Cardio-Blöcke, und Notiz und Einträge sind unverändert

### Requirement: Cardio im Planeditor

Der Planeditor SHALL die Cardio-Blöcke im Abschnitt „Cardio“ unter den Übungen zeigen, über ein Sheet anlegen und bearbeiten und per Wischen löschen.

#### Scenario: Aufwärmen und Cool-down anlegen
- **GIVEN** ein Plan „Push“ im Editor
- **WHEN** der Nutzer „Cardio hinzufügen“ wählt und „Vorher“, „Aufwärmen“, „Crosstrainer“, 5 min und „locker, leichtes Anschwitzen“ speichert, danach einen Block „Danach“, „Cool-down“, „Rad-Ergometer“, 10 min
- **THEN** zeigt der Abschnitt „Cardio“ „Crosstrainer · 5 min“ und „Rad-Ergometer · 10 min“, und nach dem Speichern enthält der Plan beide Blöcke in dieser Reihenfolge

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Block mit langem Intensitätshinweis
- **WHEN** der Abschnitt „Cardio“ oder das Block-Sheet angezeigt wird
- **THEN** läuft nichts über

### Requirement: Cardio-Blöcke synchronisieren

Die App SHALL die Cardio-Blöcke eines Plans und eines Trainings im Feld `cardioBlocks` senden und empfangen. Fehlt das Feld oder ist es `null`, MUST der Server die gespeicherten Blöcke unverändert lassen (ältere Apps, Workout-Schreib-Tools); eine leere Liste MUST alle Blöcke löschen, eine Liste MUST sie ersetzen, Löschen vor Einfügen in einer Transaktion. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Plan mit zwei Cardio-Blöcken auf dem Server
- **WHEN** eine ältere App den Plannamen ändert und `cardioBlocks` nicht sendet
- **THEN** bleiben beide Blöcke erhalten, und der neue Stand enthält sie

#### Scenario: Leere Liste
- **GIVEN** ein Plan mit zwei Cardio-Blöcken
- **WHEN** die App ihn mit leerer Liste `cardioBlocks` speichert
- **THEN** hat der Plan keine Cardio-Blöcke mehr

#### Scenario: Blöcke umordnen
- **GIVEN** ein Plan mit Blöcken A und B
- **WHEN** die App dieselben Blöcke mit gleichen IDs in der Reihenfolge B, A speichert
- **THEN** speichert der Server die neue Reihenfolge ohne Konflikt

### Requirement: Cardio-Blöcke beim Start, Duplizieren und Speichern als Plan

Beim Start aus einem Plan MUST das Training jeden Cardio-Block mit neuer ID, gleichen Werten und nicht abgehakt übernehmen. Duplizieren eines Plans MUST die Blöcke mit neuen IDs kopieren. „Als Plan speichern“ SHALL die Blöcke des Trainings ohne Erledigt-Merker übernehmen. „Training wiederholen“ übernimmt keine Blöcke.

#### Scenario: Plan mit Cardio starten
- **GIVEN** der Plan „Push“ mit „Crosstrainer · 5 min“ vorher und „Rad-Ergometer · 10 min“ danach
- **WHEN** der Nutzer „Push“ startet
- **THEN** zeigt das Training beide Blöcke offen, und eine spätere Änderung des Plans ändert sie nicht

#### Scenario: Plan duplizieren
- **GIVEN** der Plan „Push“ mit einem Cardio-Block
- **WHEN** der Nutzer ihn dupliziert
- **THEN** hat „Push Kopie“ denselben Block mit einer anderen ID
