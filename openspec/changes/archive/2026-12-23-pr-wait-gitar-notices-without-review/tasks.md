# Tasks

## 1. Hinweise ohne Review

- [x] 1.1 Fixtures aus den Kommentaren von PR #1157 und #1155 anlegen und in `tests/skills/test_pr_wait.py` Tests ergänzen: beide Texte → `ready`, Exit 0, Info-Zeile mit Grund, ohne `--since`-Empfehlung (vor dem Fix rot); geänderter Text, andere Domain oder Adresse, anderer Autor, Inline-Kommentar, „1 rule failed“ und offener Befund daneben → `action needed`.
- [x] 1.2 In `scripts/pr_wait.py` Hinweise, Fußzeile, „Auto-approval“ und den Grund in `gitar_reason` ergänzen. Prüfung: `python3 -m unittest tests.skills.test_pr_wait` grün.

## 2. Veralteter Spinner

- [x] 2.1 Tests: Gitar-Spinner bis einschließlich Commit-Zeit des Heads → Info und `ready` bei älterem `--since` (vor dem Fix rot); über offenem Befund, fehlgeschlagener Regel oder unbekanntem Abschnitt → `action needed`; danach, von anderem Autor oder inline → `pending`; `fetch_snapshot` hält die Commit-Zeit auch mit `--since`.
- [x] 2.2 Commit-Zeit im Snapshot halten und in `comment_lines` auswerten. Prüfung: Tests aus 2.1 grün.

## 3. Doku und Prüfungen

- [x] 3.1 Modul-Docstring, `.agents/skills/watch-pull-request/SKILL.md` und `.agents/skills/babysit-pr/SKILL.md` ergänzen.
- [x] 3.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `scripts/lint.sh`, `python3 scripts/check_skill_layers.py`, `openspec validate pr-wait-gitar-notices-without-review --strict` und `python3 scripts/pr_wait.py 1160 --once` (Exit 0) grün.
