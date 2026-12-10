## ADDED Requirements

### Requirement: Trainingsvorgaben im Konto

Neben den Pausenvorgaben SHALL das Konto die Trainingsvorgaben „Vorschläge als Vorwerte“ und „Vorschlag-Hinweis anzeigen“ führen, beide standardmäßig an. Sie werden wie die Pausenvorgaben gespeichert und synchronisiert. Ohne gespeicherten Stand gelten beide als an. Eine Änderung MUST nur die genannten Werte ändern; ein Schreiben nur der Pausenvorgaben, etwa von einer älteren App, MUST beide unverändert lassen.

#### Scenario: Ohne gespeicherten Stand
- **GIVEN** ein Konto ohne gespeicherte Pausen- und Trainingsvorgaben
- **WHEN** die App das Trainingsmenü zeigt oder der Server die Vorgaben liest
- **THEN** sind beide Schalter an, und es wartet keine Änderung im Sync

#### Scenario: Zweites Gerät
- **GIVEN** der Nutzer schaltet auf dem Telefon „Vorschlag-Hinweis anzeigen“ aus
- **WHEN** ein zweites Gerät desselben Kontos synchronisiert oder die App neu startet
- **THEN** ist der Schalter dort ebenfalls aus, und „Vorschläge als Vorwerte“ bleibt an

#### Scenario: Ältere App ändert nur Pausen
- **GIVEN** „Vorschläge als Vorwerte“ ist aus gespeichert
- **WHEN** eine App mit Protokoll 12 nur die normale Pause auf 240 Sekunden ändert
- **THEN** speichert der Server 240 Sekunden, und „Vorschläge als Vorwerte“ bleibt aus

## MODIFIED Requirements

### Requirement: Als Nächstes in der Pausenleiste

Rechts neben dem Countdown SHALL die Kennung „Als Nächstes“ über Übung und Satz und den Werten („95 kg × 8“) stehen: eingetragene Werte, sonst die angezeigten Platzhalter des Satzes (Vorschlag oder Vorwert). Ab Textgröße 1,3 steht „Als Nächstes · Übung · Satz“ ohne Werte als Zeile unter dem Countdown. VoiceOver liest es als ein Element.

#### Scenario: Als Nächstes neben der Restzeit
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Kniebeuge Satz 2 mit Vorwert 95 kg × 8, Textgröße unter 1,3
- **WHEN** die Pausenleiste erscheint
- **THEN** steht rechts neben „1:24“ die Kennung „ALS NÄCHSTES“ über „Kniebeuge · Satz 2“ und „95 kg × 8“, und VoiceOver liest „Als Nächstes: Kniebeuge, Satz 2, 95 Kilogramm mal 8“

#### Scenario: Als Nächstes bei großer Schrift
- **GIVEN** dieselbe Pause bei Textgröße 1,3 oder größer
- **WHEN** die Pausenleiste erscheint
- **THEN** steht „Als Nächstes · Kniebeuge · Satz 2“ unter der Restzeit ohne Gewicht und Wiederholungen, und nichts läuft über

#### Scenario: Als Nächstes bei aktivem Vorschlag
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Bankdrücken Satz 1 mit dem Vorschlag 92,5 kg × 6, die letzte Einheit war 90 kg × 12
- **WHEN** die Pausenleiste erscheint
- **THEN** steht dort „92,5 kg × 6“, nicht „90 kg × 12“
