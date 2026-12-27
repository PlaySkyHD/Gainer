# Design

## Context

`allowed_path` in `scripts/check_sonar_python.py` erlaubt neben dem Arbeitsverzeichnis auch das Temp-Verzeichnis. Die Tests brauchen daher kein Verzeichnis im Repository. Es ist die einzige Stelle unter `tests/skills/`, die flüchtige Dateien im Arbeitsbaum anlegt.

## Decisions

- **Behebung im Test:** `tempfile.TemporaryDirectory()` ohne `dir`; `import os` entfällt, weil es danach ungenutzt ist.
- **Verschwundene Dateien in `scripts/lint.sh` nicht überspringen:** Lint verlöre damit echte Fehler, und zwischen Prüfung und Werkzeugstart bliebe trotzdem eine Lücke.
- **Kein Muster `tmp*/` in `.gitignore`:** Es verdeckt vergessene Dateien.
- **Keine eigene Prüfung:** Eine einzige Stelle rechtfertigt sie nicht. Die Spec-Anforderung hält die Zusage fest.

## Risks

- Ein künftiger Skill-Test kann wieder Dateien im Arbeitsbaum anlegen; das fällt nur im Review auf.
