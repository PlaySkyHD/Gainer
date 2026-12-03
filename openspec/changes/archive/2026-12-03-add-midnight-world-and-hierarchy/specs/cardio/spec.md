## MODIFIED Requirements

### Requirement: Zonenstatus ohne Farbe allein

Der Zonenstatus in der Live-Ansicht und in der Live Activity MUST ohne Farbe erkennbar sein: „Im Zielbereich“ mit Haken in Textfarbe, „Zu hoch“ mit ↑ in Rot, „Zu niedrig“ mit ↓ in Stahlblau, jeweils mit dem Wort. Ohne Puls steht nur „Kein Signal“ bzw. „Kein Gurt“ in Sekundärtext. VoiceOver SHALL Puls und Wort lesen, nicht das Symbol. Unter dem Puls SHALL ein Zonenbalken Zielband und Puls als Zeiger zeigen; VoiceOver liest ihn nicht.

#### Scenario: Zu hoch
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls auf 150 steigt
- **THEN** steht unter der Pulszahl „Zu hoch“ mit ↑ in Rot
- **AND** VoiceOver liest „150 bpm, Zu hoch“

#### Scenario: Im Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls bei 130 liegt
- **THEN** steht „Im Zielbereich“ mit Haken in Textfarbe, ohne Grün

#### Scenario: Ohne Farbe unterscheidbar
- **GIVEN** „Farbfilter: Graustufen“ ist in den iOS-Bedienungshilfen an
- **WHEN** der Puls aus dem Zielbereich nach oben bzw. unten wandert
- **THEN** unterscheiden ↑ und ↓ sowie die Wörter „Zu hoch“ und „Zu niedrig“ die beiden Zustände

#### Scenario: Live Activity
- **GIVEN** eine laufende Einheit mit Live Activity und Zielbereich 125–140
- **WHEN** der Puls auf 115 fällt
- **THEN** zeigt die Live Activity „Zu niedrig“ mit ↓ in Stahlblau

#### Scenario: Zonenbalken unter dem Puls
- **GIVEN** eine laufende Einheit mit Zielbereich 120–140
- **WHEN** der Puls bei 152 liegt
- **THEN** zeigt unter der Pulszahl ein Balken von 100 bis 160 bpm das Zielband mit „120“ und „140“ an den Kanten und einen Zeiger rechts vom Band
- **AND** liest VoiceOver weiter „152 bpm, Zu hoch“ ohne den Balken

#### Scenario: Puls weit außerhalb oder ohne Puls
- **GIVEN** eine laufende Einheit mit Zielbereich 120–140
- **WHEN** der Puls auf 175 steigt bzw. der Gurt kein Signal liefert
- **THEN** steht der Zeiger am rechten Rand mit Pfeil nach außen bzw. zeigt der Balken nur das Zielband ohne Zeiger

#### Scenario: Statusfarben der gewählten Farbwelt
- **GIVEN** die Farbwelt Mitternacht und der Dunkelmodus sind aktiv
- **WHEN** der Puls im Zielbereich liegt
- **THEN** steht „Im Zielbereich“ in der Textfarbe von Mitternacht, und die laufende Dauer steht als Live-Wert in Mint

## ADDED Requirements

### Requirement: Lebendiges Puls-Panel

Das Puls-Panel der Live-Ansicht SHALL ihre Jetzt-Karte sein: Kicker „PULS“ über der Pulszahl, das Zielband im Zonenbalken in Signalfarbe (hell und mit „Kontrast erhöhen“ mit Tintenkontur) und in Mitternacht dunkel der eine Glow des Screens. Liegt der Puls außerhalb des Zielbereichs, MUST die Pulszahl und die Panelkante in Warnfarbe stehen; Symbol und Wort des Zonenstatus bleiben wie bisher, damit der Zustand ohne Farbe erkennbar ist. Das Panel hat keine Signaltaste.

#### Scenario: Puls über dem Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls auf 150 steigt
- **THEN** stehen „150“ und die Kante des Puls-Panels in Warnfarbe, und darunter steht weiter „Zu hoch“ mit ↑ in Rot

#### Scenario: Puls im Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls bei 130 liegt
- **THEN** steht die Pulszahl in Textfarbe, das Panel trägt seine ruhige Kante, und das Zielband ist in Signalfarbe gefüllt

#### Scenario: Glow in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und eine laufende Einheit
- **WHEN** die Live-Ansicht erscheint
- **THEN** trägt nur das Puls-Panel einen Glow, mit „Kontrast erhöhen“ keiner
