## MODIFIED Requirements

### Requirement: Zielvergleich

Gilt ein Zielplan, SHALL die App das Kalorienziel des jeweiligen Tages einschließlich Aktivitätsausgleich verwenden und die erfassten Tage mit |kcal − Ziel| ≤ 10 % des Ziels als „im Zielbereich“ zählen (Grenze inklusive). Ohne Zielplan MUST der Vergleich ausgeblendet sein.

#### Scenario: Grenzen im Arbeitsbeispiel
- **GIVEN** das Ziel 2.300 kcal und das Arbeitsbeispiel 7 Tage
- **WHEN** die App vergleicht
- **THEN** zeigt sie „Ziel Ø 2.300 kcal“ und „3 von 5 Tagen im Zielbereich ±10 %“ (2.300 exakt, 2.530 = +10 % und 2.070 = −10 % zählen; 2.000 und 1.900 nicht)

#### Scenario: Zielwechsel im Zeitraum
- **GIVEN** Ziel 2.000 kcal bis 15.10. und 2.500 kcal ab 16.10.; erfasst sind 15.10. und 16.10. je mit 2.000 kcal
- **WHEN** die App vergleicht
- **THEN** ist Ø Ziel 2.250 kcal und 1 von 2 Tagen im Zielbereich

#### Scenario: Tag mit Aktivitätsausgleich
- **GIVEN** Ziel 2.000 kcal, Ausgleich an mit +250 kcal am 16.10., erfasst sind 2.450 kcal am 16.10.
- **WHEN** die App vergleicht
- **THEN** gilt 2.250 kcal als Ziel des 16.10., und der Tag liegt im Zielbereich
