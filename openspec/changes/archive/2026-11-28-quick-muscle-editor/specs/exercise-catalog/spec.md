## MODIFIED Requirements

### Requirement: Deutscher Basiskatalog

Der Basiskatalog SHALL gängige Übungen mit deutschem Namen, Equipment, Kategorien, mindestens einem Hauptmuskel und einer kurzen Anleitung enthalten. Bestehende Basisübungen MUST ihre IDs behalten.

#### Scenario: Basisübung ansehen
- **GIVEN** die Basisübung „Bankdrücken (Langhantel)“
- **WHEN** der Nutzer sie im Katalog öffnet
- **THEN** sieht er Equipment „Langhantel“, eine Anleitung und Brust als Hauptmuskel

#### Scenario: Bisherige Übung
- **GIVEN** ein Training mit der früheren Basisübung „Barbell Bench Press“
- **WHEN** der neue Katalog ausgeliefert ist
- **THEN** zeigt der Katalog dieselbe Übung als „Bankdrücken (Langhantel)“ und das Training behält seinen Namen

#### Scenario: Katalogkorrektur Butterfly
- **GIVEN** die Basisübung „Butterfly (Maschine)“ mit vorderer Schulter als Hilfsmuskel
- **WHEN** die Katalogversion `2026.11.1` ausgeliefert ist
- **THEN** hat sie nur Brust als Hauptmuskel und keine Hilfsmuskeln, und die App zeigt diesen Stand nach dem nächsten Laden des Katalogs

### Requirement: Muskeln einer Übung

Jede Übung SHALL bis zu 3 Hauptmuskeln und bis zu 6 Hilfsmuskeln aus einer festen Liste von 18 Regionen haben können. App und Backend MUST die Liste in derselben Reihenfolge führen. Ein Muskel MUST NOT gleichzeitig Haupt- und Hilfsmuskel derselben Übung sein. Eigene Übungen SHALL im Übungseditor per Tipp auf Muskel-Chip oder Körperkarte bearbeitbar sein, Basisübungen MUST ihre Katalogwerte nur anzeigen. Das Backend MUST unbekannte Schlüssel, Wiederholungen und Überschneidungen ablehnen.

#### Scenario: Muskeln wählen
- **GIVEN** eine eigene Übung „Schrägbankdrücken“ ohne Muskeln
- **WHEN** der Nutzer Brust als Hauptmuskel sowie Trizeps und vordere Schulter als Hilfsmuskeln wählt und speichert
- **THEN** zeigt der Editor die Brust voll und Trizeps und vordere Schulter halb eingefärbt, und die Werte werden synchronisiert

#### Scenario: Ein Tipp je Rolle
- **GIVEN** eine eigene Übung ohne Muskeln
- **WHEN** der Nutzer den Chip „Brust“ dreimal antippt
- **THEN** zeigt er nacheinander „Brust · Primär“ (gefüllt), „Brust · Sekundär“ (umrandet) und „Brust“ ohne Rolle, und die Körperkarte färbt die Brust jeweils gleich ein

#### Scenario: Überschneidung gesperrt
- **GIVEN** Brust ist primär
- **WHEN** der Nutzer den Chip „Brust“ antippt
- **THEN** ist Brust nur noch sekundär und steht nie in beiden Listen

#### Scenario: Primär voll
- **GIVEN** drei primäre Muskeln
- **WHEN** der Nutzer den Chip „Bizeps“ antippt
- **THEN** wird Bizeps sekundär, und direkt unter der Körperkarte erscheint als Live-Region der Hinweis „Primär voll (höchstens 3): Bizeps ist jetzt sekundär.“

#### Scenario: Sekundär voll
- **GIVEN** sechs sekundäre Muskeln und Brust ist primär
- **WHEN** der Nutzer den Chip „Brust“ antippt
- **THEN** ist Brust ohne Rolle, und der Hinweis „Sekundär voll (höchstens 6): Brust ist entfernt. Erst einen sekundären Muskel entfernen.“ erscheint

#### Scenario: Plätze unbekannter Muskeln
- **GIVEN** ein unbekannter primärer Schlüssel einer neueren App-Version und zwei primäre Muskeln
- **WHEN** der Nutzer einen weiteren Muskel antippt
- **THEN** wird er sekundär, und der Hinweis nennt die echte Höchstzahl 3 und dass 1 Platz durch unbekannte Muskeln aus neuerer App-Version belegt ist

#### Scenario: Vorschlag normalisiert übernehmen
- **GIVEN** ein Katalog- oder KI-Vorschlag mit Wiederholungen, Überschneidungen oder zu vielen Muskeln
- **WHEN** der Nutzer ihn übernimmt
- **THEN** stehen Wiederholungen nur einmal, Überschneidungen nur primär, und jede Liste ist auf die freien Plätze gekürzt

#### Scenario: Beide voll
- **GIVEN** drei primäre und sechs sekundäre Muskeln
- **WHEN** der Nutzer einen Muskel ohne Rolle antippt
- **THEN** bleibt er ohne Rolle, und der Hinweis bittet, zuerst einen Muskel zu entfernen

#### Scenario: Rotatorenmanschette zuordnen
- **GIVEN** eine eigene Übung „Außenrotation (Kabelzug)“ ohne Muskeln
- **WHEN** der Nutzer die Rotatorenmanschette als Hauptmuskel und die hintere Schulter als Hilfsmuskel wählt und speichert
- **THEN** steht die Rotatorenmanschette unter „Rücken“ direkt nach der hinteren Schulter
- **AND** das Backend akzeptiert die Auswahl, die Rückansicht der Körperkarte färbt die Fläche auf dem Schulterblatt ein, und Muskelübersicht sowie `get_muscle_volume` zählen die Sätze bei der Rotatorenmanschette

#### Scenario: Unbekannte Muskeln bleiben erhalten
- **GIVEN** eine Übung mit einem Muskelschlüssel, den diese App-Version nicht kennt
- **WHEN** der Nutzer die Übung im Editor ändert und speichert
- **THEN** sendet die App den unbekannten Schlüssel unverändert an derselben Liste zurück, und er belegt einen Platz in der Höchstzahl
