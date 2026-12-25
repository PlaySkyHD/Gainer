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

## MODIFIED Requirements

### Requirement: Fremde Änderungen zusammenführen

Zieht die App eine fremde Änderung einer Ressource mit wartenden Änderungen, SHALL sie Basis, eigenen und neuen Serverstand zusammenführen: Was nur eine Seite geändert hat, gilt, und neue Einträge beider Seiten bleiben. Danach MUST genau eine wartende Änderung mit diesem Stand auf der gezogenen Version stehen und im selben Lauf gesendet werden. Bei Widerspruch oder fehlender Basis MUST es ein sichtbarer Konflikt bleiben; ein neuer Tag aus Apple Health hat einen leeren Tag als Basis.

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
