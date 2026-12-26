# offline-sync Specification Delta

## MODIFIED Requirements

### Requirement: Neuer Wassertag auf zwei Geräten

Hat ein Gerät einen Wassertag offline angelegt, den der Server inzwischen von einem anderen Gerät oder vom Assistenten kennt, MUST die App die eigenen Zugaben zur Servermenge addieren, höchstens bis 10.000 ml. Hat der Nutzer die Menge offline gesetzt statt addiert, MUST die gesetzte Menge gelten. Bis der Server die eigene Änderung bestätigt, MUST das für jeden weiteren fremden Stand gelten, auch unter anderer ID. Ein Konflikt MUST NOT entstehen.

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

#### Scenario: Assistent hat den Tag mehrmals geändert
- **GIVEN** der Assistent hat für heute unter einer anderen ID erst 500 ml und danach 800 ml eingetragen, und der Nutzer hat auf dem Telefon den neuen Tag offline auf 300 ml gesetzt
- **WHEN** das Telefon beide Stände in einem Lauf zieht
- **THEN** stehen 300 ml auf dem Server und in der App, und es bleibt kein Konflikt

#### Scenario: Zugabe nach einem höheren Zwischenstand
- **GIVEN** der Assistent hat für heute unter einer anderen ID erst 9.900 ml und danach 500 ml eingetragen, und das Telefon hat den Tag offline mit 250 ml angelegt
- **WHEN** das Telefon beide Stände in einem Lauf zieht
- **THEN** stehen 750 ml auf dem Server und in der App, und es bleibt kein Konflikt
