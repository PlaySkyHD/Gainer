## MODIFIED Requirements

### Requirement: Schließen setzt zurück

„Pause beenden“ (X in der Leiste oder tonale Taste „Pause beenden“ in der großen Ansicht) MUST den Timer beenden; im Bereit- oder Ablaufzustand beendet auch das X der großen Ansicht. Bei laufender oder angehaltener Pause schließt die große Ansicht nur über Minimieren oder Wischen, und die Pause läuft weiter. Beim erneuten Öffnen SHALL die Vorgabe der aktuellen Pausenart im Bereit-Zustand bereitstehen, nicht die alte Restzeit.

#### Scenario: Nach X erneut öffnen
- **GIVEN** die Vorgabe Normal ist 3:00 und ein mit „Normal“ gestarteter Timer hat 1:00 Restzeit
- **WHEN** der Nutzer „Pause beenden“ tippt und die Timeransicht später erneut öffnet
- **THEN** stehen 3:00 im Bereit-Zustand bereit und eine eventuell geplante Ablaufbenachrichtigung ist entfernt

#### Scenario: Große Ansicht minimieren
- **GIVEN** eine laufende Pause mit 1:20 Restzeit und offener großer Ansicht
- **WHEN** der Nutzer den Pfeil nach unten tippt
- **THEN** schließt die große Ansicht, die Leiste zeigt weiter die Restzeit und die Ablaufbenachrichtigung bleibt geplant

### Requirement: Timer automatisch starten

Ist „Timer automatisch starten“ eingeschaltet, SHALL der Timer mit der Vorgabe der vorgewählten Pausenart starten, sobald im aktiven Training ein Satz vollständig erfasst wird und kein Timer läuft oder pausiert ist. Die Einstellung MUST standardmäßig aus sein.

#### Scenario: Satz erfasst mit Automatik
- **GIVEN** „Timer automatisch starten“ ist an, die Vorgabe Normal ist 2:00 und kein Timer läuft
- **WHEN** der Nutzer Gewicht und Wiederholungen eines Arbeitssatzes einträgt
- **THEN** läuft der Timer mit 2:00

#### Scenario: Laufender Timer bleibt
- **GIVEN** „Timer automatisch starten“ ist an und ein Timer läuft mit 0:40 Restzeit
- **WHEN** der Nutzer einen weiteren Satz erfasst
- **THEN** läuft der Timer unverändert weiter

## ADDED Requirements

### Requirement: Zwei Pausenvorgaben

Die App SHALL zwei globale Pausenvorgaben führen: Aufwärmen (Standard 2:00) und Normal (Standard 3:00), je 5 Sekunden bis 30 Minuten. Sie gelten für alle Übungen und Pläne, sind über den Sync auf allen Geräten des Kontos gleich und MUST ohne gespeicherten Wert die Standardwerte zeigen. Sie sind Vorgaben, keine Messung absolvierter Pausen.

#### Scenario: Neues Konto
- **GIVEN** ein Konto ohne gespeicherte Pausenvorgaben
- **WHEN** der Nutzer die große Timeransicht öffnet
- **THEN** zeigen die Schnellstarts „Aufwärmen · 2:00“ und „Normal · 3:00“, und es wartet keine Änderung im Sync

### Requirement: Schnellstarts Aufwärmen und Normal

Die große Timeransicht SHALL, solange keine Pause läuft, über den freien Shortcuts eine eigene Gruppe mit „Aufwärmen · M:SS“ und „Normal · M:SS“ mit der jeweils aktuellen Vorgabe zeigen. Ein Tipp MUST sofort eine Pause mit dieser Vorgabe starten, ohne dass ein Satz erfasst sein muss und ohne Workout-Sätze anzulegen. Angehalten ersetzt ein Tipp die Pause. Die Beschriftungen bleiben auch bei gleicher Dauer verschieden; die Shortcuts bleiben unabhängig.

#### Scenario: Aufwärmpause ohne Satz
- **GIVEN** die Vorgaben 2:00 und 3:00 und kein Satz ist erfasst
- **WHEN** der Nutzer „Aufwärmen · 2:00“ tippt
- **THEN** läuft eine Pause mit 2:00, und das Training enthält keinen neuen Satz

#### Scenario: Normale Pause
- **GIVEN** die Vorgabe Normal ist 3:00
- **WHEN** der Nutzer „Normal · 3:00“ tippt
- **THEN** läuft eine Pause mit 3:00

#### Scenario: Während der Pause ausgeblendet
- **GIVEN** eine laufende Pause und die große Ansicht ist offen
- **WHEN** der Nutzer die Ansicht betrachtet
- **THEN** sind weder die Schnellstarts noch die Shortcuts sichtbar

#### Scenario: Große Schrift
- **GIVEN** die Textgröße 1,3 oder 2
- **WHEN** der Nutzer die große Ansicht im Bereit-Zustand öffnet
- **THEN** stehen die beiden Schnellstarts untereinander, jeder mindestens 44 pt hoch, VoiceOver nennt Art und Dauer, und nichts läuft über

### Requirement: Pausenzeiten bearbeiten

Das Sheet „Timer bearbeiten“ SHALL vor der Shortcut-Verwaltung eine Gruppe „Pausenzeiten“ mit je einer Zeile Aufwärmen und Normal (M:SS) zeigen; Antippen öffnet die Dauerwahl im selben Sheet. „Speichern“ MUST die Werte lokal sofort speichern und zum Sync vormerken, „Abbrechen“ verwirft den Entwurf. Der Hinweis lautet „Gilt auf allen Geräten. Änderungen am laufenden Timer gelten nur für diese Pause.“ Ein Fehler lässt den Entwurf mit Wiederholen stehen.

#### Scenario: Offline ändern
- **GIVEN** das Gerät ist offline und die Vorgaben sind 2:00 und 3:00
- **WHEN** der Nutzer Aufwärmen auf 1:30 stellt und „Speichern“ tippt
- **THEN** zeigt der Schnellstart „Aufwärmen · 1:30“, die Gruppe weist die Änderung als noch nicht synchronisiert aus, und nach einem Neustart ist 1:30 weiter gespeichert

#### Scenario: Abbrechen
- **GIVEN** der Nutzer hat im Editor Normal auf 4:00 gestellt
- **WHEN** er „Abbrechen“ tippt
- **THEN** bleibt die Vorgabe Normal unverändert, und keine Änderung wartet im Sync

### Requirement: Pausenkontext und Vorgabe

Der Timer SHALL die nächste Pausenart lokal mit dem Timerzustand führen: zuletzt bewusst gewählter Schnellstart oder zuletzt neu erfasste Satzart, sonst Normal. Im Bereit-Zustand MUST die Vorgabe dieser Art bereitstehen. ±15 s und Shortcuts gelten nur für die eine Pause. Eine geänderte Vorgabe, auch aus dem Sync, MUST eine laufende, angehaltene oder abgelaufene Pause samt Benachrichtigung unverändert lassen. Alte gespeicherte Timerzustände ohne Pausenart laden als Normal.

#### Scenario: Verlängerung gilt nur einmal
- **GIVEN** die Vorgabe Normal ist 3:00 und der Nutzer startet „Normal“ und tippt +15 s
- **WHEN** die Pause endet und er die Timeransicht wieder öffnet
- **THEN** stehen wieder 3:00 bereit

#### Scenario: Sync während der Pause
- **GIVEN** eine laufende Pause mit 1:10 Restzeit nach „Normal · 3:00“
- **WHEN** der Sync die Vorgabe Normal auf 4:00 ändert
- **THEN** läuft die Pause mit unveränderter Restzeit und Benachrichtigung weiter, und nach ihrem Ende stehen 4:00 bereit

#### Scenario: Alter Timerzustand
- **GIVEN** ein vor dem Update gespeicherter laufender Timer ohne Pausenart
- **WHEN** die App neu startet
- **THEN** läuft die Pause unverändert weiter, und danach steht die Vorgabe Normal bereit
