## Why

Beim Refinement von #887–#890 stellte der Agent Produktfragen, bevor er den Bestand geprüft hatte. Erst danach zeigte sich, dass Kraftverlauf und Progressionsempfehlungen schon existieren und HRV ohne Methodenfeld gespeichert wird. Folge: zwei Fragerunden mit hinfälligen Optionen und eine Umplanung (#899). Weder `refinement` noch `refine-issue` legt fest, dass der Bestand vor der ersten Frage belegt sein muss.

## What Changes

- Neuer Abschnitt „Bestand vor der ersten Produktfrage“ in `.agents/skills/refinement-readiness.md`: Bestand (Code, Specs, MCP-Tools, tatsächlich erfasste Daten) vor der ersten Produktfrage belegen, Optionen daraus ableiten, vorhandenes Verhalten nennen; gilt für hybrid-Fragen und agentic-Blockerfragen.
- `refinement/SKILL.md` Schritt 3 und `refine-issue/SKILL.md` verweisen auf den Abschnitt, ohne die Regel zu wiederholen (keine Querverweise zwischen SKILL.md-Dateien, Schichtregel).

## Capabilities

### New Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderung zur Reihenfolge Bestandsprüfung vor Produktfrage im Refinement.

## Impact

Nur Agent-Regeln und Spec; kein Produktcode.
