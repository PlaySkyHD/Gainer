## ADDED Requirements

### Requirement: Review vor dem Push als PR-Review
`pr-delivery` SHALL ein abgeschlossenes `code-review` vor dem Push aus `implement-issue` als PR-Review übernehmen, wenn es an genau der PR-Head-SHA den vollständigen Diff gegen `git merge-base origin/main <head>` geprüft hat. Der Head legt diese Merge-Basis fest; `pr-delivery` SHALL sie selbst ermitteln und keine Basis-SHA im Beleg verlangen. Bei neuem Head SHALL `pr-delivery` eine neue Review-Runde starten.

#### Scenario: PR am unverändert geprüften Head
- **GIVEN** `implement-issue` hat den vollständigen Diff vor dem Push an Head-SHA H gegen `git merge-base origin/main H` über `code-review` geprüft
- **WHEN** `pr-delivery` den PR mit Head H erstellt
- **THEN** gilt dieses Review als PR-Review und `pr-delivery` startet keine zweite Runde am selben Head

#### Scenario: Neuer Head nach PR-Erstellung
- **GIVEN** ein Review vor dem Push liegt für Head H vor
- **WHEN** ein Fix oder Main-Merge den PR-Head auf H2 ändert
- **THEN** startet `pr-delivery` eine neue `code-review`-Runde am aktuellen Head
