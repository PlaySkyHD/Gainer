## ADDED Requirements

### Requirement: Rundung von Kennzahlen aus nicht endlichen Quotienten
Kennzahlen aus nicht endlichen Quotienten (1RM, Mittel und Prozentwerte daraus) SHALL App und Server nicht als Zwischenwert runden, erst multiplizieren, dann teilen und nur das Ergebnis erst auf 8, dann auf 2 Stellen runden. Gleichstand und Bestwert SHALL die App mit `compareStatisticsValues` prüfen, nie mit `==` oder `>` auf `double`; vor dem Formatieren SHALL sie `roundToTwoDecimals` anwenden. Für Mittel von Werten mit festen Nachkommastellen gilt weiter die eigene Anforderung dazu.

#### Scenario: Prozentwert genau auf der Rundungsgrenze
- **GIVEN** das 1RM fällt von 100 kg × 4 auf 65,11 kg × 17, also um exakt 9,995 %
- **WHEN** App und Server die Änderung aus den ungerundeten 1RM berechnen, erst auf 8 und dann auf 2 Stellen runden
- **THEN** liefern beide −10,00 %

#### Scenario: Gleiches 1RM aus verschiedenen Sätzen
- **GIVEN** der bisherige Bestwert stammt aus 40 kg × 4, der neue Satz ist 42,5 kg × 2, beide mit 1RM 45,33… kg
- **WHEN** die App mit `compareStatisticsValues` vergleicht
- **THEN** gilt der neue Satz als Gleichstand und nicht als Rekord

#### Scenario: Anzeige genau auf der Rundungsgrenze
- **GIVEN** 10,25 kg × 9 ergeben ein 1RM von exakt 13,325 kg
- **WHEN** die App den Wert anzeigt
- **THEN** rundet sie ihn vor dem Formatieren mit `roundToTwoDecimals` und zeigt 13,33 statt 13,32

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
