# Tasks

## 1. Regelpunkt

- [x] 1.1 `.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, direkt nach „Abgeleitete Zuordnungen …“: Regelpunkt aus dem Refinement von #907 einfügen. Er enthält das grep auf `previousValues|placeholderValues`, die sieben Nutzer, `PreviousValues.cs` mit Fixture und den Verweis #897. Prüfung: `git grep -n 'placeholderValues' -- .agents` trifft genau diese eine Stelle.
- [x] 1.2 Genannte Bezeichner gegen den Code prüfen. Prüfung: `git grep -n "_canReopen\|_nextSetLabel\|get placeholderValues\|get previousValues\|warmupHintFor" -- apps/mobile/lib` trifft alle fünf, und `ls contracts/fixtures/previous-values.json src/Gainer.Core/Training/PreviousValues.cs` findet beide Dateien.

## 2. Abgleich

- [x] 2.1 `openspec validate mobile-previous-values-users --strict` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün (der Review-Brief-Test liest `mobile.instructions.md`). Flutter-Läufe entfallen, weil sich kein Code ändert.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
