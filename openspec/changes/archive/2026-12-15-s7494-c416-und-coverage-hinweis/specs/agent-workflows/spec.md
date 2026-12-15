## ADDED Requirements

### Requirement: S7494-Hinweis nennt Ruff C416
Der Eintrag `python:S7494` in `.agents/instructions/agent-config.instructions.md` SHALL festhalten, dass Ruff C416 eine Dict-Comprehension mit unveränderter Entpackung `{k: v for k, v in …}` meldet und zurück zu `dict(...)` führt, und als Abhilfe eine Comprehension nennen, die Schlüssel oder Wert umformt, mit dem Vorbild `tests/skills/test_testflight_refresh.py` (`line.partition("=")`).

#### Scenario: Agent stellt dict(...) mit Generator um
- **GIVEN** ein Agent schreibt `dict(...)` mit Generator für Sonar `python:S7494` um
- **WHEN** er `.agents/instructions/agent-config.instructions.md` lädt
- **THEN** nennt der S7494-Eintrag Ruff C416 für `{k: v for k, v in …}` und das Vorbild `tests/skills/test_testflight_refresh.py`.

### Requirement: Gepinntes coverage für die lokale Messung
Die Instruction `.agents/instructions/agent-config.instructions.md` SHALL beim Sonar-Gate festhalten, dass `coverage` in `tools/lint/requirements.txt` gepinnt ist und nach der Installation der Lint-Werkzeuge unter `.venv-lint/bin/coverage` liegt; die lokale Messung SHALL dieses `coverage` statt einer eigenen venv nutzen.

#### Scenario: Agent misst Coverage lokal
- **GIVEN** ein Agent misst die Coverage wie Schritt „Python tests with coverage“ lokal
- **WHEN** er `.agents/instructions/agent-config.instructions.md` lädt
- **THEN** nennt der Punkt „Sonar-Gate“ `.venv-lint/bin/coverage` aus `tools/lint/requirements.txt` statt einer eigenen venv.
