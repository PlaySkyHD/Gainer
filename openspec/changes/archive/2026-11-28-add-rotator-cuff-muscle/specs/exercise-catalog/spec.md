## MODIFIED Requirements

### Requirement: Muskeln einer Übung

Jede Übung SHALL bis zu 3 Hauptmuskeln und bis zu 6 Hilfsmuskeln aus einer festen Liste von 18 Regionen haben können. App und Backend MUST die Liste in derselben Reihenfolge führen. Ein Muskel MUST NOT gleichzeitig Haupt- und Hilfsmuskel derselben Übung sein. Eigene Übungen SHALL im Übungseditor bearbeitbar sein, Basisübungen MUST ihre Katalogwerte nur anzeigen. Das Backend MUST unbekannte Schlüssel, Wiederholungen und Überschneidungen ablehnen.

#### Scenario: Muskeln wählen
- **GIVEN** eine eigene Übung „Schrägbankdrücken“ ohne Muskeln
- **WHEN** der Nutzer Brust als Hauptmuskel sowie Trizeps und vordere Schulter als Hilfsmuskeln wählt und speichert
- **THEN** zeigt der Editor die Brust voll und Trizeps und vordere Schulter halb eingefärbt, und die Werte werden synchronisiert

#### Scenario: Überschneidung gesperrt
- **GIVEN** Brust ist Hauptmuskel
- **WHEN** der Nutzer die Hilfsmuskeln auswählt
- **THEN** ist Brust dort gesperrt und als „Hauptmuskel“ beschriftet

#### Scenario: Rotatorenmanschette zuordnen
- **GIVEN** eine eigene Übung „Außenrotation (Kabelzug)“ ohne Muskeln
- **WHEN** der Nutzer die Rotatorenmanschette als Hauptmuskel und die hintere Schulter als Hilfsmuskel wählt und speichert
- **THEN** steht die Rotatorenmanschette in der Auswahl unter „Rücken“ direkt nach der hinteren Schulter
- **AND** das Backend akzeptiert die Auswahl, die Rückansicht der Körperkarte färbt die Fläche auf dem Schulterblatt ein, und Muskelübersicht sowie `get_muscle_volume` zählen die Sätze bei der Rotatorenmanschette

#### Scenario: Unbekannte Muskeln bleiben erhalten
- **GIVEN** eine Übung mit einem Muskelschlüssel, den diese App-Version nicht kennt
- **WHEN** der Nutzer die Übung im Editor ändert und speichert
- **THEN** sendet die App den unbekannten Schlüssel unverändert an derselben Liste zurück, und er belegt einen Platz in der Höchstzahl

### Requirement: Muskeln im Dialog mit der KI ermitteln

Der Übungseditor SHALL für bearbeitbare Übungen mit Namen „Mit KI ermitteln“ anbieten. Die KI SHALL entweder höchstens zwei Rückfragen mit Antwort-Optionen stellen oder Haupt- und Hilfsmuskeln aus den 18 Muskel-Schlüsseln mit kurzer Begründung vorschlagen. Ein Vorschlag MUST erst nach „Übernehmen“ in den Editor gelangen und MUST NOT automatisch gespeichert werden.

#### Scenario: Rückfrage und Vorschlag
- **GIVEN** eine eigene Übung „Rudern Maschine“
- **WHEN** der Nutzer „Mit KI ermitteln“ tippt, die KI nach dem Griff fragt und er „Eng“ wählt
- **THEN** zeigt das Sheet einen Vorschlag auf der Körperkarte, und nach „Übernehmen“ stehen die Muskeln im Editor

#### Scenario: Höchstens zwei Rückfragen
- **GIVEN** zwei beantwortete Rückfragen
- **WHEN** die App erneut anfragt
- **THEN** antwortet der Server nur mit einem Vorschlag oder einem Fehler

#### Scenario: Nur unbekannte Muskeln
- **GIVEN** die KI schlägt nur Muskeln vor, die diese App-Version nicht kennt
- **WHEN** das Sheet den Vorschlag zeigt
- **THEN** erscheint ein Hinweis statt „Übernehmen“, und es gibt keinen Fehler
