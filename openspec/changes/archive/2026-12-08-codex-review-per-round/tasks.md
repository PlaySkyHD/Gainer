# Tasks

## 1. Regeln anpassen

- [x] 1.1 In `.agents/skills/code-review/SKILL.md` description und Einleitung um das zusätzliche Codex-Review je Runde in T3 ergänzen und den letzten Satz von Schritt 2 auf eine zweite *Claude*-Review eingrenzen. Prüfung: `git grep -n "Keine parallele zweite Review" -- .agents` ohne Treffer.
- [x] 1.2 In `.agents/skills/code-review/SKILL.md` den Abschnitt „Zusätzliches Codex-Review“ vor „Optionale PR-Bots“ anlegen (Start, Modell, Brief/Request-ID, Triage, Nichtverfügbarkeit, Abdeckung) und die Lieferliste um Codex-Provider, Modell, Stufe, Task-ID und Head-SHA oder Nichtverfügbarkeitsbeleg ergänzen. Prüfung: Gegenlesen gegen Akzeptanzkriterium 1 aus #777; keine feste Modell-ID im Abschnitt.
- [x] 1.3 In `.agents/skills/pr-delivery/references/merge-gate.md` das Claude-Review-Kriterium um das Codex-Review am aktuellen Head mit Ausnahme bei belegter Nichtverfügbarkeit ergänzen. Prüfung: `git grep -n "Codex" -- .agents/skills/pr-delivery/references/merge-gate.md`.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate codex-review-per-round --strict` grün; Anforderungstext ohne Szenarien unter 500 Zeichen; `git grep -n "Claude-Review\|unabhängig durch Claude" -- .agents` zeigt keine Stelle, die ein zusätzliches Codex-Review ausschließt.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
