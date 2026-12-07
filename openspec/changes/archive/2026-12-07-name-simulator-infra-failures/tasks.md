# Tasks

## 1. Skill-Texte

- [x] 1.1 In `.agents/skills/pr-delivery/SKILL.md` Schritt 5 den Satz zu Simulator-Timeouts durch beide Meldungen mit Schrittnamen, die Ausnahme für `scripts/Verify-Mobile.ps1`/`.github/workflows/mobile.yml` und den Verweis auf `merge-gate.md` ersetzen. Prüfung: `git grep -n "Exact simulator is not Booted" -- .agents/skills/pr-delivery/SKILL.md` und `git grep -n "boot phase budget" -- .agents/skills/pr-delivery/SKILL.md` treffen Schritt 5; `git grep -n "Insufficient internal simulator boot phase budget" -- .agents` ist leer.
- [x] 1.2 In `.agents/skills/pr-delivery/references/merge-gate.md` die Rerun-Regel auf höchstens einen Rerun je Fehler begrenzen und danach eine Meldung mit Run-URL verlangen. Prüfung: `git grep -n "höchstens einmal je Fehler" -- .agents/skills/pr-delivery/references/merge-gate.md` trifft; Schritt 5 nennt keine eigene, abweichende Grenze.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate name-simulator-infra-failures --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive name-simulator-infra-failures -y`) und `openspec validate --specs --strict` ausführen.
