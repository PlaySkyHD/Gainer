## ADDED Requirements

### Requirement: Zeitlimit für Folgentests des Wassertags
Die beiden Tests in `apps/mobile/test/data/sync/foreign_change_merge_test.dart`, die alle Folgen eines neuen Wassertags gegen die Datenbank spielen, SHALL ein eigenes Zeitlimit von 2 Minuten setzen und alle Folgen behalten.

#### Scenario: Ausgelasteter Rechner
- **GIVEN** ein ausgelasteter Rechner, auf dem einer der beiden Tests länger als 30 Sekunden, aber weniger als 2 Minuten braucht
- **WHEN** `flutter test test/data/sync/foreign_change_merge_test.dart` läuft
- **THEN** prüft der Test alle Folgen und endet nicht an der Zeitgrenze
