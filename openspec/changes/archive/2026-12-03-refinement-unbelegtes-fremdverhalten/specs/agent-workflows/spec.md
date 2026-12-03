## ADDED Requirements

### Requirement: Nicht belegbares Fremdverhalten und GitHub-Doku-Quelle im Refinement
Lässt sich erwartetes Fremdwerkzeug-Verhalten im Refinement nicht belegen, SHALL es eine offene Frage bleiben: Das Issue SHALL nicht `ready` sein und den Beleg nicht an den Implementierer delegieren. GitHub-Doku SHALL das Refinement zuerst aus der Quelle `github/docs` über `gh api` lesen, weil gerenderte docs.github.com-Seiten beim Abruf oft abgeschnitten sind.

#### Scenario: Doku-Abruf bleibt abgeschnitten
- **GIVEN** ein Akzeptanzkriterium hängt von GitHub-Actions-Verhalten ab und der Abruf von docs.github.com liefert nur eine abgeschnittene Seite
- **WHEN** das Refinement den Beleg sucht
- **THEN** sucht es die Stelle per `gh api -X GET search/code` in `repo:github/docs`, liest die Datei per `gh api repos/github/docs/contents/<pfad>` und zitiert sie im Issue

#### Scenario: Verhalten bleibt unbelegt
- **GIVEN** das Fremdverhalten lässt sich weder per Lauf noch per Doku-Stelle belegen
- **WHEN** das Refinement das Issue abschließen will
- **THEN** bleibt die Frage offen, das Issue erhält nicht `ready` und enthält keinen Vermerk „vom Implementierer zu belegen“
