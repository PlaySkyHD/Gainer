# Tasks

## 1. Rote Tests

- [x] 1.1 In `tests/skills/test_pr_wait.py` eine Fake-Uhr ergänzen (`sleep` und simulierte Lesedauer schieben die Zeit) und die bisherigen festen `monotonic()`-Listen in `CommandTests` darauf umstellen; Prüfung: `python3 -m unittest discover -s tests/skills -p test_pr_wait.py`
- [x] 1.2 Rote Tests für dauerhaftes pending (Starts 0/50/60, Schlaf 50+10, Exit 3), dauerhaften Lesefehler (Starts 0/50/60, Exit 2), Intervall größer als Restbudget, langsamen Snapshot 0→61 (pending 3, ready 0, action 1, ohne Schlaf/weiteren Versuch) und Abschlusssnapshot 60→68 (Lesefehler 2, Ende bei 68) ergänzen und den roten Lauf auf main-Code belegen

## 2. Zeitsteuerung

- [x] 2.1 In `scripts/pr_wait.py` beide Pausen von `watch()` auf die Restzeit kappen und nach jedem Versuch die Deadline prüfen (pending → Bericht/Exit 3, Lesefehler → „not readable“/Exit 2); Fehlergrenze, Rücksetzung und Cursor unverändert; Prüfung: fokussierte Suite grün
- [x] 2.2 Modul-Docstring und `--timeout`-Hilfe mit dem Zeitvertrag abgleichen; Prüfung: `python3 scripts/pr_wait.py --help`

## 3. Skills und Spec

- [x] 3.1 `.agents/skills/watch-pull-request/SKILL.md` Vordergrundweg Schritt 2 und `.agents/skills/babysit-pr/SKILL.md` Vordergrundweg an den Zeitvertrag anpassen (gekappte Restpause, höchstens ein abschließender Snapshotversuch mit variabler Netzwerkdauer im Werkzeugbudget, keine feste Sekundengarantie); Prüfung: `python3 scripts/check_skill_layers.py`
- [x] 3.2 Change validieren (`tools/openspec/node_modules/.bin/openspec validate pr-wait-timeout-budget --strict`) und nach Archivierung `openspec validate --specs --strict`; Sonar-Python-Gate und Skill-CI am PR-Head belegt pr-delivery
