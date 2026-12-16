## ADDED Requirements

### Requirement: Bestehende Nennungen einer geänderten Regel suchen
Ändert ein Design eine bestehende Regel oder eine ihrer Ausnahmen, SHALL `refinement-readiness.md` verlangen, dass das Refinement vorher je Schlüsselbegriff der Regel und jeder Ausnahme `git grep -n -i` auf `origin/main` über `.agents` und `openspec/specs` ausführt. Jeder Treffer SHALL im Issue mit konkreter Änderung im Scope oder begründeter Nichtbetroffenheit stehen. Trifft die Suche die geänderte Stelle selbst nicht oder endet sie mit Exit größer 1, SHALL sie als nicht ausgeführt gelten.

#### Scenario: Ausnahme in einer weiteren Spec-Anforderung
- **GIVEN** ein Design ergänzt die Merge-Nachprüfung als einzige Ausnahme einer Review-Regel um eine Fix-Nachprüfung
- **WHEN** die Designphase vor `ready` nach „Merge-Nachprüfung“ sucht
- **THEN** steht auch „Review-Brief per Skript“ im Issue, mit Änderung im Scope oder begründet unverändert

#### Scenario: Suchbegriff trifft die geänderte Stelle nicht
- **GIVEN** die Suche liefert keinen Treffer an der zu ändernden Stelle
- **WHEN** das Refinement die Treffer auswertet
- **THEN** gilt die Suche als nicht ausgeführt, und es sucht mit einem Begriff aus dem Wortlaut der Stelle erneut
