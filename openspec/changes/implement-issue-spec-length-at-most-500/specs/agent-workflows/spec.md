## MODIFIED Requirements

### Requirement: Längengrenze von MODIFIED-Anforderungen vor der Implementierung
`implement-issue` SHALL in Schritt 2 verlangen, dass der Anforderungstext ohne Szenarien höchstens 500 Zeichen lang ist. Eine neue Pflicht SHALL als eigene ADDED-Anforderung angelegt werden, statt eine bestehende Anforderung zu verlängern.

#### Scenario: Neue Pflicht zu einer bestehenden Anforderung
- **GIVEN** ein Change soll einer bestehenden Anforderung eine weitere Pflicht hinzufügen
- **WHEN** der Agent in `implement-issue` Schritt 2 Scope und Change-Validierung prüft
- **THEN** legt er die Pflicht als eigene ADDED-Anforderung an oder hält den MODIFIED-Text bei höchstens 500 Zeichen, sodass weder `openspec validate <change> --strict` noch nach dem Archivieren `openspec validate --specs --strict` eine zu lange Anforderung meldet

#### Scenario: Genau 500 Zeichen
- **GIVEN** ein Anforderungstext ohne Szenarien hat genau 500 Zeichen
- **WHEN** der Agent in `implement-issue` Schritt 2 die Länge prüft
- **THEN** kürzt er den Text nicht, und `openspec validate <change> --strict` meldet keine zu lange Anforderung
