# Proposal

## Why

In PR #746 änderten sich nur Markdown-Dateien und `.gitignore`, am Head lief kein Sonar-Workflow. `scripts/pr_wait.py 746 --once` meldete `ready`, schrieb aber nichts zu Sonar. Weil die Merge-Kriterien einen Sonar-Beleg verlangen, lief danach `read_sonar.py` und brach mit HTTP 404 ab, denn für den PR gab es keine Analyse. Die Nichtbetroffenheit musste dann von Hand über die Pfadfilter der Sonar-Workflows belegt werden. `pr_wait.py` hatte sie über `expected_sonar` bereits festgestellt, meldete sie aber nicht.

## What Changes

- `scripts/pr_wait.py`, `sonar_lines`: Ist kein Sonar-Projekt erwartet und ist `report.pending` an dieser Stelle leer (alle Checks und Suites fertig), hängt die Funktion die Info-Zeile `Sonar: not expected, no Sonar workflow or check on <sha7>` an. Laufen noch Checks oder Suites oder fehlen sie ganz, kommt keine Zeile. Die Zeile ändert das Verdikt nicht.
- `tests/skills/test_pr_wait.py`: Tests für die Zeile bei `ready`, ihr Fehlen bei laufenden Checks und ihr Fehlen bei vorhandenem Sonar-Zustand.
- `.agents/skills/read-sonar-issues/SKILL.md`: Das Verdikt `ready` mit `Sonar: not expected` am aktuellen Head belegt die Nichtbetroffenheit; `read_sonar.py` dann nicht aufrufen.
- `.agents/skills/pr-delivery/references/merge-gate.md`: verweist für die Nichtbetroffenheit nur noch auf read-sonar-issues.

Non-Goals: keine Änderung an `read_sonar.py` (der 404-Abbruch für einen nie analysierten PR ist korrekt), an den Workflow-Pfadfiltern, an `expected_sonar` oder an der Verdikt-Logik.

Security-Auswirkungen: keine. Breaking Changes: keine. Nur Agent-Werkzeug und Anleitung, keine Produktkomponente.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Sonar-Nichtbetroffenheit im PR-Bericht“.

## Impact

Betroffen sind `scripts/pr_wait.py`, `tests/skills/test_pr_wait.py`, `.agents/skills/read-sonar-issues/SKILL.md` und `.agents/skills/pr-delivery/references/merge-gate.md`. App, Backend, Daten und Privacy-Artefakte bleiben unverändert.
