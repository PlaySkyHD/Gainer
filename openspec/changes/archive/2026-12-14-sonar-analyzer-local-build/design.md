# Design

## Kontext

Das Refinement von #860 hat `SonarAnalyzer.CSharp` 10.36.0.15337 auf `0412eef0` probeweise eingebunden. Unter `src/` meldet es genau die sieben Befunde, die `ci.yml` schon als Sonar-Ausnahme führt (S6667 ×3, S6960 ×2, S6932, S1144). Unter `tests/` meldet es 52 Befunde, die das Gate nie gerissen haben.

## Entscheidungen

- **Nur `src/`.** `Directory.Build.props` bindet das Paket mit der Bedingung ein, dass das Projektverzeichnis unter `$(MSBuildThisFileDirectory)src` liegt. Das gilt unabhängig vom Checkout-Pfad. Alternativ alle Projekte: verworfen, der Aufräumaufwand in Tests bringt nichts gegen das Gate.
- **Version zentral.** `PackageVersion` in `Directory.Packages.props`, `PackageReference` mit `PrivateAssets=all` in `Directory.Build.props`. Die `packages.lock.json` unter `src/` werden neu erzeugt; `dotnet restore --locked-mode` in der CI prüft sie.
- **Regeln ausdrücklich.** S3776 ist im Paket standardmäßig aus und wird auf `warning` gesetzt. S1479, S3358, S1994 und S1144 stehen ausdrücklich auf `warning`, damit eine Standardänderung des Pakets sie nicht still abschaltet.
- **Ausnahmen gespiegelt.** Jede `csharpsquid`-Ausnahme in `ci.yml` erhält in `.editorconfig` einen Abschnitt mit dem `resourceKey` als Glob (`**` bleibt `**`, Dateien ohne `.cs` erhalten `.cs`), `dotnet_diagnostic.<Regel>.severity = none` und den Grund als Kommentar. Das umfasst auch e6/e7 (S107), die `Gainer.ArchitectureTests` zusätzlich prüft.
- **Architekturtest.** `ContractsUseNoPackageAndOnlyTheBaseRuntime` liest die Lock-Datei von `Gainer.Contracts`. Der Analyzer steht dort jetzt, erreicht aber die Assembly nicht; `LockedPackages` lässt ihn deshalb aus.
- **S1479 wie Sonar.** Der Analyzer zählt Abschnitte einschließlich `default` und meldet nur, wenn nicht jeder Abschnitt ein Einzeiler ist; Switches über Enums meldet er nicht. Das ist dieselbe Regelimplementierung wie im Gate.
- **Spiegelung geprüft.** `tests/skills/test_sonar_exclusions_mirror.py` liest die Paare (Regel, Pfad) aus `ci.yml` und aus den Abschnitten von `.editorconfig` mit einem `S`-Diagnostik-Eintrag auf `none` und vergleicht beide Mengen.
- **Lizenz.** Das Paket steht unter der SONAR Source-Available License v1.0, die `scripts/Test-NuGetLicenses.ps1` nicht allgemein zulässt. Der Betreiber hat sie am 2026-12-13 für `SonarAnalyzer.CSharp` freigegeben; der Eintrag steht paketbezogen in `$packageSpecificLicenses` mit Begründung (nur Build, nie ausgeliefert). Alternative ohne Freigabe: Analyzer verwerfen und eigene Prüfungen in `Gainer.ArchitectureTests`, verworfen durch die Entscheidung.
- **Scanner.** `dotnet sonarscanner begin` ersetzt ein eingebundenes `SonarAnalyzer*` durch seine eigene Version. Den Beleg liefert der CI-Lauf am Head.

## Risiken

- Längere Bauzeit, lokal wie in der CI. Gemessen wird vor und nach der Änderung; `tests/skills/test_ci_budget.py` hält 12 Minuten je Job.
- Eine neue Ausnahme nur in `ci.yml` lässt den lokalen Build rot werden; der Spiegeltest nennt die fehlende Seite.
