## ADDED Requirements

### Requirement: Zusätzliches Codex-Review je Runde
code-review SHALL in T3 in jeder Runde parallel zum Claude-Review einen read-only Codex-Task mit demselben Brief starten, das Modell aus dem Live-Katalog ohne feste Modell-ID wählen und erst nach Abschluss beider Tasks die Befunde beider triagieren. Ist Codex nicht verfügbar, SHALL der Grund belegt werden; das blockiert nicht, und das Claude-Review bleibt Pflicht. Der Merge verlangt das Codex-Review am aktuellen Head oder diesen Beleg.

#### Scenario: Codex ist verfügbar
- **GIVEN** der Live-Katalog in T3 enthält einen Codex-Provider, der Child-Tasks ausführen kann
- **WHEN** code-review eine Runde für einen Head startet
- **THEN** laufen Claude- und Codex-Review parallel mit demselben Brief, und der Aufrufer triagiert die Befunde beider erst nach Abschluss beider Tasks

#### Scenario: Codex ist nicht verfügbar
- **GIVEN** kein Codex-Provider ist im Katalog, der Codex-Task scheitert oder delegate_task ist nicht nutzbar
- **WHEN** code-review die Runde abschließt
- **THEN** wird das Fehlen mit Grund belegt, der Merge ist dadurch nicht blockiert, und das Claude-Review bleibt Pflicht

#### Scenario: Neuer Head
- **GIVEN** nach einer Review-Runde entsteht durch Fixes ein neuer Head
- **WHEN** die nächste Runde startet
- **THEN** laufen Claude- und Codex-Review am neuen Head erneut
