## ADDED Requirements

### Requirement: Neuberechnung vorschlagen

Für die heute gültige Zielphase mit Herkunft `Calculated`, lesbarer Herleitung und aktivem Körperziel MUST die App beim Öffnen von Essen und Körper prüfen, ob eine Neuberechnung nahe liegt. Manuelle Ziele bekommen nie einen Hinweis. Genannt wird der erste zutreffende Grund: Körperziel, Gewicht, Gesamtumsatz, Alltagsstufe, nächster Schritt einer Begrenzung, Alter ab 28 Tagen. In den ersten 14 Tagen MUST nur ein geändertes Körperziel zählen.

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

### Requirement: Auslöser der Neuberechnung

Körperziel: andere ID oder anderer Snapshot (Art, Start-, Zielgewicht, Daten), Anzeigedaten zählen nicht. Gewicht: Ø der Check-ins von heute und den 6 Tagen davor (je Tag ein Wert) gegenüber der Berechnung, ab 2 kg oder 2,5 %; ohne Werte entfällt er. Gesamtumsatz: Neuberechnung mit aktuellem Profil und neuestem Check-in, ab 75 kcal oder 3 %. Alltagsstufe: eine vorgeschlagene weicht vom aktuellen Vorschlag ab. Vergleiche MUST in ganzen Hundertsteln gelten.

#### Scenario: Gewicht an der Grenze

- **GIVEN** 80,47 kg in der Herleitung
- **WHEN** das Ø-Gewicht 78,48 kg ist
- **THEN** gibt es keinen Hinweis, bei 78,47 kg (−2,00 kg) den Grund Gewicht

#### Scenario: Gesamtumsatz an der Grenze

- **GIVEN** 2.587 kcal Gesamtumsatz mit 2 × 75 min Krafttraining als Vorschlag
- **WHEN** der aktuelle Vorschlag 3 × pro Woche nennt (2.646 kcal, +59)
- **THEN** gibt es keinen Hinweis, bei 4 × (2.704 kcal, +117) den Grund Gesamtumsatz

#### Scenario: Körperziel unter gleicher ID geändert

- **GIVEN** dieselbe Körperziel-ID mit 87 statt 85 kg Zielgewicht
- **WHEN** die Zielphase einen Tag alt ist
- **THEN** lautet der Grund „Dein Körperziel hat sich geändert.“

### Requirement: Eigene Angaben bei der Neuberechnung

Die Neuberechnung MUST eigene Angaben (`manual`) beibehalten. Nur übernommene Vorschläge (`suggested`) SHALL den aktuellen Aktivitätsvorschlägen folgen: die Alltagsstufe dem vorgeschlagenen Wert, eine Einheit dem Vorschlag ihrer Art; andere Arten kommen nicht hinzu. Körperfett gilt wie im Rechner nur für eine Rechnung. Nach einer Übernahme aus dem Hinweis mit unveränderten Daten MUST bis zur Routine-Prüfung kein neuer Hinweis entstehen, außer dem nächsten Schritt einer Begrenzung.

#### Scenario: Eigene Alltagsstufe

- **GIVEN** eine gespeicherte eigene Alltagsstufe „Überwiegend sitzend“
- **WHEN** der aktuelle Vorschlag „Leicht aktiv“ ist
- **THEN** gibt es keinen Hinweis, und die Neuberechnung bleibt bei „Überwiegend sitzend“

#### Scenario: Eigene Einheit

- **GIVEN** eine eigene Einheit Krafttraining 2 × pro Woche
- **WHEN** der Vorschlag Krafttraining 4 × pro Woche nennt
- **THEN** bleibt die eigene Einheit, und der Gesamtumsatz ändert sich nicht

#### Scenario: Gelöschter Vorschlag

- **GIVEN** eine ohne die vorgeschlagene Krafteinheit übernommene Zielphase
- **WHEN** der Vorschlag weiter Krafttraining nennt
- **THEN** kommt die Einheit nicht zurück, und es gibt keinen Hinweis

### Requirement: Hinweis zur Neuberechnung anzeigen

Unter der Ziel-Karte unter Essen SHALL am heutigen Tag „Kalorienziel neu berechnen?“ mit dem Grund stehen, z. B. „Gewicht −2,3 kg seit der Berechnung.“; am Körperziel zeigt „Kalorienziel berechnen“ dieselbe Frage. Antippen MUST den Rechner als Neuberechnung öffnen. „Ausblenden“ MUST mit Bestätigung 14 Tage aufschieben, lokal je Konto und Zielphase ohne Sync; ein neues oder geändertes Körperziel hebt das auf.

#### Scenario: Ausblenden

- **GIVEN** ein Hinweis unter der Ziel-Karte
- **WHEN** der Nutzer „Ausblenden“ antippt
- **THEN** verschwindet er mit „Hinweis für 14 Tage ausgeblendet.“ und erscheint 14 Tage lang nicht, auch nach erneutem Öffnen

#### Scenario: Kontowechsel

- **GIVEN** ein auf diesem Gerät ausgeblendeter Hinweis
- **WHEN** ein anderes Konto dieselbe Prüfung hat
- **THEN** sieht es seinen Hinweis

#### Scenario: Neues Körperziel trotz Aufschub

- **GIVEN** ein ausgeblendeter Hinweis
- **WHEN** der Nutzer ein neues Körperziel anlegt
- **THEN** erscheint der Hinweis mit dem Grund Körperziel sofort

### Requirement: Begrenzung der Neuberechnung

Weicht im Rechner einer Neuberechnung das berechnete Hauptziel um mehr als 200 kcal vom bisherigen ab, MUST die Übernahme das bisherige Hauptziel ± 200 kcal vorschlagen und denselben Korrekturbetrag am Ruhetag anwenden; die Makros folgen den kcal. Sie erklärt „Große Sprünge schrittweise, nächste Prüfung in 2 Wochen.“ „Vollen Wert übernehmen“ SHALL die berechneten kcal eintragen. Die Begrenzung gilt für jede Rechnung in derselben Richtung des Körperziels.

#### Scenario: Deckel greift

- **GIVEN** ein bisheriges Hauptziel von 2.788 kcal
- **WHEN** die Neuberechnung 3.138 und 2.730 kcal ergibt (+350)
- **THEN** schlägt der Rechner 2.988 und 2.580 kcal vor, mit 72 g Fett an beiden Tagen

#### Scenario: Deckel greift nicht

- **GIVEN** ein bisheriges Hauptziel von 2.988 kcal
- **WHEN** die Neuberechnung 3.138 kcal ergibt (+150)
- **THEN** schlägt der Rechner 3.138 kcal vor

#### Scenario: Voller Wert

- **WHEN** der Nutzer bei einer Begrenzung „Vollen Wert übernehmen“ antippt
- **THEN** stehen 3.138 und 2.730 kcal in der Übernahme, und die Herleitung vermerkt Begrenzung und Anpassung

#### Scenario: Richtungswechsel

- **GIVEN** ein bisheriges Ziel aus „Aufbau“ mit 3.138 kcal
- **WHEN** das Körperziel jetzt „Abnehmen“ ist
- **THEN** begrenzt der Rechner nicht, und die Übernahme zeigt das volle Diät-Ziel

### Requirement: Begrenzung in der Herleitung

Backend und App MUST eine gegriffene Begrenzung als `recalculationLimit` mit `maxChangeKcal`, `previousKcal`, `correctionKcal`, `original` (berechnet) und `final` (begrenzt) speichern; sonst fehlt der Block. Die begrenzten Ziele sind dann der Vorschlag, die Begrenzung allein MUST NOT `adjustedByUser` setzen. Die Begründung nennt „begrenzt auf ±200 kcal, berechnet: …“. Ein bisheriges Ziel außerhalb der Grenzen ergibt `invalidInput` für `recalculationLimit.previousKcal`.

#### Scenario: Begrenzt ohne Anpassung

- **GIVEN** 3.138 und 2.730 kcal berechnet, bisher 2.788 kcal
- **WHEN** die Herleitung mit Begrenzung gebaut wird
- **THEN** nennt `results` 2.988 und 2.580 kcal, `formulaResults` bleibt, `correctionKcal` ist −150 und `adjustedByUser` ist falsch

#### Scenario: Genau 200 kcal

- **GIVEN** bisher 2.938 kcal
- **WHEN** die Herleitung 3.138 kcal ergibt
- **THEN** fehlt `recalculationLimit`; bei bisher 2.937,99 kcal greift sie mit 3.137,99 kcal

## MODIFIED Requirements

### Requirement: Angepasste Ziele in der Herleitung

Geänderte Werte MUST auf zwei Nachkommastellen erhalten bleiben. Unverändertes Protein bleibt. Unverändertes Fett MUST an beiden Tagen nach „Makroziele des Bedarfsrechners“ dem übernommenen Ruhetag-Ziel folgen (Schnell-Modus: dem Ziel), unveränderte Kohlenhydrate je Tag dem kcal-Rest. Jeder Wert MUST über 0 und im Tageslimit liegen. Abweichungen vom Vorschlag MUST `adjustedByUser`, `userAdjustment` (`original`, `final`) und „angepasst“ in der Begründung (höchstens 500 Zeichen) ergeben.

#### Scenario: Nur kcal geändert

- **GIVEN** 80,47 kg, 3.138 und 2.730 kcal mit 161 g Protein und 76 g Fett
- **WHEN** der Nutzer 3.300 und 2.800 kcal übernimmt
- **THEN** bleibt das Protein, an beiden Tagen gelten `round(max(0,8·kg, 0,25·2.800/9))` = 78 g Fett, die Kohlenhydrate `floor((kcal − 4·Protein − 9·Fett) / 4)` sind 488 und 363 g
- **AND** die Begründung endet mit „angepasst: Trainingstag 3.300, Ruhetag 2.800 kcal“, weil Gramm, die nur den kcal folgen, nicht als geänderte Makros zählen

#### Scenario: Nur Trainingstag geändert

- **GIVEN** dieselben berechneten Ziele
- **WHEN** der Nutzer nur am Trainingstag 3.300 kcal übernimmt
- **THEN** bleibt mit dem Ruhetag-Ziel das Fett bei 76 g, und die Kohlenhydrate sind 493 und 350 g

#### Scenario: Ruhetag-Ziel außerhalb der Grenzen

- **WHEN** der Nutzer am Ruhetag 100.000 kcal einträgt
- **THEN** folgt daraus kein Fett, und `invalidInput` nennt nur `restDay.kcal`

#### Scenario: Makros ausdrücklich geändert

- **WHEN** der Nutzer am Ruhetag 90 g Fett und 300 g Kohlenhydrate einträgt
- **THEN** bleiben genau diese Werte erhalten

#### Scenario: Ungültige Werte

- **WHEN** ein Makro 0 g ist, ein Wert über dem Tageslimit liegt oder Protein und Fett keine Kohlenhydrate übrig lassen
- **THEN** gibt es keine Herleitung, sondern `invalidInput` mit den Feldern oder `macrosExceedEnergy`

#### Scenario: Voller Wert trotz Begrenzung

- **GIVEN** eine Begrenzung auf 2.988 und 2.580 kcal
- **WHEN** der Nutzer 3.138 und 2.730 kcal übernimmt
- **THEN** bleibt `recalculationLimit`, `userAdjustment.original` sind die begrenzten Ziele und die Begründung nennt Begrenzung und Anpassung ohne „Makros“

### Requirement: Herleitung berechneter Ziele anzeigen

Eine berechnete Zielphase MUST unter Essen „Berechnet · Körperziel …“ mit der Art des Körperziels und ihre Begründung zeigen. Antippen SHALL das Sheet „Herleitung“ öffnen, das die gespeicherte Herleitung nur lesend zeigt: zuerst die übernommenen Ziele, darunter Begrenzung (berechnet → begrenzt), Anpassung, reine Rechnung und Eingaben. Es MUST NOT mit aktuellen Profilwerten neu rechnen.

#### Scenario: Dieselben Zahlen wie beim Berechnen

- **GIVEN** eine übernommene Zielphase aus 3.138 und 2.730 kcal beim Aufbau
- **WHEN** der Nutzer „Berechnet · Körperziel Aufbau“ antippt
- **THEN** zeigt die Herleitung 3.138 und 2.730 kcal und Gesamtumsatz 2.587 kcal, auch nach einer Änderung des Profils

#### Scenario: Begrenzte Zielphase

- **GIVEN** eine auf 2.988 statt 3.138 kcal begrenzte Zielphase
- **WHEN** der Nutzer die Herleitung öffnet
- **THEN** zeigt sie die Begrenzung mit dem bisherigen Ziel und „Schrittweise begrenzt.“ unter den übernommenen Zielen

### Requirement: Gespeicherte Eingaben des Bedarfsrechners

Beim Öffnen MUST der Rechner Modus, Alltags- oder Aktivitätsstufe, Rate und Einheiten samt Herkunft aus der Herleitung der aktuellen berechneten Zielphase übernehmen, ohne zusätzlichen Speicher. Ohne berechnete Zielphase gelten die Aktivitätsvorschläge. Öffnet ihn der Hinweis zur Neuberechnung, gelten „Eigene Angaben bei der Neuberechnung“ und „Begrenzung der Neuberechnung“.

#### Scenario: Erneut öffnen

- **GIVEN** eine übernommene Zielphase mit „Überwiegend sitzend“ und 2 × 75 min Krafttraining
- **WHEN** der Nutzer den Rechner wieder öffnet
- **THEN** sind diese Eingaben gewählt und das Ergebnis ist wieder 3.138 und 2.730 kcal
