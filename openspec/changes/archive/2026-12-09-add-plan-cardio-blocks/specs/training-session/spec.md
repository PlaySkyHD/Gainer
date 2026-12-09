## ADDED Requirements

### Requirement: Cardio-Blöcke im Training

Ein Training mit Cardio-Blöcken SHALL die Blöcke mit Lage „vorher“ in der Karte „Cardio vorher“ über den Übungen und die mit Lage „danach“ in der Karte „Cardio danach“ unter den Übungen zeigen, jeweils mit Sportart, Zieldauer, Art und Intensitätshinweis. Jede Zeile SHALL einen Haken haben, mit dem der Nutzer den Block von Hand als erledigt markiert oder die Markierung zurücknimmt. Ohne Blöcke entfallen die Karten. Ein Training MUST höchstens 10 Blöcke mit denselben Grenzen wie im Plan haben.

#### Scenario: Block abhaken
- **GIVEN** ein laufendes Training aus „Push“ mit „Crosstrainer · 5 min“ vorher
- **WHEN** der Nutzer den Haken der Zeile tippt
- **THEN** ist der Block erledigt, das Training gespeichert, und ein zweiter Tipp nimmt das zurück

#### Scenario: Textgröße 2
- **GIVEN** Textgröße 2 und ein Block mit Intensitätshinweis
- **WHEN** die Karte „Cardio vorher“ angezeigt wird
- **THEN** läuft keine Zeile über

### Requirement: Cardio-Block automatisch erledigt

Ein Cardio-Block eines Trainings MUST als erledigt gelten, wenn an dem lokalen Tag, an dem das Training begann, eine Cardio-Einheit derselben Sportart beginnt, gleich ob in Gainer aufgezeichnet oder aus Apple Health übernommen. Das wird nicht gespeichert; ohne die Einheit ist der Block wieder offen, sofern er nicht von Hand abgehakt ist. App und Server MUST gleich entscheiden (gemeinsame Fixture).

#### Scenario: Einheit aus Apple Health
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“, und Apple Health liefert heute ein Crosstrainer-Workout
- **WHEN** der Nutzer den Trainingsscreen öffnet
- **THEN** ist der Block erledigt, die Zeile nennt „Cardio-Einheit erfasst“, und ihr Haken lässt sich nicht öffnen

#### Scenario: Andere Sportart oder anderer Tag
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“
- **WHEN** heute nur eine Einheit auf dem Rad-Ergometer und gestern eine auf dem Crosstrainer existiert
- **THEN** ist der Block offen
