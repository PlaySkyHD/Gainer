## MODIFIED Requirements

### Requirement: Nur bei offenem Anlass erinnern

Eine Erinnerung SHALL nur kommen, wenn an dem Tag ein geplantes Training offen ist, der Check-in fehlt oder montags eine ungesehene Wochenrückschau mit Daten vorliegt. Ist der Anlass erledigt, MUST die App geplante und zugestellte Erinnerungen dazu entfernen. Texte DÜRFEN höchstens den Plannamen nennen, keine Messwerte. Geplant wird höchstens 14 Tage im Voraus.

#### Scenario: Check-in erledigt
- **GIVEN** die Erinnerung an den Check-in ist an und für heute geplant oder schon zugestellt
- **WHEN** der Nutzer den Check-in von heute mit Gewicht sichert
- **THEN** verschwindet die Erinnerung von heute und die von morgen bleibt

#### Scenario: Training verschoben, übersprungen oder begonnen
- **GIVEN** die Erinnerung an das Training ist an und heute ist „Beine“ geplant
- **WHEN** der Nutzer das Training beginnt, beendet, überspringt oder auf morgen verschiebt
- **THEN** kommt heute keine Erinnerung; nach dem Verschieben ist eine für morgen geplant

#### Scenario: Ortszeit bleibt
- **GIVEN** eine Erinnerung um 17:00
- **WHEN** die Uhr umgestellt wird oder der Nutzer in eine andere Zeitzone reist
- **THEN** kommt sie um 17:00 Ortszeit

#### Scenario: Wiederholtes Planen
- **GIVEN** alle drei Erinnerungen sind an
- **WHEN** die App mehrmals neu plant oder ein Planen nach einem Fehler wiederholt
- **THEN** gibt es höchstens 29 Erinnerungen und keine doppelt

#### Scenario: Check-in vom Server übernommen
- **GIVEN** die Erinnerung an den Check-in ist an, für heute geplant, und die Seite „Sync & Gerät“ ist offen
- **WHEN** der Sync nach „Lokalen Stand erzwingen“ den Check-in von heute mit Gewicht übernimmt
- **THEN** plant die App neu, und die Erinnerung von heute verschwindet
