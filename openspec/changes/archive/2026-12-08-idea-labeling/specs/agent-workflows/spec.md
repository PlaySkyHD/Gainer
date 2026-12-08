## ADDED Requirements

### Requirement: Einheitliche Kennzeichnung von Ideen
create-idea SHALL neue Ideen mit dem Titelpräfix „Idee: “ und dem Label `enhancement` kennzeichnen, kein Label `idea` anlegen und kein fehlendes Label melden. Beginnt der Titel eines Issues mit „Idee: “, SHALL refinement beim Veröffentlichen nach dem Rücklesen des Bodys einen Titel ohne Präfix setzen, der den refineden Scope nennt, und ihn erneut lesen.

#### Scenario: create-idea legt eine Idee an
- **GIVEN** im Repository gibt es kein Label `idea`
- **WHEN** create-idea eine neue Idee als Issue speichert
- **THEN** beginnt der Titel mit „Idee: “, das Issue trägt das Label `enhancement`, und das Ergebnis enthält keine Meldung über ein fehlendes Label

#### Scenario: refinement veröffentlicht eine Idee
- **GIVEN** ein Issue mit dem Titel „Idee: …“ ist refined und sein Body wurde veröffentlicht und zurückgelesen
- **WHEN** refinement den Arbeitsauftrag speichert
- **THEN** setzt es einen Titel ohne das Präfix „Idee: “, der den refineden Scope nennt, und liest den Titel erneut
