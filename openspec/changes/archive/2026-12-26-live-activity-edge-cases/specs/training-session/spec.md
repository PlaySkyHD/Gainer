## ADDED Requirements

### Requirement: Gleichzeitige Befehle von Uhr und Karte
Während „Satz erledigt“ für einen Satz läuft, MUST NOT „−“ und „+“ der Live-Aktivität dessen Werte ändern. Während das iPhone ein Training beendet, MUST ein Befehl von Uhr oder Live-Aktivität warten; danach ändert er nichts, und das Training bleibt beendet. Ein vorher gespeicherter Satz MUST erhalten bleiben.

#### Scenario: Anpassen während „Satz erledigt“
- **GIVEN** „Satz erledigt“ läuft für den gezeigten Satz
- **WHEN** der Nutzer „−“ oder „+“ dieses Satzes antippt
- **THEN** bleiben dessen Werte unverändert
- **AND** nach dem Ende des Befehls wirken „−“ und „+“ wieder

#### Scenario: Befehl während des Beendens
- **GIVEN** das iPhone beendet gerade ein Training mit einem gespeicherten Satz
- **WHEN** „Satz erledigt“ der Uhr für einen weiteren Satz eintrifft
- **THEN** wartet der Befehl und ändert danach nichts
- **AND** das Training bleibt beendet und der gespeicherte Satz erhalten

### Requirement: Übungen im laufenden Training zusammenführen
Führt der Nutzer im laufenden Training Übungen zusammen, MUST der offene Trainingsscreen Training und Vorwerte sofort zum neuen Stand zeigen und spätere Eingaben unter der Zielübung speichern. Uhr und Live-Aktivität MUST dieselben Vorwerte nennen.

#### Scenario: Übung mit Vorwerten der Zielübung
- **GIVEN** ein laufendes Training mit Übung A und ein jüngeres früheres Training mit Übung B
- **WHEN** der Nutzer A aus dem Trainingsscreen in B zusammenführt
- **THEN** zeigen Trainingsscreen, Uhr und Live-Aktivität die Vorwerte von B
- **AND** eine spätere Eingabe steht unter B

#### Scenario: Ungespeicherte Eingabe beim Zusammenführen
- **GIVEN** das Speichern einer Eingabe unter A ist gescheitert
- **WHEN** der Nutzer A in B zusammenführt
- **THEN** bleibt die Eingabe erhalten und wird unter B gespeichert

### Requirement: Start nach dem Entsperren fortsetzen
Startet iOS die App bei gesperrtem iPhone, MUST sie nach dem Entsperren die Sitzung lesen, auch wenn die Systemmeldung über den entsperrten Schlüsselbund ausbleibt; spätestens die Rückkehr in den Vordergrund MUST den Start fortsetzen.

#### Scenario: Systemmeldung bleibt aus
- **GIVEN** iOS hat die App bei gesperrtem iPhone gestartet
- **WHEN** der Nutzer entsperrt, die Systemmeldung ausbleibt und die App in den Vordergrund kommt
- **THEN** liest die App die Sitzung und setzt den Start genau einmal fort
