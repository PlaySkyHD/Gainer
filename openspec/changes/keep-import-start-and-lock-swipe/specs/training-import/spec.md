# training-import Specification

## ADDED Requirements

### Requirement: Gewählter Beginn bleibt im Entwurf

Wählt der Nutzer im Sheet „Letztes Training“ einen Beginn und schließt mit „Fertig“, MUST dieser Beginn im offenen Entwurf gelten, bis der Nutzer ihn selbst ändert. Ein anderes Datum MUST ihn nicht ändern, auch nicht nach erneutem Öffnen. Ohne eigene Wahl SHALL die App den Beginn weiter zum Datum vorschlagen.

#### Scenario: Datum nach erneutem Öffnen ändern
- **GIVEN** der Nutzer hat den Beginn 18:30 gewählt, „Fertig“ getippt und das Sheet erneut geöffnet
- **WHEN** er ein anderes Datum wählt
- **THEN** bleibt der Beginn 18:30

#### Scenario: Ohne eigene Wahl
- **GIVEN** der Nutzer hat das Sheet mit „Fertig“ geschlossen, ohne den Beginn zu ändern
- **WHEN** er es erneut öffnet und ein anderes Datum wählt
- **THEN** schlägt die App den Beginn zu diesem Datum vor

### Requirement: Laden der Bildauswahl sichtbar

Solange die Bildauswahl offen ist oder iOS gewählte Bilder lädt, MUST die Seite „Screenshots“ genau eine Ladeanzeige zeigen. Unter 10 Bildern SHALL sie in der Kachel „+“ stehen, bei 10 Bildern in der Taste „Andere Bilder wählen“, die dann gesperrt ist.

#### Scenario: Andere Bilder bei 10 gewählten
- **GIVEN** 10 Bilder sind gewählt und auf ihnen ist kein Trainingsplan zu erkennen
- **WHEN** der Nutzer „Andere Bilder wählen“ tippt und die Bilder noch laden
- **THEN** zeigt genau diese Taste das Laden
- **AND** VoiceOver liest „Andere Bilder wählen, lädt“

### Requirement: Kein weggewischter Plan in der Übernahme

Solange ein Plan durch Wischen verschoben ist, MUST die Übernahme gesperrt sein: vom Beginn des Wischens, bis der Plan entfernt ist oder wieder an seinem Platz liegt. Ein weggewischter Plan MUST NOT übernommen werden.

#### Scenario: Tippen beim Hinausgleiten
- **GIVEN** der Vorschlag hat zwei Pläne und der Nutzer hat einen über die Schwelle gewischt und losgelassen
- **WHEN** er die Übernahme tippt, während der Plan noch hinausgleitet
- **THEN** wird nichts übernommen
- **AND** danach enthält der Vorschlag nur den anderen Plan

#### Scenario: Abgebrochenes Wischen
- **GIVEN** der Nutzer hat einen von zwei Plänen nur ein Stück verschoben und losgelassen
- **WHEN** der Plan wieder an seinem Platz liegt
- **THEN** ist die Übernahme frei und enthält beide Pläne
