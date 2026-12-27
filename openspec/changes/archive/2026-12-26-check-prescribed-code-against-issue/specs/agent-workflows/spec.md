## ADDED Requirements

### Requirement: Vorgegebener Code gegen die Zusagen des Issues im Refinement
Gibt ein Design fertigen Code vor, SHALL das Refinement vor `ready` prüfen, dass jede Zusage der Entscheidungen und Akzeptanzkriterien zum Verhalten dieses Codes eine Codestelle hat, auch für jede Ausgabe und jeden Fehlerweg einschließlich nicht abgefangener Ausnahmen. Grüne Tests SHALL diese Prüfung nicht ersetzen. `refinement-readiness.md` SHALL die Regel beim Punkt zu den Umsetzungsschritten nennen.

#### Scenario: Zusage für alle Ausgaben
- **GIVEN** ein Issue legt fest, dass ein Skript Klasse, Testname und Ausgang nur gekürzt ausgibt, und sein vorgegebener Code kürzt die Klasse in der Zusammenfassung und in einer Fehlermeldung nicht
- **WHEN** das Refinement den Code vor `ready` gegen die Zusagen prüft
- **THEN** kürzt es im Design auch diese Ausgaben, bevor es `ready` meldet

#### Scenario: Nicht abgefangene Ausnahme
- **GIVEN** ein Akzeptanzkriterium verlangt Exit 2 für einen nicht lesbaren Bericht und Exit 1 für einen Befund, der vorgegebene Python-Code fängt nur eine Liste von Ausnahmen ab, und seine Tests sind grün
- **WHEN** das Refinement die Fehlerwege vor `ready` prüft
- **THEN** erkennt es, dass jede andere Ausnahme beim Lesen mit Exit 1 endet, und ändert den Code im Design, bevor es `ready` meldet
