## ADDED Requirements

### Requirement: Ausnahme vom Drei-Wege-Merge in den Sync-Instructions
Die Sync-Instructions SHALL für jeden vom MCP-Server geschriebenen Ressourcentyp Regeln in `three_way_merge.dart` verlangen. Ausgenommen SHALL ein Typ sein, dessen fremde Änderung bewusst ein sichtbarer Konflikt bleibt und der mit Grund im Doc-Kommentar von `supportsThreeWayMerge` und in der Spec `offline-sync`, Anforderung „Ausnahmen vom Zusammenführen fremder Änderungen“, steht; Erzwingbarkeit ist dafür nicht nötig. Heute gilt das für `body-goal` und `cardio-session`.

#### Scenario: Review eines Cardio-Changes
- **GIVEN** ein Review prüft einen Change, der `update_cardio_session` erweitert
- **WHEN** es die Sync-Instructions liest
- **THEN** wertet es fehlende Merge-Regeln für `cardio-session` nicht als Abweichung

#### Scenario: Neuer Typ ohne Ausnahme
- **GIVEN** ein Agent lässt den MCP-Server einen weiteren Ressourcentyp schreiben, dessen fremde Änderungen zusammengeführt werden sollen
- **WHEN** er die Sync-Instructions liest
- **THEN** ergänzt er Regeln für den Typ in `three_way_merge.dart`
