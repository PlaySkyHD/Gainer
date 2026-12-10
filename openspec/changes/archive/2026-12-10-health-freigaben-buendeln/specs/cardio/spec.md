## MODIFIED Requirements

### Requirement: Ruhemessung mit der Apple Watch

Mit der Uhr als Quelle SHALL die HRV-Messung in Ruhe möglich sein. Der Ruhepuls MUST der Median der Live-Werte im Messfenster sein. Als HRV MUST die App den jüngsten Wert `heartRateVariabilitySDNN` aus Apple Health der letzten 24 h übernehmen und beim Start der Messung die gemeinsame Health-Anfrage stellen, falls diese noch etwas fragen würde. Gespeichert wird im bestehenden HRV-Feld des Check-ins.

#### Scenario: SDNN vorhanden
- **GIVEN** die Uhr als Quelle und in Apple Health ein SDNN-Wert von 48 ms von heute früh
- **WHEN** der Nutzer eine Messung mit Ruhepuls-Median 56 abschließt und speichert
- **THEN** enthält der Check-in Ruhepuls 56 und HRV 48

#### Scenario: Keine erneute Anfrage beim Start
- **GIVEN** die gemeinsame Health-Anfrage ist schon beantwortet, etwa im Check-in-Formular
- **WHEN** der Nutzer eine Ruhemessung mit der Uhr startet
- **THEN** stellt die App keine Anfrage, und die Messung beginnt sofort
