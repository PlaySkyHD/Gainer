# Spec Delta

## ADDED Requirements

### Requirement: Wochenrückschau über MCP

Der MCP-Server SHALL das Lesetool `get_week_review` mit optionalem `weekStart` anbieten: ohne Angabe die letzte abgeschlossene Woche in Europe/Berlin. Ein `weekStart`, der kein Montag ist oder dessen Woche noch nicht abgeschlossen ist, MUST einen Tool-Fehler ergeben. Es MUST Kennzahlen, Sätze und Version `week-review-v1` wie die App liefern, Cardio ohne Wochenziel, nur aus Daten des angemeldeten Nutzers.

#### Scenario: Letzte Woche
- **GIVEN** Nutzer A hat in der Vorwoche zwei Trainings, Nutzer B eigene Trainings in derselben Woche
- **WHEN** die verbundene App von Nutzer A `get_week_review` ohne Parameter aufruft
- **THEN** liefert es die Vorwoche mit zwei Trainings und ohne Werte von B

#### Scenario: Kein Montag oder laufende Woche
- **GIVEN** ein `weekStart` an einem Mittwoch oder der Montag der laufenden Woche
- **WHEN** die verbundene App `get_week_review` aufruft
- **THEN** antwortet das Tool mit einem Fehler
