## ADDED Requirements

### Requirement: Eigene Farben des Jahresrückblicks

Die Karten des Jahresrückblicks, seine Karte in der Übersicht und sein Teilen-Bild SHALL eigene benannte Farbrollen nutzen, die in allen Farbwelten sowie in Hell und Dunkel gleich sind, und Zahlen in Geist setzen. Das ist die einzige Ausnahme von „Farbrollen“, „Signal nur als Fläche“ und den Leitzahlen in „Typografie“. Text MUST mindestens 4,5:1 erreichen, mit „Kontrast erhöhen“ 7:1. Die Prüfseite auffälliger Sätze nutzt die normalen Rollen.

#### Scenario: Farbwelt gewechselt
- **GIVEN** der Nutzer wechselt die Farbwelt und auf Dunkel
- **WHEN** er den Jahresrückblick öffnet
- **THEN** haben die Karten dieselben Farben wie zuvor, die Prüfseite die der gewählten Farbwelt

#### Scenario: Kontrast erhöhen
- **GIVEN** „Kontrast erhöhen“ ist aktiv
- **WHEN** eine Karte erscheint
- **THEN** erreicht jeder Text mindestens 7:1 auf seiner Fläche
