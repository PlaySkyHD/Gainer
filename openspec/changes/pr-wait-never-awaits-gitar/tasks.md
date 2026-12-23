# Tasks

## 1. Lade-Spinner

- [x] 1.1 Tests in `tests/skills/test_pr_wait.py` zuerst (vor dem Fix rot): Gitar-Spinner nach dem Head, allein, über Limit-Hinweis, Approval oder geschlossenen Befunden → `ready`, Exit 0, Info; über offenem Befund oder unbekanntem Abschnitt → `action needed`, Exit 1; anderer Autor oder Inline-Kommentar → `pending`, Exit 3. Die vier Tests zum alten Verhalten anpassen.
- [x] 1.2 `is_awaited`, Info-Text und Docstrings in `scripts/pr_wait.py` ändern, `head_time` entfernen. Prüfung: Tests aus 1.1 grün; `fetch_snapshot` nimmt ohne `--since` weiter die Commit-Zeit des Heads.

## 2. Check-Runs und Suiten von Gitar

- [x] 2.1 Tests zuerst (vor dem Fix rot): laufender Gitar-Check mit `unstable` und unfertige Gitar-Suite → `ready`; fehlgeschlagener Gitar-Check → `action needed`; anderer laufender Check → `pending` ohne Gitar in der Zeile; nur ein Gitar-Check am Head → `pending`.
- [x] 2.2 `check_lines` nach App-Slug `gitar-bot` trennen. Prüfung: Tests aus 2.1 grün.

## 3. Regeln und Prüfungen

- [x] 3.1 `code-review`, `merge-gate.md`, `pr-delivery`, `merge-pull-request`, `watch-pull-request` und `babysit-pr` anpassen. Prüfung: `git grep -n -i 'spinner' -- .agents scripts openspec/specs/agent-workflows` zeigt keine alte Aussage.
- [x] 3.2 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh`, `python3 scripts/check_skill_layers.py` und `openspec validate pr-wait-never-awaits-gitar --strict` grün.
