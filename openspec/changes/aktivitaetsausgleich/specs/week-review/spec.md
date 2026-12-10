## MODIFIED Requirements

### Requirement: Ernährung der Woche

Ernährung MUST erfasste Tage von 7, Ø kcal, Ø Protein und die Tage mit getroffenem Kalorien- und Proteinziel liefern, jeweils von den erfassten Tagen mit Ziel. Das Tagesziel MUST wie beim Ernährungsdurchschnitt aus der gültigen Version, der Tagesart und dem Aktivitätsausgleich folgen, für Protein aus Version und Tagesart. Kalorien gelten bei |kcal − Ziel| ≤ 10 % als getroffen, Protein ab 90 % des Ziels, beide Grenzen inklusive.

#### Scenario: Grenzen
- **GIVEN** das Tagesziel 2.000 kcal und 150 g Protein, ein Tag mit 2.200 kcal und 135 g, ein Tag mit 1.800 kcal und 134,85 g
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist das Kalorienziel an 2 von 2 Tagen und das Proteinziel an 1 von 2 Tagen getroffen

#### Scenario: Ausgleich in der Woche
- **GIVEN** Ziel 2.000 kcal und 150 g Protein, Ausgleich an mit −200 kcal an einem Tag mit 1.600 kcal und 150 g
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** gilt an diesem Tag 1.800 kcal als Ziel, das Kalorienziel ist getroffen, und das Proteinziel bleibt 150 g
