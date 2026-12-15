## MODIFIED Requirements

### Requirement: Längengrenze von MODIFIED-Anforderungen vor der Implementierung
`implement-issue` SHALL in Schritt 2 für die Länge des Anforderungstexts ohne Szenarien auf die Designphase in `refinement-readiness.md` verweisen: ADDED höchstens 500 Zeichen; ein MODIFIED-Text höchstens 500 oder, wenn er schon darüber liegt, nicht länger als bisher. Sonst SHALL die neue Pflicht als eigene ADDED-Anforderung angelegt werden.

#### Scenario: Neue Pflicht zu einer bestehenden Anforderung
- **GIVEN** ein Change soll einer bestehenden Anforderung eine weitere Pflicht hinzufügen
- **WHEN** der Agent in `implement-issue` Schritt 2 Scope und Change-Validierung prüft
- **THEN** verlängert er den MODIFIED-Text, wenn dieser danach höchstens 500 Zeichen hat; würde der Text 500 überschreiten und hatte er vorher höchstens 500, legt er die Pflicht als eigene ADDED-Anforderung an, sodass weder `openspec validate <change> --strict` noch nach dem Archivieren `openspec validate --specs --strict` eine zu lange Anforderung meldet

#### Scenario: Genau 500 Zeichen
- **GIVEN** ein Anforderungstext ohne Szenarien hat genau 500 Zeichen
- **WHEN** der Agent in `implement-issue` Schritt 2 die Länge prüft
- **THEN** kürzt er den Text nicht, und `openspec validate <change> --strict` meldet keine zu lange Anforderung

## ADDED Requirements

### Requirement: Gestrichene Szenarien in der Designphase
Plant ein Design, ein Szenario einer bestehenden Anforderung zu streichen, SHALL `refinement-readiness.md` verlangen, dass es die Anforderung als `REMOVED` mit `**Reason**` und `**Migration**` und ihren neuen Inhalt als `ADDED` unter neuem Namen plant, weil ein MODIFIED-Block jedes bisherige Szenario tragen muss und `openspec validate --strict` sonst „omits scenario(s)“ meldet.

#### Scenario: Szenario fällt weg
- **GIVEN** ein Issue streicht ein Szenario der Anforderung „Coverage-Gate und Subprozess-Regel für Agent-Skripte“
- **WHEN** die Designphase den Spec-Wortlaut festlegt
- **THEN** plant das Design `REMOVED` mit Reason und Migration und `ADDED` unter neuem Namen statt eines MODIFIED-Blocks ohne das Szenario
