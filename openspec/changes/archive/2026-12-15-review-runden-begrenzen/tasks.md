# Tasks

## 1. Skills und Instructions

- [x] 1.1 `.agents/skills/implement-issue/SKILL.md`: Satz „Befunde beheben oder belegt triagieren …“ durch den Absatz „Review-Runden“ ersetzen (bestätigter Fehler/Merge-Blocker, Hinweise belassen oder Folge-Issue ohne neuen Head, Zählregel, höchstens drei Runden, Eskalation agentic/hybrid, kein Merge); die Lieferung nennt Rundenzahl und belassene Hinweise; `create-issue` in `direct_skills` deklarieren und `layers.json` samt `docs/skill-graph.html` per `--write-registry` erneuern. Prüfung: `git grep -n -i 'Review-Runden\|vierte Runde\|höchstens drei' -- .agents/skills/implement-issue/SKILL.md`.
- [x] 1.2 `.agents/skills/pr-delivery/SKILL.md` Schritte 3 und 5: Verweis auf „Review-Runden“, Schritt 5 behebt nur bestätigte Fehler und Merge-Blocker, Rundenzahl vor jeder neuen Runde prüfen; `create-issue` für Folge-Issues aus PR-Runden deklarieren. Prüfung: `git grep -n 'Review-Runden' -- .agents/skills/pr-delivery/SKILL.md` (zwei Treffer, keine abweichende Fassung).
- [x] 1.3 `.agents/skills/pr-delivery/references/merge-gate.md`: „seine Befunde sind erledigt“ präzisieren mit Verweis auf „Review-Runden“; ein Head, der eine vierte Runde bräuchte, ist ohne Nutzerantwort nicht mergebar. Prüfung: `git grep -n 'Review-Runden' -- .agents/skills/pr-delivery/references/merge-gate.md`.
- [x] 1.4 `.agents/instructions/code-review.instructions.md`, „Kein Befund“: Betriebsdokumentation/Härtung externer Infrastruktur nur bei verletzter Zusage. Prüfung: `git grep -n -i 'außerhalb des Repos' -- .agents/instructions/code-review.instructions.md`.

## 2. Prüfungen

- [x] 2.1 `tools/openspec/openspec.sh validate review-runden-begrenzen --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
