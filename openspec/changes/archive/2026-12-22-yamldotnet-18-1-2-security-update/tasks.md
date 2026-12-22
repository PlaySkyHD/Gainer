# Tasks

## 1. Version anheben

- [x] 1.1 `Directory.Packages.props`: `YamlDotNet` 18.1.2 mit Kommentar zur Advisory; Prüfung: `git grep -n 'YamlDotNet" Version="18.1.2"' -- Directory.Packages.props` findet genau einen Eintrag.
- [x] 1.2 Lock-Dateien von `src/Gainer.AppHost` und `tests/Gainer.IntegrationTests` neu erzeugen; Prüfung: `dotnet restore Gainer.slnx --locked-mode` ohne NU1901–NU1904, YamlDotNet in beiden Dateien auf `resolved` 18.1.2, keine andere Lock-Datei geändert. Build, Integrationstests, Lizenzprüfung und „Publish Aspire Docker Compose model“ prüft die CI am PR-Head.
