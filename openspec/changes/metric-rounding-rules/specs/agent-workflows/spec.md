## ADDED Requirements

### Requirement: Rundung von Kennzahlen aus nicht endlichen Quotienten
Kennzahlen aus nicht endlichen Quotienten (1RM, Mittel und Prozentwerte daraus) SHALL App und Server erst multiplizieren, dann teilen und nur am Ende runden, erst auf 8, dann auf 2 Stellen. Gleichstand und Bestwert SHALL die App mit `compareStatisticsValues` prüfen, nie mit `==` oder `>`. Verlangt eine Fachspec Runden vor dem Vergleich, gilt sie. Nur zweistellige Anzeigen SHALL vorher `roundToTwoDecimals` anwenden. Für Mittel von Werten mit festen Nachkommastellen gilt eine eigene Anforderung.

#### Scenario: Prozentwert genau auf der Rundungsgrenze
- **GIVEN** das 1RM fällt von 100 kg × 4 auf 65,11 kg × 17, also um exakt 9,995 %
- **WHEN** App und Server die Änderung aus den ungerundeten 1RM berechnen, erst auf 8 und dann auf 2 Stellen runden
- **THEN** liefern beide −10,00 %

#### Scenario: Gleiches 1RM aus verschiedenen Sätzen
- **GIVEN** der bisherige Bestwert stammt aus 40 kg × 4, der neue Satz ist 42,5 kg × 2, beide mit 1RM 45,33… kg
- **WHEN** die App mit `compareStatisticsValues` vergleicht
- **THEN** gilt der neue Satz als Gleichstand und nicht als Rekord

#### Scenario: Fachspec verlangt Runden vor dem Vergleich
- **GIVEN** eine Übung zuletzt mit 21,25 kg × 10 (1RM 28,333… kg) und heute mit 25,75 kg × 3 (1RM 28,325 kg)
- **WHEN** das System nach „Vergleich mit dem letzten Mal“ in `training-statistics` vergleicht
- **THEN** rundet es beide 1RM zuerst auf 28,33 kg, und das höhere Gewicht ergibt die Richtung aufwärts

#### Scenario: Zweistellige Anzeige genau auf der Rundungsgrenze
- **GIVEN** 10,25 kg × 9 ergeben ein 1RM von exakt 13,325 kg
- **WHEN** die App den Wert mit zwei Stellen anzeigt
- **THEN** rundet sie ihn vor dem Formatieren mit `roundToTwoDecimals` und zeigt 13,33 statt 13,32

#### Scenario: Einstellige Anzeige ohne Doppelrundung
- **GIVEN** 30,2 kg × 7 ergeben ein 1RM von 37,2466… kg
- **WHEN** die App den Wert mit einer Stelle anzeigt
- **THEN** rundet sie ihn nicht vorher auf 37,25 und zeigt 37,2 statt 37,3

### Requirement: Differenzieller Vergleich vor dem ersten Review
Ändert ein Diff eine Rechnung, Rundung oder Schwelle, die App und Server beide haben, SHALL der Agent vor dem ersten Review dieselbe erzeugte Eingabedatei mit festem Seed durch die echten Funktionen in Dart und C# schicken und die Ausgaben vergleichen. Die Eingaben SHALL für jede Schwelle als Bruch berechnete Werte exakt auf der Rundungsgrenze und ihre Nachbarn enthalten. Das Skript SHALL temporär bleiben; je gefundener Ursache SHALL ein Fall in die gemeinsame Fixture kommen.

#### Scenario: Diff ändert eine gemeinsame Schwelle
- **GIVEN** ein Diff ändert die Rundung der e1RM-Änderung in App und Server
- **WHEN** der Agent das erste Review vorbereitet
- **THEN** hat er beide Seiten mit derselben Eingabedatei verglichen, die Werte exakt auf −9,995 % und deren Nachbarn enthält

#### Scenario: Vergleich findet eine Abweichung
- **GIVEN** der Vergleich zeigt mehrere Abweichungen mit einer gemeinsamen Ursache
- **WHEN** der Agent die Ursache behebt
- **THEN** kommt ein Fall dafür in die Fixture unter `contracts/fixtures/`, und das Vergleichsskript wird nicht committet
