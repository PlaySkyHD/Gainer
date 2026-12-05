# Tasks

## 1. Regeln

- [x] 1.1 `.agents/skills/watch-pull-request/SKILL.md`: Absatz ohne T3-Watch durch den Fallback ersetzen: Cursor vor dem ersten Lauf festhalten und nur auf den `--since`-Wert eines bearbeiteten Berichts vorrücken; Hintergrundlauf mit Warten über das Handle, begrenzte Vordergrundläufe (`--timeout` ganze Minuten, `--interval` Sekunden), sonst `--once` mit Übergabe; Exitcodes 0/1/2/3; keine `pgrep -f`-Suche, Shell-Schleifen oder PID-Dateien. Prüfung: `grep -n "pgrep\|--since\|--interval" .agents/skills/watch-pull-request/SKILL.md` zeigt Verbot, Cursor und Vordergrundweg.
- [x] 1.2 `.agents/skills/pr-delivery/SKILL.md` Schritt 7 und `.agents/skills/deliver-issues/SKILL.md` (delegierter Lauf): Warten ohne T3 auf den Fallback in watch-pull-request ausrichten, ohne die Regel zu kopieren. Prüfung: `grep -n "nur mit unterstützter Hintergrundausführung\|in unterstützter Hintergrundausführung" .agents/skills/{pr-delivery,deliver-issues}/SKILL.md` findet keinen Satz mehr, der den Vordergrundweg ausschließt.
- [x] 1.3 `.agents/skills/babysit-pr/SKILL.md` Abschnitt „Everywhere else“: Cursor von Anfang an mit `--since`, Warten über das Handle des Hintergrundlaufs, begrenzter Vordergrundlauf in ganzen Minuten, keine `pgrep`-/Schleifen-Watcher; keine neue Skill-Kante. Prüfung: `python3 scripts/check_skill_layers.py` grün.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_pr_wait.py`: Test mit Kommentar zur Zeit t2 zwischen einem ersten Warteabschnitt (Timeout, Exit 3) und einem zweiten; beide mit `--since t1`, der zweite meldet den Kommentar als Handlung (Exit 1). `python3 -m unittest discover -s tests/skills -p test_pr_wait.py` grün.
- [x] 2.2 `python3 scripts/check_skill_layers.py` grün; `openspec validate pr-wait-safe-fallback --strict` grün; Minuten-/Intervallwerte in den Beispielen gegen `parse_args` in `scripts/pr_wait.py` geprüft.
