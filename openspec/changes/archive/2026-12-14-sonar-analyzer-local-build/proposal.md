# Proposal

## Why

Sonar-Regeln für C# fallen erst im PR-Gate `playskyhd_gainer_backend` auf, lokal meldet sie kein Werkzeug (#860). Belegt sind S1479 und S1144 in PR #853, S3776 und S1994 in PR #929 sowie S3358 in einem `with`-Initialisierer in PR #932. Jeder Fall kostete einen weiteren Head mit vollem CI-Lauf. Sätze in `backend.instructions.md` haben S3358 nicht verhindert; #938 verlegt Konventionen aus Sätzen in Prüfungen.

## What Changes

- `SonarAnalyzer.CSharp` (Version gepinnt in `Directory.Packages.props`) läuft im Build der Projekte unter `src/`, eingebunden über `Directory.Build.props`. Testprojekte bleiben ohne Analyzer.
- `.editorconfig` setzt S3776 auf `warning` und S1479, S3358, S1994 und S1144 ausdrücklich auf `warning`.
- `.editorconfig` spiegelt jede `csharpsquid`-Ausnahme aus `ci.yml` (`sonar.issue.ignore.multicriteria`) als dateibezogenen Abschnitt mit `severity = none` und demselben Grund.
- Ein Test unter `tests/skills/` vergleicht beide Ausnahmelisten und scheitert bei einer Ausnahme, die nur auf einer Seite steht.
- `backend.instructions.md` nennt den Analyzer und den Ort der Ausnahmen statt des Einzelsatzes zu S3776.
- `scripts/Test-NuGetLicenses.ps1` gibt die Lizenz des Pakets (SONAR Source-Available License v1.0) paketbezogen frei; Entscheidung des Betreibers vom 2026-12-13.
- CA1826 bleibt unverändert: `latest-recommended` setzt die Regel bereits auf `warning`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass der lokale Build die Sonar-Regeln für C# unter `src/` meldet und die Ausnahmen mit `ci.yml` übereinstimmen.

## Impact

- Betroffen: `Directory.Packages.props`, `Directory.Build.props`, `.editorconfig`, `packages.lock.json` der Projekte unter `src/`, ein neuer Test unter `tests/skills/`, `DependencyDirectionTests` (Analyzer zählt nicht als Paket), `scripts/Test-NuGetLicenses.ps1`, `.agents/instructions/backend.instructions.md`. Keine API, kein Datenmodell, keine Produktfunktion.
- Lizenz: SSALv1 ist keine OSI-Lizenz und schränkt vor allem konkurrierende Produkte ein. Der Analyzer läuft nur im Build; der Sonar-Scanner in `ci.yml` nutzt denselben Analyzer schon heute.
- Security: keine Auswirkung. Das Paket ist ein reiner Build-Analyzer (`PrivateAssets=all`) und gelangt nicht in die Ausgabe.
- Build: längerer Backend-Build; der CI-Job `backend` muss im Budget von 12 Minuten bleiben.
- Non-Goals: Befunde in `tests/`, Änderungen am Sonar-Quality-Profile oder an den Ausnahmen in `ci.yml`, Dart, die CA-Liste in `.editorconfig` (#954).
