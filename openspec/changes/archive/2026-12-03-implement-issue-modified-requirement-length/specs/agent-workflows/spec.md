## ADDED Requirements

### Requirement: Längengrenze von MODIFIED-Anforderungen vor der Implementierung
`implement-issue` SHALL in Schritt 2 darauf hinweisen, dass `openspec validate <change> --strict` die Länge von MODIFIED-Anforderungen nicht prüft. Der Anforderungstext ohne Szenarien SHALL unter 500 Zeichen bleiben. Eine neue Pflicht SHALL als eigene ADDED-Anforderung angelegt werden, statt eine bestehende Anforderung zu verlängern.

#### Scenario: Neue Pflicht zu einer bestehenden Anforderung
- **GIVEN** ein Change soll einer bestehenden Anforderung eine weitere Pflicht hinzufügen
- **WHEN** der Agent in `implement-issue` Schritt 2 Scope und Change-Validierung prüft
- **THEN** legt er die Pflicht als eigene ADDED-Anforderung an oder hält den MODIFIED-Text unter 500 Zeichen, sodass `openspec validate --specs --strict` nach dem Archivieren keine zu lange Anforderung meldet
