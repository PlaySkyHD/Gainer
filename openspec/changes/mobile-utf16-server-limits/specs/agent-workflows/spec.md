## ADDED Requirements

### Requirement: Mobile-Instructions: Servergrenzen in UTF-16
Die Mobile-Instructions SHALL in „Oberfläche“ verlangen, eine vom Server in UTF-16 geprüfte Längengrenze nicht mit `maxLength` (zählt Grapheme) zu erzwingen. Stattdessen SHALL die App Zähler und Sendesperre mit der UTF-16-Länge des beim Server Ankommenden nutzen (getrimmt, wenn App oder Server trimmen), getippten Text nie kürzen und keinen eigenen kürzenden Formatter bauen. Verlangt eine Spec ein Feld, das nicht mehr annimmt, SHALL der vorhandene UTF-16-Formatter wiederverwendet werden.

#### Scenario: Feld mit Servergrenze in UTF-16
- **GIVEN** ein Textfeld, dessen Inhalt der Server nach Trim mit einer Grenze in UTF-16-Einheiten prüft
- **WHEN** ein Agent `mobile.instructions.md` liest
- **THEN** begrenzt er das Feld nicht mit `maxLength`, sondern sperrt das Senden, sobald die UTF-16-Länge nach Trim die Grenze überschreitet, nennt den Grund am Zähler und kürzt keinen getippten Text.

#### Scenario: Weder App noch Server trimmen
- **GIVEN** die App sendet den Text eines Feldes ungetrimmt, und der Server prüft seine Länge ohne Trim
- **WHEN** ein Agent die Regel befolgt
- **THEN** zählen Zähler und Sendesperre die ungetrimmte UTF-16-Länge, sodass auch Leerzeichen am Rand nicht zu einer Ablehnung durch den Server führen.

#### Scenario: Spec verlangt ein Feld, das nicht mehr annimmt
- **GIVEN** eine Spec verlangt ausdrücklich, dass ein Feld über der Grenze keine Zeichen mehr annimmt
- **WHEN** ein Agent die Regel befolgt
- **THEN** verwendet er den vorhandenen UTF-16-Formatter aus dem Teilen-Sheet wieder, statt einen eigenen kürzenden Formatter zu schreiben.
