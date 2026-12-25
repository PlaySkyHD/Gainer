## ADDED Requirements

### Requirement: Zeit- und Streckensätze auf geteilten Seiten

Geteilte Trainings SHALL Sätze auf Zeit und Strecke mit Gewicht, Metern und Dauer zeigen; geteilte Trainings und Wochen benennen Rekorde für längste Zeit, weiteste Strecke und höchstes Gewicht. Die Übungsliste eines Monats zeigt 1RM und zählt deshalb nur Sätze in Wiederholungen. Vorher erstellte Momentaufnahmen MUST unverändert lesbar bleiben.

#### Scenario: Geteilter Farmer's Walk
- **GIVEN** ein geteiltes Training mit Farmer's Walk, 32 kg über 40 m
- **WHEN** jemand den Link öffnet
- **THEN** zeigt der Satz „32 kg · 40 m“ und keine Wiederholungen

#### Scenario: Monat mit Unterarmstütz
- **GIVEN** ein Monat mit Bankdrücken und einem Training, das nur Unterarmstütz auf Zeit enthält
- **WHEN** der Nutzer den Monat teilt
- **THEN** entsteht der Link, und die Übungsliste nennt nur Bankdrücken

### Requirement: Körpergewicht bei gemischten Messarten

Ohne freigegebenes Körpergewicht MUST eine geteilte Seite Rekorde für Gewicht, 1RM und Volumen einer Übung weglassen, sobald einer ihrer berücksichtigten Blöcke in Wiederholungen einen Körpergewichtsanteil hat. Blöcke auf Zeit oder Strecke derselben Übung SHALL daran nichts ändern, gleich in welcher Reihenfolge sie stehen.

#### Scenario: Übung mit gewechseltem Typ
- **GIVEN** eine eigene Übung lief letzte Woche auf Zeit und diese Woche als reines Körpergewicht mit neuem Rekord
- **WHEN** der Nutzer die Woche ohne Körpergewicht teilt
- **THEN** nennt die Seite nur den Rekord an Wiederholungen
