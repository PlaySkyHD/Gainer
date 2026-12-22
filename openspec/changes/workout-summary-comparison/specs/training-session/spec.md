# training-session

## ADDED Requirements

### Requirement: Vergleich und Ausblick in der Zusammenfassung

Die Zusammenfassung SHALL je Übung den besten Satz mit dem letzten Mal vergleichen und ohne Vorwert „erstes Mal“ zeigen. Ein Rückgang MUST neutral erscheinen. Rekorde einer Übung MUST in einer Karte stehen. Bei eingeschaltetem „Vorschläge als Vorwerte“ SHALL „Nächstes Mal“ die Empfehlung der Trainingsanalyse ohne Schlafbremse nennen; ohne ausreichende Daten fehlt sie.

#### Scenario: Vergleich je Übung
- **GIVEN** Kniebeugen am 10. Oktober mit 125 kg × 6 und heute mit 130 kg × 6
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt „Im Vergleich zum letzten Mal“ „Kniebeugen“ mit „130 kg × 6“, „zuletzt 125 kg × 6 · 10. Okt.“ und „↑ +5 kg“, und VoiceOver liest die Zeile als ein Element

#### Scenario: Rückgang
- **GIVEN** eine Übung zuvor mit 40 kg × 10 und heute mit 40 kg × 9
- **WHEN** die Zusammenfassung erscheint
- **THEN** steht „↓ −1 Wdh.“ in Sekundärtext, nicht rot

#### Scenario: Gewichte in lbs
- **GIVEN** die Kontoeinheit lbs, zuvor 100 kg × 5 und heute 102,5 kg × 5
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen 225,97 lbs, 220,46 lbs und als Änderung deren Differenz +5,51 lbs

#### Scenario: Drei Rekorde einer Übung
- **GIVEN** Kniebeugen erreichen heute Rekorde bei Gewicht, 1RM und Volumen
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen sie in einer Karte „Kniebeugen · neuer Rekord“ in der Reihenfolge Gewicht, 1RM, Volumen

#### Scenario: Ausblick nach kurzer Nacht
- **GIVEN** drei Trainings Bankdrücken, zuletzt heute 90 kg × 12 nach 5 h Schlaf, „Vorschläge als Vorwerte“ ist an
- **WHEN** die Zusammenfassung erscheint
- **THEN** nennt „NÄCHSTES MAL“ „92,5 kg × 6“ mit „Gewicht erhöhen“, nicht „Gewicht halten“

#### Scenario: Kein Ausblick
- **GIVEN** „Vorschläge als Vorwerte“ ist aus, die Übung hat zu wenig Daten oder die Analyse scheitert
- **WHEN** die Zusammenfassung erscheint
- **THEN** fehlt „NÄCHSTES MAL“, alle anderen Teile erscheinen

#### Scenario: Große Schrift
- **GIVEN** 320 pt Breite und Textgröße 2
- **WHEN** die Zusammenfassung erscheint
- **THEN** stehen die Werte unter dem Übungsnamen, nichts wird abgeschnitten, und „Fertig“ ist ohne Scrollen erreichbar
