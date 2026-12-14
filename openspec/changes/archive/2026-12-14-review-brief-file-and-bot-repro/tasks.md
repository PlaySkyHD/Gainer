# Tasks

## 1. code-review-Skill

- [x] 1.1 `.agents/skills/code-review/SKILL.md`, Schritt 4: Brief per Umleitung in `review-<issue>-brief-round<n>.md` im Temp-Verzeichnis, Ergänzungen anhängen, Prompt nur mit Pfad und `cat` als erstem Schritt, Prüfung auf `$(` und spitze Platzhalter vor dem Start; prüfen mit `git grep -n 'brief-round' -- .agents/skills/code-review/SKILL.md` (Treffer in Schritt 4)
- [x] 1.2 Abschnitt „Zusätzliches Codex-Review“, Zeile „Brief“: dieselbe Brief-Datei wie für Claude; prüfen mit `git grep -n 'dieselbe Brief-Datei' -- .agents/skills/code-review/SKILL.md`
- [x] 1.3 Abschnitt „Optionale PR-Bots“: Bot-Befund gilt erst nach eigener Prüfung als bestätigt, Nachstellen vor dem Fix mit Befehl und Ergebnis, sonst Ablehnung mit Beleg; prüfen mit `git grep -n 'nachstellen' -- .agents/skills/code-review/SKILL.md`

## 2. Prüfung

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `tools/openspec/node_modules/.bin/openspec validate review-brief-file-and-bot-repro --strict` grün
