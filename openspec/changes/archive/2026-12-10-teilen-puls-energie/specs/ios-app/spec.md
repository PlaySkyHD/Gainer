## ADDED Requirements

### Requirement: Datenschutzseite nennt Puls und Energie geteilter Trainings

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass die Seite eines Trainings oder Tages die Energie mit ihrer Herkunft und den Satzabstand zeigt, Puls über das Training und je Satz samt Namen des Pulssensors nur, wenn das Training Pulsdaten hat und der Nutzer „Puls“ eingeschaltet lässt, und dass sich aus einer geschätzten Energie das Körpergewicht ungefähr zurückrechnen lässt.

#### Scenario: Puls und Energie genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ Energie und Satzabstand, Puls und Sensorname nur mit dem Schalter „Puls“ sowie den möglichen Rückschluss von einer geschätzten Energie auf das Körpergewicht
