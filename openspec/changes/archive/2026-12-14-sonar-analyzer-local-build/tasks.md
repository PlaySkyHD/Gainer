# Tasks

## 1. Analyzer einbinden

- [x] 1.1 Bauzeit vorher festhalten: Dauer des CI-Jobs `backend` und seines Build-Schritts am letzten Lauf auf `main` (im Bericht)
- [x] 1.2 `SonarAnalyzer.CSharp` in `Directory.Packages.props` pinnen und in `Directory.Build.props` nur für Projekte unter `src/` mit `PrivateAssets=all` einbinden; `packages.lock.json` unter `src/` neu erzeugen; Prüfung: `dotnet restore Gainer.slnx --locked-mode` grün, Testprojekte ohne Paket im Lock
- [x] 1.3 `.editorconfig`: S3776, S1479, S3358, S1994, S1144 auf `warning`; Abschnitte für jede `csharpsquid`-Ausnahme aus `ci.yml` (e1–e7) mit `none` und Grund
- [x] 1.4 `DependencyDirectionTests.LockedPackages` zählt den reinen Build-Analyzer nicht als Paket von `Gainer.Contracts`/`Gainer.Core`; Prüfung: `dotnet test tests/Gainer.ArchitectureTests` grün
- [x] 1.5 `scripts/Test-NuGetLicenses.ps1`: `SonarAnalyzer.CSharp` mit seiner Lizenzdatei in `$packageSpecificLicenses` freigeben, mit Begründung und Datum der Betreiberentscheidung; Prüfung: Skript lokal grün (194 Pakete), vorher scheiterte der CI-Job `Format, lock files and release artifacts` mit „unapproved or missing license“

## 2. Spiegeltest und Regeln

- [x] 2.1 `tests/skills/test_sonar_exclusions_mirror.py`: Paare (Regel, Pfad) aus `ci.yml` und `.editorconfig` vergleichen; Gegenprobe: Ausnahme nur auf einer Seite lässt ihn scheitern
- [x] 2.2 `backend.instructions.md` Abschnitt „Code“: Analyzer und Ort der Ausnahmen nennen, S3776-Einzelsatz ersetzen

## 3. Prüfungen

- [x] 3.1 `dotnet build` der Projekte unter `src/` und von `tests/Gainer.ArchitectureTests` grün; `dotnet build Gainer.slnx` und der CI-Job `backend` (Sonar-Analyse am Head, Budget 12 Minuten, Bauzeit nachher) belegt die PR-CI
- [x] 3.2 Gegenproben (nicht committet), je ein Build bricht ab: S3358 (`SharePeriods.WithEnergy` alte Fassung), S1994, S3776, S1479 (31 Klauseln inkl. `default`), S1144 (`init` eines `private` verschachtelten Records); eine Regel aus e1–e5 in einer anderen Datei bricht ab
- [x] 3.3 `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `scripts/lint.sh`, `openspec validate --specs --strict` grün
