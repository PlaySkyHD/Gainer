## ADDED Requirements

### Requirement: Modell lesender Unteragenten
`.agents/skills/specialist-routing.md` SHALL festlegen, dass rein lesende Recherche- und Navigations-Unteragenten in Claude Code (Agent-Typ `Explore` oder gleichwertig) ausdrücklich mit `model: "sonnet"` starten, statt das Modell des Hauptagenten zu erben. Die Modellwahl von Review-, Audit- und Umsetzungs-Unteragenten nach ihrem Skill sowie von Codex SHALL davon unberührt bleiben. refinement und der Batch-Vertrag SHALL darauf verweisen, ohne die Regel zu wiederholen.

#### Scenario: Refinement startet einen Explore-Unteragenten
- **GIVEN** ein Agent untersucht im Refinement in Claude Code Repository-Code über einen Explore-Unteragenten
- **WHEN** er den Agent-Aufruf absetzt
- **THEN** setzt der Aufruf `model: "sonnet"`

#### Scenario: code-review startet ein Claude-Review
- **GIVEN** code-review startet in Claude Code einen Review-Unteragenten
- **WHEN** der Agent das Modell wählt
- **THEN** kommt es wie bisher nach code-review aus dem Live-Katalog beziehungsweise dem Sitzungsmodell, und die Regel für lesende Unteragenten gilt dafür nicht
