## MODIFIED Requirements

### Requirement: Datengrundlage der Kennzahlen

Kennzahlen MUST ausschließlich aus nicht gelöschten, abgeschlossenen eigenen Trainings und deren erfassten Sätzen berechnet werden. Einträge des Blocks „Dehnen & Mobilität“ sind keine Sätze und MUST NOT in Volumen, Satz- und Wiederholungszahlen, Muskelvolumen, Rekorde, Vorwerte oder Alternativen einfließen. Aufwärmsätze werden standardmäßig ausgeschlossen, Dropsätze eingeschlossen; der Nutzer SHALL Aufwärmsätze per Einstellung einbeziehen können. Laufende Trainings fließen nicht ein.

#### Scenario: Aufwärmsätze ausgeschlossen
- **GIVEN** ein Training mit 1 Aufwärmsatz, 2 normalen Sätzen und 1 Dropsatz einer Übung
- **WHEN** die Satzanzahl mit Standardeinstellung berechnet wird
- **THEN** beträgt sie 3

#### Scenario: Gelöschtes Training
- **GIVEN** ein gelöschtes Training enthielt den bisher schwersten Satz
- **WHEN** Rekorde berechnet werden
- **THEN** wird dieser Satz nicht berücksichtigt

#### Scenario: Fremde Daten
- **GIVEN** Nutzer B besitzt Trainings mit derselben Basisübung
- **WHEN** Nutzer A seine Kennzahlen abruft
- **THEN** enthalten sie keine Sätze von Nutzer B

#### Scenario: Mobilitätseinträge ohne Wirkung auf Kennzahlen
- **GIVEN** ein abgeschlossenes Training mit zwei Sätzen Bankdrücken 60 kg × 10 und drei Mobilitätseinträgen
- **WHEN** Volumen, Satzanzahl und Muskelvolumen berechnet werden
- **THEN** sind sie gleich wie beim selben Training ohne Mobilitätseinträge
