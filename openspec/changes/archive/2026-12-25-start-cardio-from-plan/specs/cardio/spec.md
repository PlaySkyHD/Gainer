## MODIFIED Requirements

### Requirement: Cardio-Einheit starten und beenden

Der Nutzer SHALL im Trainings-Tab eine Cardio-Einheit starten können, unabhängig von Trainingsplänen und einem aktiven Krafttraining. Das Start-Sheet MUST eine Zeile „Gerät“ zeigen, ohne Cardio-Block vorbelegt mit der zuletzt genutzten Sportart (lokal, Standard Rad-Ergometer). Es MUST höchstens eine laufende Einheit geben. Beim Beenden MUST sie mit Sportart, Start, Ende, Zielbereich, Pulsreihe, RR-Intervallen und Pausen gespeichert werden.

#### Scenario: Einheit nach dem Krafttraining
- **GIVEN** ein aktives Krafttraining „Push“
- **WHEN** der Nutzer „Cardio starten“ wählt und mit Zielbereich 125–140 bpm startet
- **THEN** läuft die Cardio-Einheit, das Krafttraining bleibt aktiv

#### Scenario: Gerät wählen
- **GIVEN** zuletzt wurde „Rad-Ergometer“ genutzt
- **WHEN** der Nutzer im Start-Sheet unter „Gerät“ „Laufen“ wählt und „Zone 2 – 30 min“ startet
- **THEN** läuft eine Laufeinheit mit der Vorlage, und das nächste Start-Sheet ist mit „Laufen“ vorbelegt

#### Scenario: Zweite Einheit
- **GIVEN** eine laufende Cardio-Einheit
- **WHEN** der Nutzer erneut „Cardio starten“ wählt
- **THEN** öffnet die App die laufende Einheit statt eine zweite zu starten

#### Scenario: Sehr kurze Einheit
- **GIVEN** eine Einheit mit 40 s aktiver Zeit
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt die App, ob die Einheit verworfen oder gespeichert werden soll

### Requirement: Cardio nach dem Krafttraining anbieten

Nach dem Beenden eines aktiven Krafttrainings SHALL die Zusammenfassung „Cardio anhängen“ anbieten, sofern die Einstellung an ist und keine Cardio-Einheit läuft. Hat das Training einen offenen Block „danach“, MUST die Karte den ersten zeigen und „Starten“ sein vorausgefülltes Start-Sheet öffnen. Sonst MUST „Starten“ mit dem gemerkten Gurt, der zuletzt genutzten Sportart und der zuletzt genutzten Vorlage bzw. dem letzten Zielbereich starten.

#### Scenario: Push beendet
- **GIVEN** das Krafttraining „Push“ läuft, zuletzt wurde „Zone 2 – 30 min“ auf dem Rudergerät genutzt
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** läuft eine Einheit auf dem Rudergerät mit „Zone 2 – 30 min“ und die Live-Ansicht ist offen

#### Scenario: Ausgeschaltet
- **GIVEN** „Cardio nach Krafttraining anbieten“ ist aus
- **WHEN** der Nutzer ein Krafttraining beendet
- **THEN** zeigt die Zusammenfassung keine Cardio-Karte

#### Scenario: Offener Block danach
- **GIVEN** das Krafttraining „Push“ mit offenem Block „Crosstrainer · 10 min“ danach
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** öffnet sich das Start-Sheet mit Crosstrainer und 10 min, und die Einheit erledigt danach diesen Block

## ADDED Requirements

### Requirement: Start aus einem Cardio-Block

Ein Start aus einem Cardio-Block MUST das Start-Sheet mit Sportart, Zieldauer und Ziel des Blocks vorbelegen; alles bleibt änderbar. Ohne Ziel, ohne bekannte Pulszonen oder bei gelöschter Vorlage MUST der letzte Zielbereich gelten; die gelöschte Vorlage SHALL das Sheet nennen. Die Einheit MUST den Block dauerhaft tragen, sonst eine normale Einheit sein. Die Vorbelegung von „Cardio starten“ MUST NOT sich ändern. Nach dem Ende MUST die App dorthin zurückkehren, wo der Start war.

#### Scenario: Zone des Blocks
- **GIVEN** ein Block „Crosstrainer · 5 min“ mit Ziel „Zone 2“, Zone 2 ist 114–133 bpm, zuletzt genutzt wurde das Rad-Ergometer
- **WHEN** der Nutzer den Block startet
- **THEN** zeigt das Start-Sheet Crosstrainer, 5 min und 114–133 bpm
- **AND** das nächste „Cardio starten“ ist weiter mit Rad-Ergometer vorbelegt

#### Scenario: Gelöschte Vorlage
- **GIVEN** ein Block, dessen eigene Vorlage gelöscht wurde
- **WHEN** der Nutzer ihn startet
- **THEN** zeigt das Sheet „Freie Einheit“ und „Die Vorlage aus dem Plan gibt es nicht mehr.“, und der Start ist möglich

### Requirement: Hinweis bei Zieldauer

Hat eine Einheit eine Zieldauer und keine Vorlage, MUST beim Erreichen der aktiven Zieldauer genau eine Mitteilung „Zieldauer erreicht“ mit dem gewählten Timerton erscheinen, auch bei gesperrtem Display und ohne Pulsquelle. Die Einheit MUST weiterlaufen. Pausen MUST den Hinweis verschieben; nach Beenden oder Verwerfen MUST NOT er erscheinen. Mit Sprachansagen SHALL die App ihn zusätzlich ansagen. Die Live-Ansicht SHALL Zieldauer und Restzeit zeigen.

#### Scenario: Gesperrt ohne Gurt
- **GIVEN** eine Einheit mit Zieldauer 5 min ohne Gurt, das iPhone ist gesperrt
- **WHEN** 5 aktive Minuten vergangen sind
- **THEN** erscheint „Zieldauer erreicht“ mit Ton, und die Einheit läuft weiter

#### Scenario: Pause
- **GIVEN** eine Einheit mit Zieldauer 5 min, die nach 3 min für 2 min pausiert
- **WHEN** seit dem Start 5 min vergangen sind
- **THEN** erscheint kein Hinweis, sondern erst nach 7 min

#### Scenario: Vorher beendet
- **WHEN** der Nutzer die Einheit nach 4 min beendet
- **THEN** erscheint kein Hinweis

### Requirement: Blockbezug der Einheit im Sync

Eine Einheit SHALL optional den Cardio-Block, aus dem sie gestartet wurde, und den Cardio-Plan tragen, den sie erledigt hat. Beide MUST nach dem ersten Speichern fest sein; fehlen sie, MUST der Server den gespeicherten Wert behalten. Ein Verweis auf einen unbekannten Block oder Plan MUST NOT das Speichern verhindern und MUST NOT fremde Daten zugänglich machen.

#### Scenario: Ältere App ändert die Notiz
- **GIVEN** eine Einheit mit Blockbezug
- **WHEN** eine ältere App ihre Notiz ändert und den Bezug nicht sendet
- **THEN** bleibt der Bezug erhalten
