# Tasks

## 1. Versionen anheben

- [x] 1.1 `Directory.Packages.props`: Patch-Reihe 10.0.15 auf 10.0.16; Prüfung: `git grep -n "10.0.15" -- Directory.Packages.props deploy/` findet nichts.
- [x] 1.2 Alle `packages.lock.json` neu erzeugen; Prüfung: `dotnet restore Gainer.slnx --locked-mode` sowie `src/Gainer.Api` und `src/Gainer.Migrator` mit `--locked-mode` ohne NU1901–NU1904, `Microsoft.Extensions.Identity.Core` auf 10.0.16.
- [x] 1.3 `deploy/Dockerfile.api` und `deploy/Dockerfile.migrator`: Laufzeit-Image `aspnet:10.0.16` mit Digest; Prüfung: CI-Job „Container images“ am PR-Head.

## 2. Prüfen

- [x] 2.1 Build und betroffene Backend-Tests grün; Prüfung: `dotnet build Gainer.slnx` und die Testprojekte mit Identity- und EF-Core-Bezug.
