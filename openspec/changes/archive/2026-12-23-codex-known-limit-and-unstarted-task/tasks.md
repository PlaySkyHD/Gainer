# Tasks

## 1. Regeltext in `code-review`

- [x] 1.1 Punkt „Start“ verweist auf das belegte Limit, Punkt „Nichtverfügbarkeit“ regelt Belege, Geltungsdauer und Festhalten des Grunds. Prüfung: Ablauf aus #1177 mit bekanntem Limit ergibt keinen Start.
- [x] 1.2 Punkt „Nichtverfügbarkeit“ regelt den nie begonnenen Task und begrenzt die 30 Minuten auf begonnene Läufe. Prüfung: Ablauf aus #1177 ohne bekanntes Limit ergibt den Abbruch direkt nach dem Claude-Review (19:42 Uhr, Start 19:39 Uhr).

## 2. Prüfungen

- [x] 2.1 `git grep -n -i 'codex' -- .agents/skills openspec/specs/agent-workflows` zeigt keine widersprechende Aussage; Skill und Delta nennen dieselben Bedingungen.
- [x] 2.2 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh`, `python3 scripts/check_skill_layers.py` und `openspec validate codex-known-limit-and-unstarted-task --strict` grün.
