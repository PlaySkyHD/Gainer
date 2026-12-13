# Tasks

## 1. Readiness-Regel

- [x] 1.1 In `.agents/skills/refinement-readiness.md`, Paketprüfung Punkt 6, nach „Empfohlene Reihenfolge wegen geteilter Dateien oder Specs getrennt von harten Voraussetzungen festhalten.“ die Entscheidung über das Zusammenlegen mit Grund, Kriterien für beide Ausgänge, Ablauf (führendes Issue, Duplikat-Schließen, ein PR je Issue) und das Beispiel `dlv-20261210-training-feedback` einfügen. Prüfung: `git grep -n 'Zusammenlegen' -- .agents/skills/refinement-readiness.md`.

## 2. Abgleich

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `openspec validate readiness-bundle-serial-issues --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
