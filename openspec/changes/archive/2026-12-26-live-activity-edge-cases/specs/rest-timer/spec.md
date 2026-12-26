## ADDED Requirements

### Requirement: Pause erst nach gespeichertem Satz
Der Pausentimer SHALL einen Satz erst nach dessen Speichern übernehmen: Scheitert das Speichern, MUST NOT eine Pause starten oder eine Benachrichtigung geplant werden. „Timer automatisch starten“ und die Pausenvorgaben MUST auch für den ersten Satz nach einem App-Start gelten. Eine erreichte Zielzeit MUST die Live Activity als abgelaufen zeigen, auch wenn die App angehalten war.

#### Scenario: Speichern scheitert
- **GIVEN** ein laufendes Training mit „Timer automatisch starten“
- **WHEN** der Nutzer einen Satz in der App, auf der Uhr oder auf der Live Activity abhakt und das Speichern scheitert
- **THEN** startet keine Pause und keine Benachrichtigung ist geplant
- **AND** „Erneut versuchen“ speichert den Satz, ohne eine Pause nachzuholen

#### Scenario: Speichern gelingt
- **GIVEN** ein laufendes Training mit „Timer automatisch starten“
- **WHEN** der abgehakte Satz gespeichert ist
- **THEN** startet die Pause mit der Vorgabe seiner Satzart

#### Scenario: Erster Satz nach dem App-Start
- **GIVEN** „Timer automatisch starten“ ist an, die Pausenvorgabe „Normal“ ist geändert und die Live Activity ist abgeschaltet
- **WHEN** direkt nach einem App-Start der erste Befehl der Uhr einen Arbeitssatz erfasst
- **THEN** startet die Pause mit der geänderten Vorgabe

#### Scenario: Pause läuft bei angehaltener App ab
- **GIVEN** eine laufende Pause und eine von iOS angehaltene App
- **WHEN** die App nach der Zielzeit weiterläuft
- **THEN** zeigt die Live Activity die Pause als abgelaufen
- **AND** lehnt iOS ein Update ab, weil die Zielzeit währenddessen erreicht wurde, folgt der aktuelle Stand ohne Wartezeit
