## ADDED Requirements

### Requirement: Erholungswerte im Sync

`DailyRecoveryDay` SHALL erst ab dem Protokoll `SyncProtocol.DailyRecoveryVersion` geliefert und angenommen werden; ältere Apps MUST `upgrade_required` erhalten. Die ID MUST je Konto und Tag fest sein, damit mehrere Geräte denselben Tag schreiben. Fremde und wartende Änderungen eines Tages MUST je Feld zusammengeführt werden.

#### Scenario: Ältere App nach Erholungswerten
- **GIVEN** ein Gerät des Kontos hat Erholungswerte gespeichert
- **WHEN** eine App mit dem Protokoll davor zieht
- **THEN** hält der Server vor dieser Änderung an oder antwortet mit `upgrade_required`, und der Cursor überspringt nichts

#### Scenario: Zwei Geräte am selben Tag
- **GIVEN** auf dem Server liegt für heute der Schlaf, und ein zweites Gerät hat offline nur den Ruhepuls desselben Tages gespeichert
- **WHEN** es synchronisiert
- **THEN** gibt es einen Tag mit beiden Werten und keinen Konflikt
