## ADDED Requirements

### Requirement: Stellen für wartende Outbox-Einträge in den Sync-Instructions
Die Sync-Instructions SHALL die vier Stellen mit Datei und Auslöser nennen, die wartende Outbox-Einträge einer Ressource zusammenfassen oder ersetzen: `_coalescingTail`, `_requeueLocalState`, `_replaceWaiting` und `adoptLocalDay` (nur `_dayMerges`). Sie SHALL `replacementMutations` als Aufteilung beim Ersetzen und die Ausschlüsse in `_coalescingTail` nennen. Eine Typregel zu wartenden Einträgen SHALL an jeder betroffenen Stelle umgesetzt und getestet werden.

#### Scenario: Typregel zu wartenden Einträgen
- **GIVEN** ein Agent führt für einen Sync-Typ eine Regel zu wartenden Einträgen ein (etwa: Archivieren nach wartenden Änderungen braucht zwei Einträge)
- **WHEN** er die Sync-Instructions liest
- **THEN** setzt er die Regel beim Speichern, beim Erzwingen und bei der Selbstheilung, bei fremden Änderungen und, falls der Typ in `_dayMerges` steht, bei der Übernahme eines Tags um und testet jede dieser Stellen
