## ADDED Requirements

### Requirement: Persönliche Daten

Jeder Nutzer SHALL höchstens ein synchronisiertes Profil mit Geburtsdatum, Größe (100 bis 250 cm, höchstens eine Nachkommastelle), Geschlecht für die Formeln (männlich oder weiblich), maximaler Herzfrequenz (100 bis 250 bpm), Ruhepuls (30 bis 120 bpm) und Gewichtseinheit (kg oder lb) haben. Jedes Feld MUST leer sein dürfen; ein Geburtsdatum MUST zwischen dem 01.01.1900 und heute in UTC+14 liegen. App und Server MUST Werte außerhalb der Grenzen ablehnen; die App prüft nur geänderte Felder.

#### Scenario: Anlegen, ändern und teilweise leeren
- **GIVEN** Nutzer A hat noch kein Profil
- **WHEN** er Größe 180,5 cm und Geschlecht weiblich speichert, danach die Größe auf 181 cm ändert und den Ruhepuls leert
- **THEN** hat das Profil 181 cm, weiblich und keinen Ruhepuls, die übrigen Felder sind unverändert
- **AND** sein zweites Gerät zeigt nach dem Sync dieselben Werte

#### Scenario: Ungültige Werte
- **WHEN** die App oder der Server eine Größe von 99 oder 251 cm, ein Geburtsdatum in der Zukunft, eine maximale Herzfrequenz von 99 oder 251 bpm oder einen Ruhepuls von 29 oder 121 bpm speichern soll
- **THEN** wird nichts gespeichert und das Feld als ungültig gemeldet

#### Scenario: Fehlende Pflichtangaben
- **GIVEN** das Profil hat nur die Größe
- **WHEN** die App die fehlenden Angaben für den Kalorienrechner bestimmt
- **THEN** sind es Geburtsdatum und Geschlecht

### Requirement: Persönliche Daten gezielt ändern und übernehmen

Das Profil SHALL als Sync-Ressource `UserProfile` unter einer je Konto festen ID laufen. Eine Änderung MUST genau die genannten Felder setzen, auch auf leer, und der Server MUST sich je Feld merken, dass es ausdrücklich gesetzt oder geleert wurde. Eine Übernahme von Werten, die bisher nur auf dem Gerät lagen, MUST nur Felder füllen, die leer und nie ausdrücklich gesetzt oder geleert wurden, und MUST nie einen Wert ersetzen.

#### Scenario: Bewusst geleert bleibt leer
- **GIVEN** Nutzer A hat den Ruhepuls im Profil geleert
- **WHEN** ein bisher offline gewesenes Gerät seine lokal gespeicherten Werte übernimmt, darunter einen Ruhepuls
- **THEN** bleibt der Ruhepuls leer, und nur leere, nie gesetzte Felder werden gefüllt

#### Scenario: Zwei Geräte übernehmen gleichzeitig
- **GIVEN** zwei Geräte von Nutzer A übernehmen unterschiedliche lokale Werte, beide ohne bekanntes Profil
- **WHEN** beide synchronisieren
- **THEN** behält das Profil die Werte des ersten Geräts, das zweite füllt nur noch leere Felder, und eine Wiederholung ändert nichts

#### Scenario: Änderung eines anderen Felds
- **GIVEN** das Profil ist leer
- **WHEN** der Nutzer nur die Größe speichert und danach ein Gerät Geschlecht und Größe übernimmt
- **THEN** bleibt die Größe des Nutzers, und das Geschlecht wird gefüllt

### Requirement: Persönliche Daten gehören dem Konto

Kein Nutzer DARF ein fremdes Profil lesen oder ändern. Account-Export und Kontolöschung MUST das Profil einschließen.

#### Scenario: Export und Löschung
- **GIVEN** Nutzer A und Nutzer B haben je ein Profil
- **WHEN** Nutzer A seine Daten exportiert und danach sein Konto gelöscht wird
- **THEN** enthält der Export sein Profil, nach der Löschung ist es entfernt und das Profil von Nutzer B unverändert

#### Scenario: Fremde Profil-ID
- **GIVEN** Nutzer A hat ein Profil
- **WHEN** Nutzer B eine Änderung mit der Profil-ID von A sendet
- **THEN** lehnt der Server ab, und das Profil von A bleibt unverändert
