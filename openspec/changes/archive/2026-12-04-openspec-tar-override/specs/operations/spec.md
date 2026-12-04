## ADDED Requirements

### Requirement: OpenSpec-Werkzeugkette nutzt tar ab 8.0.2
`tools/openspec` SHALL `tar` per npm-`overrides` auf `^8.0.2` festlegen, solange eine Abhängigkeit der OpenSpec-CLI eine verwundbare ältere Version verlangt. Ein Offline-Test SHALL prüfen, dass `tools/openspec/package-lock.json` `node_modules/tar`, falls vorhanden, auf eine Version ab 8.0.2 auflöst.

#### Scenario: Lock mit tar 8
- **GIVEN** `tools/openspec/package-lock.json` löst `node_modules/tar` auf 8.1.2 auf
- **WHEN** der Test läuft
- **THEN** besteht er

#### Scenario: Lock ohne tar
- **GIVEN** das Lock enthält kein `node_modules/tar`
- **WHEN** der Test läuft
- **THEN** besteht er

#### Scenario: Lock mit verwundbarem tar
- **GIVEN** das Lock löst `node_modules/tar` auf 7.5.24 auf
- **WHEN** der Test läuft
- **THEN** schlägt er mit der gefundenen Version in der Meldung fehl
