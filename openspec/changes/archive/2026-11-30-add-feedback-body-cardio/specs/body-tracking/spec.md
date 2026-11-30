## ADDED Requirements

### Requirement: Gewicht in der Kontoeinheit

Gewichte im Körper-Tab, in der Gewichtskarte, im Kalender und in der Health-Prüfung SHALL in der Gewichtseinheit des Kontos (kg oder lbs) erscheinen, mit höchstens einer Nachkommastelle ohne überflüssige Null. Gespeichert wird weiterhin in kg. Der Check-in- und Ziel-Editor SHALL in der Kontoeinheit starten.

#### Scenario: Konto in lbs
- **GIVEN** die Kontoeinheit ist lbs und ein Check-in hat 80 kg
- **WHEN** der Nutzer den Körper-Tab öffnet
- **THEN** zeigen Heute-Zeile und Verlauf „176,4 lbs“ und nirgends „kg“

#### Scenario: Ganze Zahl
- **GIVEN** die Kontoeinheit ist kg und das Ziel ist 82 kg
- **WHEN** der Körper-Tab das Ziel zeigt
- **THEN** steht dort „82 kg“, nicht „82,0 kg“

### Requirement: Zieldatum und Verlauf direkt bedienbar

Ein gesetztes Zieldatum SHALL im Ziel-Editor über eine sichtbare rote Zeile „Zieldatum entfernen“ entfernbar sein, nicht nur über langes Drücken. Zeilen im Verlauf SHALL den Check-in ihres Tages öffnen. Erfolgreiches Sichern von Check-in oder Ziel SHALL mit Haptik und Ansage bestätigt werden; Fehler im Editor MUST angesagt werden.

#### Scenario: Zieldatum entfernen
- **GIVEN** der Ziel-Editor hat ein Zieldatum
- **WHEN** der Nutzer „Zieldatum entfernen“ tippt
- **THEN** zeigt die Zeile „Kein Datum“ und nach „Sichern“ hat das Ziel kein Zieldatum

#### Scenario: Verlaufszeile antippen
- **GIVEN** der Verlauf zeigt einen Check-in von vor drei Tagen
- **WHEN** der Nutzer die Zeile antippt
- **THEN** öffnet sich der Check-in-Editor dieses Tages mit seinem Gewicht

#### Scenario: Check-in sichern
- **GIVEN** der Check-in-Editor mit gültigem Gewicht
- **WHEN** der Nutzer „Sichern“ tippt und das Speichern gelingt
- **THEN** schließt das Sheet, eine Pille „Check-in gesichert“ erscheint und das Gerät gibt eine leichte Haptik
