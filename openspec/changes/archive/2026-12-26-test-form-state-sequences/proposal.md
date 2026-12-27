# Proposal

## Why

In PR #1218 (#1191) fanden drei Review-Runden nacheinander Fehler in derselben Zustandslogik des Formulars „Maße“ (Tippen, Leeren, Tag wechseln, Sichern). Jeder Fix bekam nur Einzelfall-Tests; das führte zum Halt nach der dritten Runde und zu einer vierten. Ein Test aller kurzen Schrittfolgen gegen ein unabhängiges Soll (`c265c665`) schlug danach an allen drei Ständen an.

## What Changes

- `testing.instructions.md`, Abschnitt „Bevorzugt“, verlangt für neue oder geänderte Formulare, die offene Eingaben beim Wechsel von Tag oder Auswahl auf einen anderen gespeicherten Stand mitnehmen, eine reine Zustandsklasse und einen Test aller kurzen Schrittfolgen gegen ein unabhängiges Soll. Vorbild ist `body_measurements_draft_test.dart` mit `measurements_draft_oracle.dart`.
- `code-review/SKILL.md` macht diesen Test zum Teil des Fixes, sobald ein bestätigter Befund eine Zustandslogik betrifft, in der schon eine frühere Runde einen Fehler fand. Für Aufbau und Vorbild verweist der Skill auf die Instruction.

Non-Goals: App-Code und App-Tests, Nachrüsten unveränderter Formulare, Rundengrenze und Rundenzählung (`implement-issue`, `pr-delivery`), `review_brief.py`. Formulare, die beim Wechsel alle Eingaben ersetzen (Check-in), fallen nicht unter die Regel. Keine Breaking Changes. Security: keine Auswirkung, weil sich nur Agent-Regeln ändern. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Reihenfolgeabhängigen Formularzustand systematisch testen“.

## Impact

- `.agents/instructions/testing.instructions.md`
- `.agents/skills/code-review/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
