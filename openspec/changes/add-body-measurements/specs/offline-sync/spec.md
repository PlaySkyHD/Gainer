## ADDED Requirements

### Requirement: Körpermaße im Sync

`BodyMeasurementDay` SHALL erst ab dem Protokoll `SyncProtocol.BodyMeasurementsVersion` geliefert und angenommen werden; ältere Apps MUST `upgrade_required` erhalten und ihren Stand behalten. Die App MUST die ID je Konto und Tag fest bilden. Wartende und fremde Änderungen eines Tages MUST je Maß zusammengeführt werden; ein bewusst geleertes Maß gilt dabei als Änderung.

#### Scenario: Ältere App nach einer Messung
- **GIVEN** ein Gerät des Kontos hat eine Messung gespeichert
- **WHEN** eine App unter `SyncProtocol.BodyMeasurementsVersion` synchronisiert
- **THEN** antwortet der Server mit `upgrade_required`, und die App behält ihre lokalen Daten

#### Scenario: Zwei Geräte messen am selben Tag
- **GIVEN** Gerät A hat die Taille und Gerät B offline die Hüfte desselben Tages erfasst
- **WHEN** beide synchronisieren
- **THEN** enthält der Tag beide Maße

#### Scenario: Assistent und Gerät am selben Tag
- **GIVEN** der Assistent hat die Taille eingetragen und das Gerät offline die Hüfte desselben Tages
- **WHEN** das Gerät synchronisiert
- **THEN** gibt es genau einen Tag mit beiden Maßen und keinen Konflikt

#### Scenario: Maß geleert, anderes Maß fremd geändert
- **GIVEN** ein synchronisierter Tag mit Taille und Hüfte
- **WHEN** das Gerät offline die Taille leert und ein anderes Gerät die Hüfte ändert
- **THEN** ist die Taille nach dem Sync leer und die Hüfte hat den fremden Wert
