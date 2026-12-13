## ADDED Requirements

### Requirement: Mobile-Instructions: Servergrenzen in UTF-16
Die Mobile-Instructions SHALL im Abschnitt „Oberfläche“ verlangen, dass eine vom Server in UTF-16 geprüfte Längengrenze nicht mit `maxLength` erzwungen wird, weil Flutter dort Grapheme zählt. Stattdessen SHALL die App Zähler und Sendesperre mit der UTF-16-Länge nach Trim nutzen, getippten Text nie kürzen und keinen eigenen kürzenden Formatter schreiben. Nur wenn eine Spec ein Feld verlangt, das nicht mehr annimmt, SHALL der vorhandene UTF-16-Formatter wiederverwendet werden.

#### Scenario: Feld mit Servergrenze in UTF-16
- **GIVEN** ein Textfeld, dessen Inhalt der Server mit einer Grenze in UTF-16-Einheiten prüft
- **WHEN** ein Agent `mobile.instructions.md` liest
- **THEN** begrenzt er das Feld nicht mit `maxLength`, sondern sperrt das Senden, sobald die UTF-16-Länge nach Trim die Grenze überschreitet, nennt den Grund am Zähler und kürzt keinen Text.

#### Scenario: Spec verlangt ein Feld, das nicht mehr annimmt
- **GIVEN** eine Spec verlangt ausdrücklich, dass ein Feld über der Grenze keine Zeichen mehr annimmt
- **WHEN** ein Agent die Regel befolgt
- **THEN** verwendet er den vorhandenen UTF-16-Formatter aus dem Teilen-Sheet wieder, statt einen eigenen kürzenden Formatter zu schreiben.
