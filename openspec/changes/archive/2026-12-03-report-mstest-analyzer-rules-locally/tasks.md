## 1. Analyzer-Konfiguration
- [x] 1.1 MSTEST0037, MSTEST0049 und MSTEST0068 in `.editorconfig` (`[*.cs]`) auf `warning` setzen.
- [x] 1.2 Punkt zu den Sonar-Roslyn-Regeln in `.agents/instructions/backend.instructions.md` um die MSTest-Regeln und PR #552 ergänzen.

## 2. Validierung
- [x] 2.1 `dotnet build Gainer.slnx` grün ohne Warnungen; `openspec validate --strict` grün; Change im selben PR archivieren.
