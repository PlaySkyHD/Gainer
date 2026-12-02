## MODIFIED Requirements

### Requirement: Abgesicherte Geräteübergabe

Das Schreibgerät SHALL seine Schreibrechte an eine andere eigene Installation übergeben können, nachdem es alle offenen Änderungen gesendet hat. Der Server MUST die Übergabe an Konto, Quelle und bestätigte Revision binden, einen Einmalcode ausgeben, sie nach 15 Minuten verfallen lassen und währenddessen Mutationen ablehnen. Das Ziel MUST registriert sein und bis zur gesperrten Revision gelesen haben. Ein ungültiger Code DARF keinen Wechsel auslösen. Lokale Daten bleiben erhalten. In der App heißt das Schreibgerät „aktives Gerät“ und das Übergabepaket „Wechselcode“; die technischen Einzelfelder stehen unter „Erweitert“.

#### Scenario: Übergabe gelingt
- **GIVEN** das alte iPhone ist Schreibgerät und hat keine offenen Änderungen
- **WHEN** der Nutzer dort „Dieses Gerät ablösen“ wählt und auf dem neuen iPhone den Wechselcode einfügt und den Gerätewechsel bestätigt
- **THEN** ist nur noch das neue iPhone Schreibgerät, und beide behalten ihre lokalen Daten

#### Scenario: Server hat sich geändert
- **GIVEN** zwischen Bestätigung der Revision und Beginn der Übergabe kam eine Änderung an
- **WHEN** die Quelle die Übergabe beginnt
- **THEN** lehnt der Server mit `stale_revision` ab und die Quelle bleibt Schreibgerät

#### Scenario: Abbruch, Ablauf oder verlorene Antwort
- **GIVEN** eine Übergabe ist begonnen
- **WHEN** die Quelle sie abbricht, sie abläuft oder die Antwort auf den Abschluss verloren geht
- **THEN** bleibt ohne Abschluss die Quelle Schreibgerät, ein wiederholter erfolgreicher Abschluss desselben Ziels ist idempotent und kein fremdes Gerät erhält Schreibrechte

#### Scenario: Abschluss nach Absturz
- **GIVEN** der Server hat den Abschluss angewendet und die App wurde vor der Antwort beendet
- **WHEN** die App aus ihrem geschützten Übergabe-Datensatz im Keychain neu startet
- **THEN** gleicht sie denselben Abschluss ab, erlaubt erst danach Schreibzugriffe und erzeugt keine zweite Übernahme
