## ADDED Requirements

### Requirement: Karte Erste Schritte

Für ein Konto ohne Plan, Training, Check-in und Ernährungsziel nach dem ersten vollständigen Abgleich SHALL die Übersicht heute die Karte „Erste Schritte“ mit persönlichen Daten, Trainingsplan, erstem Gewicht und Ernährungsziel zeigen. Erledigte Schritte MUST sich aus den Daten ergeben. Sind alle erledigt oder tippt der Nutzer ×, MUST sie auf diesem Gerät für das Konto dauerhaft verschwinden.

#### Scenario: Neues Konto
- **GIVEN** ein leeres Konto
- **WHEN** der erste Abgleich vollständig ist
- **THEN** zeigt die Übersicht unter „Deine Woche“ und über den Tagespanels „Erste Schritte“ mit „0 von 4“, an anderen Tagen nicht

#### Scenario: Bestehendes Konto
- **GIVEN** ein Konto mit einem Plan, einem beendeten Training, einem Check-in oder einem Ernährungsziel
- **WHEN** der Abgleich nach dem Update vollständig ist
- **THEN** erscheint die Karte nie, auch nicht nach dem Löschen dieser Daten

#### Scenario: Haken folgen den Daten
- **GIVEN** die Karte ist sichtbar
- **WHEN** ein Gewicht aus Apple Health oder ein Plan über den Sync dazukommt
- **THEN** ist der Schritt erledigt und nicht mehr antippbar; wird der einzige Plan archiviert, ist er wieder offen

#### Scenario: Ernährungsziel ohne Körperziel
- **GIVEN** die Karte ist sichtbar und es gibt kein Körperziel
- **WHEN** der Nutzer „Ernährungsziel berechnen“ antippt
- **THEN** öffnet sich der Zieleditor, der nach dem Sichern den Rechner anbietet; mit Körperziel öffnet sich der Rechner direkt

#### Scenario: Dauerhaft weg
- **GIVEN** der Nutzer hat × getippt oder alle vier Schritte erledigt
- **WHEN** er die App neu startet oder später Daten löscht
- **THEN** bleibt die Karte weg, und ein anderes Konto auf dem Gerät ist davon unabhängig
