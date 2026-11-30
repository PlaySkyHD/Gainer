## ADDED Requirements

### Requirement: Rückmeldung im Monatskalender

Kalendertage SHALL beim Drücken reagieren und die Auswahl mit Auswahl-Haptik bestätigen. Der Toolbar-Button für den Rhythmus SHALL ein Rhythmus-Symbol statt „…“ zeigen, weil er kein Mehr-Menü öffnet. Bei reduzierter Bewegung MUST das Scrollen zu Kalender und Tageswerten springen statt zu gleiten.

#### Scenario: Tag im Monatskalender wählen
- **GIVEN** die Übersicht zeigt den Monatskalender
- **WHEN** der Nutzer den 14. antippt
- **THEN** gibt das Gerät Auswahl-Haptik und der Tag ist für VoiceOver ausgewählt

#### Scenario: Reduzierte Bewegung
- **GIVEN** in iOS ist „Bewegung reduzieren“ aktiv
- **WHEN** der Nutzer einen Tag im Monatskalender wählt
- **THEN** springt die Seite zu den Werten des Tages, ohne zu gleiten

### Requirement: Beschriftung in der Übersicht

Die Kalorienzahlen der Ernährungskarte SHALL mit „kcal“ beschriftet sein. Eine Übersichtskarte ohne Ziel MUST NOT als Button mit Pfeil erscheinen. Der Gewichtsverlauf SHALL als Textalternative Zeitraum, ersten und letzten Wert sowie Minimum und Maximum nennen statt jeden Punkt.

#### Scenario: Kalorien beschriftet
- **GIVEN** die Ernährungskarte mit Kalorienziel
- **WHEN** sie erscheint
- **THEN** stehen unter den Zahlen „kcal gegessen“, „kcal übrig“ und „kcal Ziel“

#### Scenario: Gewichtsverlauf für VoiceOver
- **GIVEN** die Gewichtskarte zeigt zwei Messungen, 82 kg und 81,5 kg
- **WHEN** VoiceOver das Diagramm vorliest
- **THEN** hört der Nutzer Anzahl, Zeitraum mit erstem und letztem Wert sowie niedrigsten und höchsten Wert
