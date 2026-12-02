## ADDED Requirements

### Requirement: Beobachteter Gesamtumsatz im Bedarfsrechner

Backend und App MUST `kcal-calc-v1` optional mit einem beobachteten Wert identisch mischen (Fixture `energy-calculator.json`): `effektiv = Formel · (1 − Gewicht) + beobachtet · Gewicht`, Ruhetag-Umsatz um denselben Betrag verschoben, Anpassung, Ziele und Makros vom effektiven Wert. `formulaResults` MUST rein bleiben, `tdeeSource` ist `blended`, `observed` nennt Fenster, Wert, Gewicht, Formel- und Mischwert. Die App mischt nur online mit den aktuellen Eingaben.

#### Scenario: Mischung mit Ruhetag

- **GIVEN** Formel 2.600 kcal mit Ruhetag-Umsatz 2.400 und typischer Einheit 700 kcal, Aufbau +10 %
- **WHEN** mit beobachteten 2.400 kcal und Gewicht 0,5 gerechnet wird
- **THEN** ist der Gesamtumsatz 2.500 kcal, das Ruhetag-Ziel 2.550 und das Trainingstag-Ziel 3.250 kcal, die Differenz bleibt 700

#### Scenario: Fall 4 gemischt

- **GIVEN** Fall 4 des Rechners (Formel 2.587 kcal)
- **WHEN** mit 2.566 kcal und Gewicht 0,69 gerechnet wird
- **THEN** nennen `results` 2.573 kcal, 2.713 und 3.121 kcal, `formulaResults` weiter 2.587, 2.730 und 3.138 kcal

#### Scenario: Offline

- **GIVEN** keine Verbindung
- **WHEN** der Nutzer den Rechner öffnet
- **THEN** rechnet er mit der reinen Formel, ohne Fehlermeldung

### Requirement: Beobachteten Gesamtumsatz anzeigen

Die App MUST die Schätzung nur online laden, je Tag im Speicher halten und bei Fehlern still ausblenden. Die Ergebnis-Karte des Rechners MUST „Beobachtet“ mit Wert und „28 Tage, 26 vollständig, 24 Wiegungen“ zeigen, ohne Wert den Grund (z. B. „Noch zu wenige vollständige Tage (11 von 14)“); mit Mischung „Gesamtumsatz“ (gemischt) und darunter „Formel“. Am Körperziel SHALL „Verbrauch (beobachtet)“ auf 10 kcal gerundet stehen. Textgröße 2 MUST ohne Überlauf bleiben.

#### Scenario: Körperziel

- **GIVEN** ein beobachteter Wert von 2.566 kcal
- **WHEN** der Nutzer Körper öffnet
- **THEN** steht am Körperziel „Verbrauch (beobachtet)“ mit 2.570 kcal

#### Scenario: Zu wenige Tage

- **GIVEN** 11 vollständige Tage
- **WHEN** der Rechner rechnet
- **THEN** zeigt „Beobachtet“ den Grund „Noch zu wenige vollständige Tage (11 von 14)“, und gerechnet wird mit der Formel

### Requirement: Auslöser Rate verfehlt

Die App MUST für eine berechnete Zielphase prüfen, ob der Gewichtstrend das Zieltempo verfehlt: erwartet `rateTargetKgPerWeek` (Halten 0), Dichte 5.500 beim Aufbau, sonst 7.700; verfehlt heißt `|trend − erwartet| > max(0,5 · |erwartet|, 0,0025 · Gewicht)`, strikt und in ganzen Zehntausendsteln. Aktuelles Fenster und `previousWeek` MUST beide einen beobachteten Wert haben und verfehlen. Vorschlag `round10((erwartet − trend) · Dichte / 7)`, gedeckelt auf ±200 kcal, halbe Schritte weg von null.

#### Scenario: Aufbau zu langsam

- **GIVEN** eine Anpassung von +259 kcal (erwartet 0,33 kg/Woche), Trend 0,12 und Vorwoche 0,10
- **WHEN** die App prüft
- **THEN** lautet der Hinweis „Gewicht steigt langsamer als geplant (+0,12 statt +0,33 kg/Woche). Ziel um +160 kcal anheben?“

#### Scenario: Halten

- **GIVEN** Halten bei 80 kg, Trend +0,21 und Vorwoche +0,22 kg/Woche
- **WHEN** die App prüft
- **THEN** schlägt sie −200 kcal vor (−230 gedeckelt); bei genau +0,20 gibt es keinen Hinweis

#### Scenario: Nur ein Fenster verfehlt

- **GIVEN** das aktuelle Fenster verfehlt, die Vorwoche trifft das Band oder hat keinen beobachteten Wert
- **WHEN** die App prüft
- **THEN** gibt es keinen Hinweis

### Requirement: Anpassung nach dem Verlauf

„Anpassen“ MUST eine Zielphase `Calculated` ab heute anlegen: beide Tagesziele = beim Berechnen übernommene Ziele + Summe aller Schritte, Eiweiß wie berechnet, Fett und Kohlenhydrate wie im Rechner. Formelbasis, `adjustmentKcal`, Zieltempo und `userAdjustment` MUST bleiben. `observedAdjustments` hält höchstens vier Schritte (Datum, Delta, Trend, erwartet), ältere fasst `earlierObservedAdjustments` zusammen. Die Begründung endet mit „· angepasst nach Verlauf +160“.

#### Scenario: Erste Anpassung

- **GIVEN** Fall 4 mit 3.138 und 2.730 kcal
- **WHEN** der Nutzer +160 anpasst
- **THEN** gelten 3.298 und 2.890 kcal, `formulaResults` und `adjustmentKcal` 259 bleiben

#### Scenario: Fünfte Anpassung

- **GIVEN** vier gespeicherte Schritte
- **WHEN** ein fünfter dazukommt
- **THEN** stehen die letzten vier einzeln, der älteste nur in `earlierObservedAdjustments`, und die Herleitung bleibt unter 8192 Byte

## MODIFIED Requirements

### Requirement: Neuberechnung vorschlagen

Für die heute gültige Zielphase `Calculated` mit lesbarer Herleitung und aktivem Körperziel MUST die App beim Öffnen von Essen und Körper prüfen, ob eine Neuberechnung nahe liegt; manuelle Ziele nie. Genannt wird der erste Grund: Körperziel, Gewicht, Gesamtumsatz, Alltagsstufe, nächster Schritt einer Begrenzung, Rate verfehlt (nur online), Alter ab 28 Tagen. In den ersten 14 Tagen MUST nur ein geändertes Körperziel zählen. Bei „Rate verfehlt“ bietet Essen „Anpassen“ statt des Rechners.

#### Scenario: Manuelles Ziel

- **GIVEN** ein manuelles Ziel, 40 Tage alt, und ein anderes Körperziel
- **WHEN** der Nutzer Essen öffnet
- **THEN** gibt es keinen Hinweis

#### Scenario: Ruhezeit

- **GIVEN** eine berechnete Zielphase mit 80,47 kg und ein Check-in mit 76 kg
- **WHEN** die Zielphase 13 Tage alt ist
- **THEN** gibt es keinen Hinweis
- **AND** am 14. Tag lautet der Grund „Gewicht −4,5 kg seit der Berechnung.“

#### Scenario: Routine-Prüfung

- **GIVEN** unveränderte Daten
- **WHEN** die Zielphase 28 Tage alt ist
- **THEN** lautet der Grund „Letzte Berechnung vor 4 Wochen.“, mit 27 Tagen gibt es keinen Hinweis

#### Scenario: Rate verfehlt vor der Routine-Prüfung

- **GIVEN** eine 30 Tage alte Zielphase und zwei verfehlte Fenster
- **WHEN** der Nutzer Essen öffnet
- **THEN** nennt der Hinweis die Rate und bietet „Anpassen“ und „Ausblenden“

#### Scenario: Offline

- **GIVEN** zwei verfehlte Fenster und keine Verbindung
- **WHEN** der Nutzer Essen öffnet
- **THEN** erscheint kein Hinweis zur Rate und keine Fehlermeldung
