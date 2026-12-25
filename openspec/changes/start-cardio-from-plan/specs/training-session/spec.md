## MODIFIED Requirements

### Requirement: Cardio-Block automatisch erledigt

Eine aus einem Cardio-Block gestartete Einheit MUST genau diesen Block erledigen, auch mit anderer Sportart; aus dem Plan gestartet am selben lokalen Tag dessen Kopie im Training. Jede andere Einheit derselben Sportart am lokalen Tag des Trainings MUST einen Block erledigen: in Start- und Listenreihenfolge den ersten freien ohne Haken von Hand, sonst den ersten mit Haken. Gespeichert wird das nicht; ohne Einheit gilt der Haken. App und Server MUST gleich entscheiden (Fixture).

#### Scenario: Einheit aus Apple Health
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“, und Apple Health liefert heute ein Crosstrainer-Workout
- **WHEN** der Nutzer den Trainingsscreen öffnet
- **THEN** ist der Block erledigt, die Zeile nennt „Cardio-Einheit erfasst“, und ihr Haken lässt sich nicht öffnen

#### Scenario: Andere Sportart oder anderer Tag
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“
- **WHEN** heute nur eine Einheit auf dem Rad-Ergometer und gestern eine auf dem Crosstrainer existiert
- **THEN** ist der Block offen

#### Scenario: Nachgetragene Einheit
- **GIVEN** ein Training von gestern mit „Laufen · 10 min“
- **WHEN** der Assistent für gestern einen Lauf mit `log_cardio_session` nachträgt
- **THEN** zeigt `get_workout` den Block als erledigt durch eine Cardio-Einheit, wie in der App

#### Scenario: Zwei gleiche Blöcke
- **GIVEN** ein Training mit „Crosstrainer · 5 min“ vorher und „Crosstrainer · 10 min“ danach
- **WHEN** der Nutzer den Block „danach“ startet und die Einheit beendet
- **THEN** ist nur der Block „danach“ erledigt

#### Scenario: Eine Einheit aus Apple Health bei zwei gleichen Blöcken
- **GIVEN** dasselbe Training, der Block „vorher“ ist von Hand abgehakt
- **WHEN** Apple Health eine Crosstrainer-Einheit vom selben Tag liefert
- **THEN** erledigt sie den Block „danach“, und „vorher“ bleibt von Hand erledigt

#### Scenario: Erst Cardio aus dem Plan, dann das Training
- **GIVEN** der Nutzer hat heute den Block „vorher“ direkt aus dem Plan „Push“ gestartet und beendet
- **WHEN** er danach „Push“ startet
- **THEN** ist der Block „vorher“ im Training erledigt

## ADDED Requirements

### Requirement: Cardio-Block im Training starten

Ein offener Cardio-Block eines aktiven Trainings SHALL neben dem Haken „Starten“ anbieten; es öffnet das vorausgefüllte Start-Sheet, das Training bleibt aktiv. Läuft die Einheit des Blocks, SHALL die Zeile Dauer und „Öffnen“ zeigen. Durch eine Einheit erledigt SHALL sie deren Dauer und Ø-Puls nennen und die Einheit öffnen. Beendete Trainings MUST NOT „Starten“ zeigen. Bis Textgröße 2,0 MUST nichts überlaufen.

#### Scenario: Block starten und beenden
- **GIVEN** ein aktives Training aus „Push“ mit „Crosstrainer · 5 min“
- **WHEN** der Nutzer „Starten“ tippt, im Start-Sheet startet und die Einheit nach 5:12 beendet
- **THEN** zeigt die App wieder das Training, der Block ist erledigt mit „5:12“, und ein Tipp darauf öffnet die Einheit

#### Scenario: Andere Einheit läuft
- **GIVEN** eine laufende Cardio-Einheit, die nicht aus diesem Block stammt
- **WHEN** der Nutzer am Block „Starten“ tippt
- **THEN** öffnet die App die laufende Einheit statt eine zweite zu starten

### Requirement: Geschätzte Energie ohne Cardio-Zeit

Die geschätzte Energie eines Krafttrainings MUST die aktive Zeit der Cardio-Einheiten in seinem Zeitraum nicht mitzählen; überlappende Einheiten zählen einmal, beim Beenden auch die laufende. Gemessene und eingegebene Energie MUST unverändert bleiben. App und Server MUST gleich rechnen (Fixture).

#### Scenario: Cardio im Krafttraining
- **GIVEN** ein Krafttraining von 60 min ohne Uhr und darin eine Cardio-Einheit von 20 min mit 5 min Pause
- **WHEN** der Nutzer das Training beendet
- **THEN** schätzt die App die Energie für 45 min

#### Scenario: Energie der Uhr
- **GIVEN** dasselbe Training mit gezählten 180 kcal der Uhr
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert es 180 kcal mit Methode `watch`
