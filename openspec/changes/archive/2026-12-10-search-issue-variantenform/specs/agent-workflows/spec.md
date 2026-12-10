## ADDED Requirements

### Requirement: Suchvarianten aus ein bis zwei Begriffen
`search-issue` SHALL jede Suchvariante aus ein bis zwei Begriffen bilden lassen und Synonyme als eigene Varianten verlangen, weil GitHub alle Wörter einer Variante verlangt. Liefert eine Variante aus mehreren Wörtern 0 Treffer, SHALL der Aufrufer die Suche mit den einzelnen Begriffen wiederholen, bevor er ein fehlendes Duplikat behauptet.

#### Scenario: Synonyme als eigene Varianten
- **GIVEN** eine Duplikatsuche mit den Begriffen „GPS“, „Strecke“ und „Karte“
- **WHEN** der Agent die Suchvarianten bildet
- **THEN** übergibt er Varianten aus je ein bis zwei Begriffen, etwa `GPS`, `Strecke` und `Karte`, statt einer Variante `GPS Strecke Karte`.

#### Scenario: Mehrwort-Variante ohne Treffer
- **GIVEN** eine Variante aus drei Wörtern liefert 0 Treffer
- **WHEN** der Aufrufer das Ergebnis auswertet
- **THEN** wiederholt er die Suche mit den einzelnen Begriffen und meldet ein fehlendes Duplikat erst nach diesen Suchen.
