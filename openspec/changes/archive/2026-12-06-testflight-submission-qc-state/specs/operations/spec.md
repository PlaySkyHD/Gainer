## ADDED Requirements

### Requirement: Beta-Einreichung bei bereits eingereichtem Build

Antwortet App Store Connect auf die Beta-Einreichung mit HTTP 422 und einem Fehler-Code, der auf `INVALID_QC_STATE` endet, MUST das Skript wie bei 409 prüfen, ob für den Build eine Einreichung besteht; besteht sie, gilt das als Erfolg. Ohne Einreichung und bei 422 mit anderem Code MUST es mit Status und Code fehlschlagen.

#### Scenario: 422 bei bestehender Einreichung
- **GIVEN** für den Build besteht schon eine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 422 `ENTITY_UNPROCESSABLE.INVALID_QC_STATE` beantwortet
- **THEN** endet der Lauf grün mit „already submitted“

#### Scenario: 422 ohne Einreichung
- **GIVEN** für den Build besteht keine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 422 `ENTITY_UNPROCESSABLE.INVALID_QC_STATE` beantwortet
- **THEN** schlägt der Lauf fehl und die Meldung nennt 422 und `INVALID_QC_STATE`

#### Scenario: 422 mit anderem Code
- **GIVEN** App Store Connect beantwortet die Einreichung mit 422 und einem Code, der nicht auf `INVALID_QC_STATE` endet
- **WHEN** das Skript die Antwort auswertet
- **THEN** schlägt der Lauf ohne Prüfung einer bestehenden Einreichung fehl und nennt Status und Code
