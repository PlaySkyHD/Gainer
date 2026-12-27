## MODIFIED Requirements

### Requirement: Fremde Änderungen zusammenführen

Zieht die App eine fremde Änderung einer Ressource mit wartenden Änderungen, SHALL sie Basis, eigenen und neuen Serverstand zusammenführen: Was nur eine Seite geändert hat, gilt, und neue Einträge beider Seiten bleiben. Danach MUST genau eine wartende Änderung mit diesem Stand auf der gezogenen Version stehen und im selben Lauf gesendet werden. Bei Widerspruch oder fehlender Basis MUST ein sichtbarer Konflikt bleiben; ein neuer Tag mit Health-Werten, Körpermaßen oder Wasser hat eine leere Basis.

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

## ADDED Requirements

### Requirement: Neuer Wassertag auf zwei Geräten

Hat ein Gerät einen Wassertag offline angelegt, den der Server inzwischen von einem anderen Gerät kennt, MUST die App die eigenen Zugaben zur Servermenge addieren, höchstens bis 10.000 ml. Hat der Nutzer die Menge offline gesetzt statt addiert, MUST die gesetzte Menge gelten. In beiden Fällen MUST NOT ein Konflikt entstehen.

#### Scenario: Zugaben auf beiden Geräten
- **GIVEN** der Server hat für heute 500 ml vom ersten Gerät, und ein zweites Gerät hat den Tag offline mit 250 ml angelegt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 750 ml auf dem Server und in der App, es wartet keine Änderung mehr, und es bleibt kein Konflikt

#### Scenario: Menge offline gesetzt
- **GIVEN** der Server hat für heute 500 ml vom ersten Gerät, und der Nutzer hat auf einem zweiten Gerät den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Summe über der Obergrenze
- **GIVEN** der Server hat für heute 9.900 ml vom ersten Gerät, und ein zweites Gerät hat den Tag offline mit 250 ml angelegt
- **WHEN** das zweite Gerät synchronisiert
- **THEN** stehen 10.000 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Erstes Gerät hat mehrmals geschrieben
- **GIVEN** der Server hat für heute erst 300 ml und danach 800 ml vom ersten Gerät, und der Nutzer hat auf einem zweiten Gerät den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das zweite Gerät beide Stände in einem Lauf zieht
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt
