## ADDED Requirements

### Requirement: Nächstes Training und Aktionen bei Pause

Die Suche nach dem nächsten geplanten Training MUST Pausentage nicht auf ihre 60 Tage anrechnen, in der App und über `get_training_today`. In der Reihenfolge MUST das Kontext-Sheet der Heute-Karte nach einem heute beendeten Training auch an einem Pausentag dieselben Aktionen bieten wie ihr Menü „…“.

#### Scenario: Lange Pause
- **GIVEN** ein Rhythmus mit täglichem Push und eine Pause von heute an für 90 Tage
- **WHEN** der Nutzer den Trainings-Tab öffnet oder der Assistent `get_training_today` aufruft
- **THEN** nennen beide Push am ersten Tag nach der Pause als nächstes Training

#### Scenario: Grenze ohne Pause
- **GIVEN** kein Tag liegt in einer Pause
- **WHEN** das nächste geplante Training 60 oder 61 Tage nach heute liegt
- **THEN** wird es an Tag 60 genannt und an Tag 61 nicht

#### Scenario: Trotz Pause trainiert in der Reihenfolge
- **GIVEN** die Reihenfolge A, B, C, heute ist Pause und A wurde heute beendet
- **WHEN** der Nutzer die Heute-Karte lange drückt oder die VoiceOver-Aktion „Tagesaktionen“ wählt
- **THEN** bietet das Kontext-Sheet „Überspringen“, „Als Nächstes festlegen…“, „Pause ändern…“ und „Pause beenden“, und „Pause beenden“ beendet die Pause
