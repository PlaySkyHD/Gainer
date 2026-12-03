## Why

In PR #552 war das Sonar-Gate `playskyhd_gainer_backend` rot: sechs neue Verletzungen, alle MSTest-Analyzer-Regeln der Stufe INFO in neuen Integrationstests (MSTEST0068, MSTEST0037, MSTEST0049). Lokal meldeten `dotnet build` und `dotnet test` nichts, weil `.editorconfig` nur CA1859, CA1861 und CA1869 auf `warning` hebt und `TreatWarningsAsErrors` INFO-Befunde nicht erfasst. Der Fix kostete einen zusätzlichen Commit mit vollem CI- und Sonar-Durchlauf (#553).

## What Changes

- `.editorconfig` hebt MSTEST0037, MSTEST0049 und MSTEST0068 im Abschnitt `[*.cs]` auf `warning`, sodass `dotnet build` sie wie Sonar meldet.
- Die Backend-Instructions nennen die drei MSTest-Regeln neben den CA-Regeln und PR #552 als Beleg.

Auf `origin/main` (`e3a9b2a1`) gibt es keine bestehenden Verstöße; `dotnet build Gainer.slnx` bleibt mit 0 Warnungen grün.

Non-Goals: weitere MSTest-Regeln vorsorglich verschärfen, Testcode oder Sonar-Konfiguration ändern.

## Capabilities

### Modified Capabilities
- agent-workflows: Die lokal gemeldeten, von Sonar importierten Analyzer-Regeln umfassen auch MSTEST0037, MSTEST0049 und MSTEST0068.
