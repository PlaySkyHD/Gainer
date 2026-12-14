## ADDED Requirements

### Requirement: Sync-Protokollnummer beim Merge
Die Sync-Instructions SHALL die Sync-Protokollnummer auf die Konstanten in `SyncProtocol`, `SyncResourceProtocol` (samt `CoreProtocolNumbersMatchTheContract`) und `nativeSyncProtocolVersion` beschränken. Neue Tests SHALL Konstanten nutzen, für die ältere App `<Feature>Version - 1`, ohne Zahl im Namen; neue Spec-Anforderungen SHALL keine Zahl im Titel tragen. Für das Umnummerieren im Merge-Commit SHALL sie einen Suchbefehl nach N und N-1 als Ziffer und Zahlwort mit Prüfregel enthalten.

#### Scenario: Anderer Change belegt die Nummer zuerst
- **GIVEN** ein Branch erhöht das Protokoll auf N, und ein anderer Change belegt N zuerst auf main
- **WHEN** der Agent beim Merge die Sync-Instructions liest
- **THEN** sucht er N und N-1 als Ziffer und Zahlwort in den eigenen Dateien und passt nur Stellen der eigenen Version an

#### Scenario: Test für die ältere App
- **GIVEN** ein Change erhöht das Protokoll
- **WHEN** er einen Test für die ältere App schreibt
- **THEN** nimmt der Test `SyncProtocol.<Feature>Version - 1` und trägt keine Zahl im Namen
