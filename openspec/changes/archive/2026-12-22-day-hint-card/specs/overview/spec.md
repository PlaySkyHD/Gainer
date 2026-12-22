# Spec Delta

## ADDED Requirements

### Requirement: Karte Heute wichtig

Die Übersicht SHALL für heute unter dem Trainingspanel höchstens eine Karte „Heute wichtig“ zeigen, in dieser Rangfolge: Deload, kurze Nacht, nachholbares verpasstes Training, Stagnation. Übungshinweise MUST Übungen des heute offenen Plans betreffen und fehlen, wenn „Vorschläge als Vorwerte“ aus ist. Bei laufendem oder heute beendetem Training MUST die Karte fehlen. Sie DARF keine Signaltaste tragen.

#### Scenario: Mehrere Hinweise treffen zu
- **GIVEN** heute ist „Pull“ offen, Kreuzheben daraus braucht einen Deload, und „Push“ vom Montag ist verpasst
- **WHEN** der Nutzer die Übersicht für heute öffnet
- **THEN** steht unter dem Trainingspanel nur die Karte „Kreuzheben: leichter trainieren“ mit Begründung und „Analyse ansehen“

#### Scenario: Kurze Nacht
- **GIVEN** der Check-in von heute nennt 360 Minuten Schlaf, und die Schlafbremse hält das Gewicht bei zwei Übungen des offenen Plans
- **WHEN** die Übersicht erscheint
- **THEN** nennt die Karte „Kurze Nacht: Gewicht halten“ die Schlafdauer und beide Übungen; bei 361 Minuten fehlt dieser Hinweis

#### Scenario: Verpasstes Training am Ruhetag
- **GIVEN** heute ist Ruhetag und das jüngste verpasste Training liegt höchstens 7 Tage zurück
- **WHEN** der Nutzer „Optionen ansehen“ und dann „Heute nachholen“ wählt
- **THEN** liegt das Training auf heute und der Hinweis verschwindet sofort; vor 8 Tagen Verpasstes erscheint nie

#### Scenario: Übung ist heute nicht dran
- **GIVEN** nur eine Übung, die nicht im heute offenen Plan steht, braucht einen Deload
- **WHEN** die Übersicht erscheint
- **THEN** fehlt die Karte

#### Scenario: Vorschläge ausgeschaltet
- **GIVEN** „Vorschläge als Vorwerte“ ist aus, eine Übung von heute braucht einen Deload und ein Training ist nachholbar
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte nur das verpasste Training

#### Scenario: Analyse nicht berechenbar
- **GIVEN** die Trainingsanalyse lässt sich nicht berechnen
- **WHEN** die Übersicht erscheint
- **THEN** steht dort keine Fehlermeldung, und höchstens der Hinweis auf ein verpasstes Training ist möglich

### Requirement: Tageshinweis ausblenden

× SHALL alle Tageshinweise bis zum nächsten lokalen Tag ausblenden. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden.

#### Scenario: Für heute ausgeblendet
- **GIVEN** die Karte zeigt einen Deload und ein Training ist verpasst
- **WHEN** der Nutzer × antippt und die App neu startet
- **THEN** fehlt die Karte bis zum nächsten lokalen Tag, auch für den niedrigeren Rang; danach wird neu geprüft

#### Scenario: Anderes Konto
- **GIVEN** Konto A hat den Hinweis heute ausgeblendet
- **WHEN** sich Konto B auf demselben Gerät anmeldet
- **THEN** zeigt dessen Übersicht ihren eigenen Hinweis

#### Scenario: Speichern schlägt fehl
- **GIVEN** der Merker lässt sich nicht speichern
- **WHEN** der Nutzer × antippt
- **THEN** bleibt die Karte bis zum Neustart der App ausgeblendet, ohne Fehlermeldung
