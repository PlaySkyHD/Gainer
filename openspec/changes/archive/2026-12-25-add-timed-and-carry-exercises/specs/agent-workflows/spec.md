## MODIFIED Requirements

### Requirement: Satzvollständigkeit je Übungstyp in Mobile-Regeln prüfen
`.agents/instructions/mobile.instructions.md`, Abschnitt „Aufbau“, SHALL direkt nach der Vorwert-Regel verlangen, dass Verhalten, das an einem vollständigen Satz hängt (Haken, Statusfeld, Pausenvorwahl, „Als Nächstes“), für jeden `ExerciseKind` gegen `isSetRecorded` in `lib/domain/models/training/workout_rules.dart` geprüft wird. Die Regel SHALL nennen, welche Typen schon mit Wdh. oder Dauer vollständig sind und was `carry` braucht, und SHALL der Vorwert-Regel nicht widersprechen.

#### Scenario: Feature knüpft eine Anzeige an den vollständigen Satz
- **GIVEN** ein Feature zeigt eine Aktion in der Satzzeile nur bei unvollständigem Satz
- **WHEN** der Agent den Regelpunkt befolgt
- **THEN** prüft er die Aktion für jeden Typ, auch `duration`, `durationLoaded` und `carry`, gegen `isSetRecorded`
- **AND** berücksichtigt, dass `bodyweightLoaded` und `bodyweightOnly` schon mit Wdh. vollständig sind und ein vollständiger `bodyweightLoaded`-Satz im leeren Kg-Feld noch einen Gewichts-Platzhalter zeigen kann

#### Scenario: Regel ist auffindbar
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'isSetRecorded' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** trifft es genau den Regelpunkt im Abschnitt „Aufbau“ direkt nach der Vorwert-Regel
