## ADDED Requirements

### Requirement: Review vor dem Push als PR-Review
`pr-delivery` SHALL ein abgeschlossenes `code-review` vor dem Push aus `implement-issue` als PR-Review übernehmen, wenn es den vollständigen Diff an genau der PR-Head-SHA gegen dieselbe Merge-Basis (`git merge-base origin/main <head>`) geprüft hat. Der Beleg (Provider/Modell, Task-ID, Head-SHA, Basis-SHA, Abdeckung) SHALL unverändert für die Merge-Kriterien gelten. Bei neuem Head oder geänderter Merge-Basis SHALL `pr-delivery` eine neue Review-Runde starten.

#### Scenario: PR am unverändert geprüften Head
- **GIVEN** `implement-issue` hat den vollständigen Diff vor dem Push an Head-SHA H gegen Merge-Basis B über `code-review` geprüft
- **WHEN** `pr-delivery` den PR mit Head H und Merge-Basis B erstellt
- **THEN** gilt dieses Review als PR-Review und `pr-delivery` startet keine zweite Runde am selben Head

#### Scenario: Neuer Head nach PR-Erstellung
- **GIVEN** ein Review vor dem Push liegt für Head H vor
- **WHEN** ein Fix oder Main-Merge den PR-Head auf H2 ändert oder die Merge-Basis sich ändert
- **THEN** startet `pr-delivery` eine neue `code-review`-Runde am aktuellen Head
