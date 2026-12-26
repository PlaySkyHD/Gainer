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

## MODIFIED Requirements

### Requirement: Fremde Änderungen zusammenführen

Zieht die App eine fremde Änderung einer Ressource mit wartenden Änderungen, SHALL sie Basis, eigenen und neuen Serverstand zusammenführen: Was nur eine Seite geändert hat, gilt, und neue Einträge beider Seiten bleiben. Danach MUST genau eine wartende Änderung mit diesem Stand auf der gezogenen Version stehen und im selben Lauf gesendet werden. Bei Widerspruch oder fehlender Basis MUST es ein sichtbarer Konflikt bleiben; ein neuer Tag aus Apple Health oder mit Körpermaßen hat eine leere Basis.

#### Scenario: Assistent und Telefon am selben Tag
- **GIVEN** das Telefon hat am Ernährungstag (Version 3) offline den Eintrag „Banane“ hinzugefügt und der Assistent danach „Skyr“ (Version 4)
- **WHEN** das Telefon synchronisiert
- **THEN** enthält der Tag auf dem Server und in der App „Banane“ und „Skyr“, und es bleibt kein Konflikt

#### Scenario: Wasser von beiden Seiten
- **GIVEN** der Server hat 1.000 ml, das Telefon hat offline 250 ml hinzugefügt und der Assistent 500 ml
- **WHEN** das Telefon synchronisiert
- **THEN** stehen 1.750 ml am Tag

#### Scenario: Derselbe Eintrag verschieden geändert
- **GIVEN** das Telefon hat die Menge von „Skyr“ auf 150 g geändert und der Assistent auf 250 g
- **WHEN** das Telefon synchronisiert
- **THEN** erscheint der Tag in der Konfliktliste mit lokalem und Serverstand

#### Scenario: Tag aus Apple Health auf zwei Geräten neu
- **GIVEN** auf dem Server liegt für heute der Schlaf aus Apple Health, und ein zweites Gerät hat den Tag offline nur mit dem Ruhepuls angelegt
- **WHEN** es synchronisiert
- **THEN** hat der Tag auf dem Server und in der App beide Werte, und es bleibt kein Konflikt

#### Scenario: Neuer Tag aus Apple Health mit verschiedenen Werten
- **GIVEN** auf dem Server liegen für heute 455 Minuten Schlaf, und ein zweites Gerät hat den Tag offline mit 440 Minuten angelegt
- **WHEN** es synchronisiert
- **THEN** erscheint der Tag in der Konfliktliste mit lokalem und Serverstand
