## ADDED Requirements

### Requirement: Form der Suchausgabe im Skill
`search-issue` SHALL die Form seiner JSON-Ausgabe nennen: die Gesamtvollständigkeit `complete`, je Suchvariante einen Eintrag unter `searches` mit Variante, Gesamtzahl, geladener Zahl und Vollständigkeit sowie die Kandidaten unter `issues`. Für die Einträge unter `searches` und `issues` SHALL der Skill genau die Felder nennen, die das Suchskript liefert; Felder, die nur die Eingabe wiederholen, darf er auslassen.

#### Scenario: Kandidaten unter issues
- **GIVEN** eine Duplikatsuche liefert Treffer mit `complete=true`
- **WHEN** der Agent die Ausgabe auswertet
- **THEN** liest er die Kandidaten unter `issues` und die Suchgrenzen je Variante unter `searches`, nicht unter `items` oder `results`, und meldet keine 0 Treffer wegen eines falschen Schlüssels.

#### Scenario: Ausgabe des Skripts ändert sich
- **GIVEN** ein Eintrag unter `searches` oder `issues` erhält ein Feld, das der Skill nicht nennt, oder der Skill nennt einen Schlüssel, den das Suchskript nicht liefert
- **WHEN** die Skill-Tests laufen
- **THEN** schlägt der Test fehl, bis Skill und Skript wieder übereinstimmen.
