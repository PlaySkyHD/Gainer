## ADDED Requirements

### Requirement: Login der Kommentar-Attribution belegen
Die Attribution in Kommentaren, die ein Agent auf GitHub im Namen des Nutzers schreibt, SHALL den Login nennen, den `gh api user --jq .login` für die angemeldete Sitzung liefert, mit der der Kommentar gepostet wird. Ein Name oder Login aus früheren Kommentaren SHALL NOT übernommen werden.

#### Scenario: Frühere Kommentare nennen einen anderen Login
- **GIVEN** frühere Kommentare im Issue nennen in ihrer Attribution einen anderen Login als die angemeldete `gh`-Sitzung
- **WHEN** der Agent einen neuen Kommentar mit `gh` postet
- **THEN** nennt die Attribution den Login aus `gh api user --jq .login` und nicht den aus den früheren Kommentaren
