## ADDED Requirements

### Requirement: Vorschlag „Halten“ im Training

Die Vorschläge im laufenden Training MUST das Körperziel wie die Trainingsanalyse berücksichtigen. Die Empfehlung „Halten“ SHALL Gewicht und Wiederholungen wie „Gewicht halten“ als Platzhalter einsetzen; die Hinweiszeile nennt ihre Begründung ohne den Wert.

#### Scenario: Halten im Cut
- **GIVEN** das aktive Körperziel ist Cut, die letzte Einheit Rudern war 3 × 8 bei 60 kg im Bereich 6–12, und „Vorschläge als Vorwerte“ ist an
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Arbeitssätze die Platzhalter 60 und 8, bei der Gewichtseinheit lb das Gewicht in lb

#### Scenario: Hinweis beim Halten
- **GIVEN** die Empfehlung für Rudern ist „Halten“ im Cut mit 60 kg × 8 im Bereich bzw. mit 25 kg × 10 nach einem leichten Rückgang
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 60 kg × 8 · Im Cut: halten. Mehr Wdh. sind ein Plus.“ bzw. „Vorschlag: 25 kg × 10 · Im Cut ist ein leichter Rückgang normal.“
