## ADDED Requirements

### Requirement: Wochenserie in der Rückschau

In einer Woche mit Wochenziel SHALL der Abschnitt Training als letzte Zeile „Wochenziel in Folge“ mit der Serie bis zu ihrem Ende zeigen, ab 2 Wochen („6 Wochen“). Eine Woche unter dem Ziel mit Pausentag MUST dort „Pause“ nennen, ab 2 Wochen „Pause · 6 Wochen“. Die Sätze der Zusammenfassung und geteilte Seiten MUST NOT Serie oder Pause nennen.

#### Scenario: Serie bis zu einer alten Woche
- **GIVEN** acht erreichte Wochen in Folge
- **WHEN** der Nutzer drei Wochen zurückblättert
- **THEN** steht dort „Wochenziel in Folge“ mit „5 Wochen“

#### Scenario: Pausierte Woche ohne Training
- **GIVEN** eine Woche mit Ernährungsdaten, ohne Training, ganz in einer Pause, davor sechs erreichte Wochen
- **WHEN** der Nutzer sie öffnet
- **THEN** zeigt der Abschnitt Training „Pause · 6 Wochen“ statt „Keine Daten“

## MODIFIED Requirements

### Requirement: Training der Woche

Training MUST Trainingstage (Tage mit mindestens einem beendeten Krafttraining), das am Ende der Woche gültige Wochenziel, Trainings, Sätze und Volumen ohne Aufwärmsätze wie der Verlauf liefern. Die Volumen-Änderung MUST (Woche − Vorwoche) / Vorwoche × 100 auf ganze % kaufmännisch sein, ohne Vorwochenvolumen keine. Neue Rekorde MUST Rekordereignisse der Woche mit früherem Wert derselben Art sein, je Übung und Art der höchste, nach Übungsname sortiert.

#### Scenario: Erste Ausführung ist kein Rekord
- **GIVEN** eine Übung, die in dieser Woche zum ersten Mal trainiert wird
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** zählt sie nicht als neuer Rekord

#### Scenario: Gleichstand ist kein Rekord
- **GIVEN** in dieser Woche dasselbe Höchstgewicht wie der bisherige Bestwert
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** entsteht kein neuer Rekord für das Höchstgewicht

#### Scenario: Vorwoche ohne Volumen
- **GIVEN** die Vorwoche ohne Training
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** hat das Training keine Volumen-Änderung
