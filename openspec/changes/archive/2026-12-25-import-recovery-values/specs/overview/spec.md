## MODIFIED Requirements

### Requirement: Karte Heute wichtig

Die Übersicht SHALL für heute unter dem Trainingspanel höchstens eine Karte „Heute wichtig“ zeigen, in dieser Rangfolge: Deload, kurze Nacht, Ruhepuls und HRV auffällig, nachholbares verpasstes Training, Stagnation. Übungshinweise MUST Übungen des heute offenen Plans betreffen und fehlen, wenn „Vorschläge als Vorwerte“ aus ist. Bei laufendem oder heute beendetem Training MUST die Karte fehlen. Sie DARF keine Signaltaste tragen.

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

#### Scenario: Ruhepuls und HRV auffällig
- **GIVEN** die Erholungsbremse hält heute das Gewicht bei zwei Übungen des offenen Plans, Ruhepuls 62 bpm bei Schnitt 56 und HRV 38 ms bei Schnitt 52
- **WHEN** die Übersicht erscheint
- **THEN** nennt die Karte „Ruhepuls und HRV auffällig: Gewicht halten“ beide Werte mit Schnitt und beide Übungen

### Requirement: Einträge des Tages

Die Karte Training SHALL beendete Krafttrainings mit Titel, Dauer und Volumen sowie Cardio-Einheiten zeigen; ein Tipp öffnet die Zusammenfassung bzw. Detailansicht. Die Karte Check-in SHALL Gewicht, Schritte, Schlaf, Ruhepuls und HRV des Tages zeigen, die letzten drei sonst aus Apple Health; ein Tipp öffnet „Check-in“. Heute stehen sie ohne Gewicht als Kacheln im 2er-Raster; „aus Apple Health“ steht nur bei von dort gelesenen Werten.

#### Scenario: Vergangener Tag
- **GIVEN** am 14. wurde Pull beendet
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Plan-Karte Pull als erledigt und die Karte Training das Training mit Dauer und Volumen

#### Scenario: Kacheln von heute
- **GIVEN** der heutige Check-in hat 7 h 18 min Schlaf und Apple Health meldet 8.460 Schritte
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** stehen die Kacheln „SCHRITTE 8.460“ mit „aus Apple Health“ und „SCHLAF 7 h 18 min“ nebeneinander

#### Scenario: Erholungswerte ohne Check-in
- **GIVEN** es gibt keinen Check-in, aber Schlaf, Ruhepuls und HRV aus Apple Health
- **WHEN** der Nutzer den Tag in der Übersicht öffnet
- **THEN** stehen heute drei Kacheln mit „aus Apple Health“, die HRV als „HRV (SDNN)“, und an einem vergangenen Tag dieselben Werte in der Karte „Erholung“
