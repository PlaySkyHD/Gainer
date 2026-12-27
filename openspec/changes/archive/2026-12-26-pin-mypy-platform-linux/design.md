# Design

## Context

Ohne `platform` gilt `sys.platform` des Aufrufers. Der Job `lint` läuft auf `ubuntu-latest`; dort ist `linux` schon der Standardwert, die Einstellung ändert die CI nicht.

## Decisions

- **Plattform in `pyproject.toml`:** `lint.sh`, direkte Aufrufe und Editoren lesen dieselbe Datei. `--platform linux` nur in `lint.sh` ließe direkte Aufrufe abweichen.
- **Kein `# type: ignore`:** `warn_unused_ignores` meldet es unter Linux als unnötig.
- **Keine zwei Läufe je Plattform:** doppelte Laufzeit, und die zwei Fehler blieben.
- **Kein neuer Test:** Er würde nur den Konfigurationswert wiederholen.

## Risks

- mypy überspringt Zweige mit `sys.platform == "win32"` jetzt auch unter Windows. Es gibt sie nur in `.agents/hooks/graphify_session_start.py`; die CI prüft sie schon heute nicht. Der Kommentar nennt den Befehl `mypy --platform win32 <file>`, die Option übersteuert die Datei.
