## ADDED Requirements

### Requirement: Sonar-Regel S8707 für Dateipfade in Agent-Skripten
Die Sonar-Liste in `.agents/instructions/agent-config.instructions.md` SHALL `pythonsecurity:S8707` mit Abhilfe nennen: Dateipfade aus CLI-Argumenten per `os.path.realpath` auflösen und nur unterhalb erlaubter Verzeichnisse öffnen. Der Verweis auf das Vorbild `safe_path` SHALL auf Code zeigen, der auf `main` existiert.

#### Scenario: Agent schreibt ein Python-Skript, das eine Datei aus einem CLI-Argument liest
- **GIVEN** ein Agent bearbeitet eine Datei unter `scripts/**` oder `.agents/skills/*/scripts/*.py`, die einen Pfad aus `argparse` öffnet
- **WHEN** die Instruction `agent-config` geladen wird
- **THEN** nennt ihre Sonar-Liste direkt nach S8705 die Regel S8707 mit `os.path.realpath`, Prüfung auf erlaubte Basisverzeichnisse und Vorbild `safe_path` in `.agents/skills/refinement/scripts/publish_issue_body.py`
