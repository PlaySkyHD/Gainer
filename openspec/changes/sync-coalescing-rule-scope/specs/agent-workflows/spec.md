## ADDED Requirements

### Requirement: Geltungsbereich der Sync-Regel zum Zusammenfassen
Die Sync-Instructions SHALL die Regel „Ein wartender Stand je Ressource“ auf die Typen in `forceableAggregateTypes` (`local_conflict_recovery.dart`) beschränken. Sie SHALL verlangen, dass ein neuer Typ, dessen Body nur die geänderten Felder trägt (wie `user-profile`), jede Änderung einzeln warten lässt und der Change diese Ausnahme in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, ergänzt.

#### Scenario: Neue Ressource mit Teil-Body
- **GIVEN** ein Agent fügt eine Sync-Ressource hinzu, deren Mutationsbody nur die geänderten Felder trägt
- **WHEN** er die Sync-Instructions liest
- **THEN** lässt er jede Änderung einzeln warten und ergänzt im selben Change die Ausnahme in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“

#### Scenario: Neue Ressource mit vollständigem Body
- **GIVEN** ein Agent fügt eine Sync-Ressource hinzu, deren Mutationsbody der Arbeitskopie entspricht
- **WHEN** er die Sync-Instructions liest
- **THEN** erkennt er, dass das Zusammenfassen nur über `forceableAggregateTypes` greift
