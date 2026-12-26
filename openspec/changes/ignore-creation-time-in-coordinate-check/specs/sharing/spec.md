# Spec Delta

## MODIFIED Requirements

### Requirement: Verdeckte Strecke

Die Momentaufnahme MUST NOT geografische Koordinaten enthalten. Punkte mit weniger als 200 m Luftlinie zu Start oder Ziel der Strecke MUST in Linie und Momentaufnahme fehlen, in allen Abschnitten; keine gezeichnete Verbindung MUST näher als 200 m an Start oder Ziel kommen. Der Rest SHALL auf höchstens 500 Punkte vereinfacht in Metern relativ zu seiner Bounding Box stehen, Kilometermarken nur außerhalb der verdeckten Bereiche. Distanz, Splits und Zeiten bleiben die der ganzen Einheit.

#### Scenario: Runde ab der Haustür
- **GIVEN** ein Rundlauf über 10 km, der an derselben Stelle beginnt und endet und nach 5 km noch einmal an ihr vorbeiführt
- **WHEN** Nutzer A ihn teilt
- **THEN** enthält die Momentaufnahme keinen Punkt, der näher als 200 m an Start oder Ziel liegt, auch nicht vom Durchgang nach 5 km, keine Breiten- oder Längengrade und höchstens 500 Punkte
- **AND** die Seite zeigt 10 km und alle 10 Splits

#### Scenario: Strecke ganz im verdeckten Bereich
- **GIVEN** 30 Runden auf einer 400-m-Bahn, deren Punkte alle näher als 200 m an Start oder Ziel liegen
- **WHEN** Nutzer A die Einheit teilt
- **THEN** enthält die Momentaufnahme keinen Streckenpunkt, und die Seite zeigt statt der Linie „Die Strecke liegt ganz im verdeckten Bereich um Start und Ziel.“

#### Scenario: Kein Kartendienst
- **WHEN** ein Link für einen Lauf mit Strecke entsteht und seine Seite abgerufen wird
- **THEN** ruft der Server keinen externen Dienst, und alle `src` und `href` der Seite sind relativ, `data:` oder Anker

#### Scenario: Erstellungszeitpunkt mit den Ziffern eines Breitengrads
- **GIVEN** ein Lauf, dessen Strecke bei 47,1° Breite beginnt, und ein Erstellungszeitpunkt in Sekunde 47,1293961
- **WHEN** Nutzer A den Lauf teilt
- **THEN** enthält die Momentaufnahme außerhalb des Erstellungszeitpunkts weder „47.1“ noch einen anderen Breiten- oder Längengrad der Strecke
