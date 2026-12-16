# Tasks

## 1. Refinement-Regeln (A, B)

- [x] 1.1 `refinement-readiness.md`, „Bestand vor der ersten Produktfrage“: Satz zu Nutzersprache und Folgen je Option ergänzen; Prüfung `git grep -n "Nutzersprache" -- .agents/skills/refinement-readiness.md`
- [x] 1.2 Designphase: Punkt zu neuen Aufzählungswerten nach „MCP-Skills“; Prüfung `git grep -n 'deren Verhalten der neue Wert übernimmt' -- .agents/skills/refinement-readiness.md`
- [x] 1.3 Punkt zum fortlaufenden Zähler: Verweis auf die Titelregel in `sync.instructions.md`; Prüfung `git grep -n 'nicht im Titel' -- .agents/skills/refinement-readiness.md`

## 2. Mobile-Regel (C)

- [x] 2.1 `mobile.instructions.md`, „Oberfläche“: Zeile zu `ListView`, `Semantics(container: true)`, `GainerLengthHint` und `find.bySemanticsLabel` nach der Zeile zur Textgröße 2; Prüfung `git grep -n "Semantics(container: true)" -- .agents/instructions/mobile.instructions.md`

## 3. Format-Check (D)

- [x] 3.1 `scripts/verify.ps1`: `"--severity", "info"` im `dotnet format`-Aufruf wie `ci.yml`; Prüfung PowerShell-Parser ohne Fehler und `git grep -n -- '--severity' -- scripts/verify.ps1`
- [x] 3.2 `backend.instructions.md`, „Code“: Punkt zum lokalen Format-Check nach „Analyzer“; Prüfung `git grep -n -- '--severity' -- .agents/instructions/backend.instructions.md`
- [x] 3.3 `git grep -n 'dotnet format' -- .agents scripts .githooks` zeigt keinen CI-nachbildenden Aufruf ohne `--severity info` (Ausnahmen: Whitespace-Hook, `dotnet format` nach Migrationen, `dotnet format style|analyzers --diagnostics`)

## 4. Prüfungen

- [x] 4.1 Delta-Anforderungen unter 500 Zeichen (`wc -m`), `tools/openspec/openspec.sh validate agent-rules-retro-1110 --strict` grün
- [x] 4.2 `scripts/lint.sh` grün

## Workflow follow-up

- Archivieren mit `openspec archive agent-rules-retro-1110 -y`, danach `openspec validate --specs --strict`.
