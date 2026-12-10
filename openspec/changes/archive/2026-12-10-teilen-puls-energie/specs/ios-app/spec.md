## ADDED Requirements

### Requirement: Datenschutzseite nennt Puls und Energie geteilter Trainings

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass die Seite eines Trainings oder Tages die Energie mit ihrer Herkunft und den Satzabstand zeigt, und Puls über das Training und je Satz nur, wenn das Training Pulsdaten hat und der Nutzer „Puls“ eingeschaltet lässt.

#### Scenario: Puls und Energie genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ Energie und Satzabstand sowie Puls nur mit dem Schalter „Puls“
