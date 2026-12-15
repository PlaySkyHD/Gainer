# Tasks

## 1. code-review-Skill

- [x] 1.1 `.agents/skills/code-review/SKILL.md`, Punkt **Nichtverfügbarkeit**: nach dem ersten Satz die Wiederholung nach Nutzungslimit mit Reset-Uhrzeit ergänzen (`date`, genau einmal, `-retry1`, 30 Minuten, Minute nach der Uhrzeit, Folgetag ohne Datum, Grund belegen). Prüfung: `git grep -n 'retry1' -- .agents/skills/code-review/SKILL.md`.
- [x] 1.2 Punkt **Brief**: „bleibt bei Retries derselben Runde stabil“ ersetzen durch die Regel für Wiederholungen desselben Aufrufs mit Verweis auf `-retry1`. Prüfung: `git grep -n 'Retries derselben Runde' -- .agents/skills/code-review/SKILL.md` ohne Treffer.
- [x] 1.3 Punkt **Nichtverfügbarkeit**: Abbruchgrenze der Wiederholung 30 Minuten nach ihrem Start (Review-Befund Runde 1). Prüfung: `git grep -n 'nach ihrem Start' -- .agents/skills/code-review/SKILL.md`.
- [x] 1.4 Punkte **Start** und **Nichtverfügbarkeit**: Startzeit des Codex-Tasks mit `date` festhalten; „schon vorbei“ auf den Fehlschlag beziehen, seitdem verstrichene Uhrzeit sofort wiederholen (Gitar-Hinweis in PR #1096). Prüfung: `git grep -n 'seit dem Fehlschlag' -- .agents/skills/code-review/SKILL.md` und `git grep -n 'Startzeit mit' -- .agents/skills/code-review/SKILL.md`.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/openspec.sh validate codex-wiederholung-nach-nutzungslimit --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
