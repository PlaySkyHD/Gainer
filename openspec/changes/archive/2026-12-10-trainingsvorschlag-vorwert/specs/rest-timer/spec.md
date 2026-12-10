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
