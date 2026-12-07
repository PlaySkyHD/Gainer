## ADDED Requirements

### Requirement: Aktives Lesen der Pflichtpfade
Der Abschnitt „Pflichtpfade“ des von `review_brief.py` erzeugten Briefs SHALL verlangen, jeden Pfad selbst zu lesen, auch wenn Regeln automatisch geladen sind. Er SHALL nennen, dass `code-review.instructions.md` nie automatisch geladen wird und alle Pfade ohne den Vermerk „fehlt (geprüft)“ existieren. Meldet der Reviewer einen Pfad als fehlend, SHALL er das mit `git ls-files <pfad>` belegen.

#### Scenario: Brief verlangt aktives Lesen
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief mit `review_brief.py --base <basis> --head <head> --level low` erzeugt
- **THEN** verlangt der Abschnitt „Pflichtpfade“ das Lesen jedes Pfads mit `cat <pfad>`, nennt, dass `code-review.instructions.md` nie automatisch geladen wird, und verlangt für einen als fehlend gemeldeten Pfad den Beleg `git ls-files <pfad>`
