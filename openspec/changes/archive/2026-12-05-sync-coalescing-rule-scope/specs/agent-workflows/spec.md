## ADDED Requirements

### Requirement: Geltungsbereich der Sync-Regel zum Zusammenfassen
Die Sync-Instructions SHALL die Regel „Ein wartender Stand je Ressource“ auf die Typen in `forceableAggregateTypes` (`local_conflict_recovery.dart`) beschränken. Ein neuer Typ, dessen Mutationsbody der Arbeitskopie entspricht, SHALL in diese Menge kommen. Jeder Typ außerhalb (etwa Teil-Body wie `user-profile`) SHALL je Änderung einzeln warten, und der Change SHALL diese Ausnahme in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“, ergänzen.

#### Scenario: Neue Ressource außerhalb der Menge
- **GIVEN** ein Agent fügt eine Sync-Ressource hinzu, deren Mutationsbody nicht der Arbeitskopie entspricht, etwa nur die geänderten Felder trägt
- **WHEN** er die Sync-Instructions liest
- **THEN** nimmt er den Typ nicht in `forceableAggregateTypes` auf, lässt jede Änderung einzeln warten und ergänzt im selben Change die Ausnahme in der Spec `offline-sync`, Anforderung „Ein wartender Stand je Ressource“

#### Scenario: Neue Ressource mit Body gleich der Arbeitskopie
- **GIVEN** ein Agent fügt eine Sync-Ressource hinzu, deren Mutationsbody der Arbeitskopie entspricht
- **WHEN** er die Sync-Instructions liest
- **THEN** nimmt er den Typ in `forceableAggregateTypes` auf, sodass neue Änderungen den wartenden Eintrag zusammenfassen
