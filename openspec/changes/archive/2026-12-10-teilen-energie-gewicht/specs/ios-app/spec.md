## MODIFIED Requirements

### Requirement: Datenschutzseite nennt Puls und Energie geteilter Trainings

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass die Seite eines Trainings oder Tages die Energie mit ihrer Herkunft und den Satzabstand zeigt, Puls über das Training und je Satz samt Namen des Pulssensors nur, wenn das Training Pulsdaten hat und der Nutzer „Puls“ eingeschaltet lässt, und dass geschätzte Energie nur zusammen mit dem Körpergewicht erscheint. Er MUST NOT mehr nennen, dass sich aus einer geschätzten Energie das Körpergewicht ungefähr zurückrechnen lässt.

#### Scenario: Puls und Energie genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ Energie und Satzabstand, Puls und Sensorname nur mit dem Schalter „Puls“ sowie „Geschätzte Energie erscheint nur zusammen mit dem Körpergewicht.“
- **AND** die Seite enthält „ungefähr zurückrechnen“ nicht

### Requirement: Datenschutzseite nennt geteilte Cardio-Einheiten

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass eine geteilte Cardio-Einheit Kopfwerte, Splits, Höhenprofil, Bestzeiten und gemessene oder eingetragene Energie zeigt, mit Strecke deren Verlauf als Linie ohne Karte und ohne die Bereiche bis 200 m um Start und Ziel, Puls nur mit dem Schalter „Puls“, und dass dafür kein Kartendienst und kein neuer Empfänger Daten erhält.

#### Scenario: Cardio genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ die geteilte Cardio-Einheit mit gemessener oder eingetragener Energie, die auf 200 m verdeckten Bereiche um Start und Ziel, Puls nur mit Schalter und dass kein Kartendienst beteiligt ist
