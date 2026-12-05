# Tasks

## 1. Regressionstests

- [x] 1.1 Echte Gitar-Bodys aus #658 (CI failed + Approved mit `1 closed / 1 findings`), #673 und #678 (Approved, keine Befunde) als Fixtures unter `tests/skills/fixtures/gitar/` ablegen; die CI-only-Variante aus #678 im Test aus dem #658-Body ableiten.
- [x] 1.2 `tests/skills/test_pr_wait.py`: über `evaluate`, `render` und `EXIT_CODES` prüfen: grüne Checks ergeben Info und Exit 0; fehlgeschlagener Check Exit 1; laufende/fehlende Checks oder unlesbares Sonar Exit 3; Approval hebt Änderungswunsch, Inline-Kommentar und Konflikt nicht auf; offene/gemischte Findings, unbekannte Abschnitte, Zusatztext, fremder Autor, beiläufig zitierter Text, kaputte Struktur bleiben Handlung; Spinner bleibt pending; Info setzt keinen Cursor. Prüfung: vor dem Fix rot beobachtet.

## 2. Umsetzung

- [x] 2.1 `scripts/pr_wait.py`: isolierte Gitar-Klassifizierung (Standardbibliothek, keine Netzabfrage, Komplexität je Funktion höchstens 15) und `comment_lines` mit getrennten Listen für pending, info und Handlung; `--since`-Hinweis nur aus Handlungs-Kommentaren. Prüfung: `python3 -m unittest discover -s tests/skills -p test_pr_wait.py` grün.
- [x] 2.2 Modul-Docstring, `.agents/skills/watch-pull-request/SKILL.md` (Kommentarabsatz) und `.agents/skills/babysit-pr/SKILL.md` knapp mit der Ausnahme abgleichen. Prüfung: `python3 scripts/check_skill_layers.py` grün; `openspec validate pr-wait-gitar-info --strict` grün.
