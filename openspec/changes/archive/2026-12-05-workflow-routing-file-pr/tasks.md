# Tasks

## 1. Regeln

- [x] 1.1 `.agents/skills/architecture.md`: Abschnitt `## Workflow-Auswahl` nach dem Absatz „PR-Skills aus tstack …“ mit Auswahlregel, Vorrang eines ausdrücklichen full-send/full-stop-Triggers und den drei Beispielen (Implementierung mit PR → deliver-issue; eigenständiger PR → file-pr; offener PR in Delivery → pr-delivery weiterführen). Prüfung: Test aus 2.1.
- [x] 1.2 `CLAUDE.md`: im Satz „Issue-Delivery und Skill-Schichten …“ einen Verweis auf `.agents/skills/architecture.md#workflow-auswahl` ergänzen. Prüfung: Test aus 2.1.
- [x] 1.3 `.agents/skills/file-pr/SKILL.md`: Description auf eigenständiges Filing eines vorbereiteten Branches begrenzen; Einstieg mit Rückgabe der Routing-Korrektur an den Aufrufer bei laufendem Implementierungs-/Issue-Auftrag (kein eigener deliver-issue-Aufruf, Aufruf aus full-send bleibt eigenständig); Submit-Satz zum nachträglichen Issue auf eigenständige PRs begrenzen. Prüfung: Test aus 2.1.
- [x] 1.4 `.agents/skills/deliver-issue/SKILL.md`: Description um Implementierungsaufträge mit gewünschtem PR bei vorliegendem refinetem Issue ergänzen, ohne Readiness oder Befugnisse zu ändern. Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_workflow_routing.py`: Strukturtests für den Abschnitt in architecture.md (drei Fälle mit deliver-issue, file-pr, pr-delivery; full-send/full-stop-Vorrang), den CLAUDE.md-Verweis, die file-pr-Description/Rückgabe und die deliver-issue-Description; `python3 -m unittest tests/skills/test_workflow_routing.py` grün (vor 1.1–1.4 rot).
- [x] 2.2 `python3 scripts/check_skill_layers.py --write-registry`, danach `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate workflow-routing-file-pr --strict` grün.
