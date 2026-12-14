## ADDED Requirements

### Requirement: NuGet-Advisory-Fehler in pr-delivery
Scheitert ein `dotnet restore` mit NU1901–NU1904 und ändert der Diff weder `Directory.Packages.props` noch eine `packages.lock.json`, SHALL pr-delivery den Fehler als neue Advisory behandeln: keine Paketanhebung im Issue-PR und kein Rerun. Hebt origin/main das Paket an, SHALL pr-delivery main integrieren und am neuen Head neu prüfen; sonst einen offenen Fix-PR suchen oder Advisory-ID, Paket und behobene Version als Blocker melden.

#### Scenario: Advisory ohne Fix auf main
- **GIVEN** ein PR ändert weder `Directory.Packages.props` noch eine `packages.lock.json`
- **WHEN** ein `dotnet restore` mit NU1902 für ein Paket scheitert und origin/main es nicht anhebt
- **THEN** startet pr-delivery keinen Rerun, ändert keine Paketversion im PR und meldet ohne offenen Fix-PR Advisory-ID, Paket und behobene Version als Blocker.

#### Scenario: Fix liegt bereits auf main
- **GIVEN** derselbe Fehler im selben PR
- **WHEN** origin/main das Paket bereits auf die behobene Version anhebt
- **THEN** integriert pr-delivery main und prüft am neuen Head neu.
