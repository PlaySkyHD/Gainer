# Design

## Context

`fetch_snapshot` füllt `snapshot.sonar` nur mit den Projekten aus `expected_sonar(workflows, checks)`: Workflow am Head gelaufen oder Check `[<key>] SonarCloud Code Analysis` vorhanden. Die Pfadfilter decken jede indexierte Datei ab (Backend geprüft durch `tests/skills/test_sonar_backend_paths.py`, App über `apps/mobile/**`). Eine leere Liste bei fertigen Checks belegt daher die Nichtbetroffenheit. `evaluate` ruft `check_lines` vor `sonar_lines` auf, laufende oder fehlende Checks und unfertige Suites stehen dann schon in `report.pending`.

## Goals / Non-Goals

**Goals:**
- Die bereits festgestellte Nichtbetroffenheit ausdrücklich melden.
- Die Regel zum Beleg nur in read-sonar-issues halten.

**Non-Goals:**
- Keine Änderung an `read_sonar.py`, `expected_sonar`, Verdikt-Logik oder Workflow-Pfadfiltern.

## Decisions

- **Zeile nur bei leerem `report.pending`.** Solange Checks oder Suites laufen oder noch keine Checks gemeldet sind, kann GitHub die Sonar-Workflows noch anlegen. Eine frühe Meldung wäre ein falscher Beleg. Verworfen: Zeile immer bei leerer Sonar-Liste (ursprünglicher Issue-Vorschlag).
- **Info statt Blocker.** Die Zeile beschreibt Kontext und ändert das Verdikt nicht.
- **ADDED statt MODIFIED.** Die bestehende Anforderung zur Backend-Sonar-Analyse würde mit der neuen Pflicht die Längengrenze von 500 Zeichen überschreiten; die neue Anforderung ist mit ihr verträglich.

## Risks / Trade-offs

- Ein Sonar-Workflow, der erst nach Abschluss aller anderen Checks angelegt würde, bliebe unbemerkt → GitHub legt die `pull_request`-Workflows beim Push gemeinsam an; ihre Runs erscheinen in `read_runs` und die Suites in `check_lines`, bevor alle Checks fertig sind.
