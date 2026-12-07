# Design

## Context

Die CI misst Skill-Tests im Schritt „Run skill tests with Python coverage“ (`.github/workflows/sonar-backend.yml`) mit `COVERAGE_FILE: ${{ runner.temp }}/skill-coverage.data`. `.coveragerc-skills` setzt kein `data_file`, lokal schreibt `coverage run` daher `.coverage` ins Arbeitsverzeichnis. Das Gate für neue Zeilen steht bisher nur in `backend.instructions.md`, deren `paths` `.agents/**` und `tests/skills/**` nicht abdecken.

## Goals / Non-Goals

**Goals:**
- Wer ein Agent-Skript oder dessen Test schreibt, bekommt das Gate und die beiden Regeln mit der Instruction geladen.
- Eine lokale Messung ohne `COVERAGE_FILE` hinterlässt keine unversionierte Datei in `git status`.

**Non-Goals:**
- Erzwingen per Prüfskript oder CI-Änderung.

## Decisions

- **Gate als eigener Punkt nach der Sonar-Liste**, nicht als Unterpunkt: Es ist eine Gate-Bedingung, keine Einzelregel. S1871 und S5906 kommen als Unterpunkte ans Ende der Liste.
- **Sonar-Gate und `fail_under` getrennt nennen:** Das Gate misst neue Zeilen, `fail_under = 80` gilt für den Gesamtbericht von `coverage report --omit='tests/skills/*'`.
- **`.gitignore` statt `data_file` in `.coveragerc-skills`:** Ein fester `data_file` wäre relativ (wieder im Repo) oder host-spezifisch. Alternative verworfen.
- **Nur `.coverage`, nicht `.coverage.*`:** `.coveragerc-skills` setzt kein `parallel`.
- **Maschinenneutraler Text:** `COVERAGE_FILE` im Temp-Verzeichnis ohne Host-Pfad, Verweis auf den CI-Schritt.

## Risks / Trade-offs

- [Vorbild `run_script` wird umbenannt oder entfernt] → Die Spec verlangt Verweise auf Code, der auf `main` existiert; vor dem Merge prüfen.
