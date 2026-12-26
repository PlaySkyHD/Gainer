# Proposal

## Why

`global.json` lässt SDK 10.0.103 zu, aber `dotnet build Gainer.slnx` endet damit mit 24 Fehlern `IDE0028` in `NutritionApiControllerTests.cs`. Die CI baut mit 10.0.405 und bleibt grün, deshalb fiel der Bruch erst lokal auf (Issue #1280).

## What Changes

- Neun Initialisierungen von `MultipartFormDataContent` in `NutritionApiControllerTests.cs` werden Sammlungsinitialisierer. Das Testverhalten bleibt gleich.
- `backend.instructions.md` nennt den Weg für Code-Style-Befunde, die nur ein älteres zugelassenes SDK meldet.
- `agent-workflows` bekommt die Anforderung „Backend baut mit der SDK-Untergrenze“.

Non-Goals: `global.json`, `.editorconfig`, `Directory.Build.props`, Workflows, Dockerfiles, Code unter `src/`, ein eigener CI-Job mit 10.0.103. Security: keine Auswirkung. Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Entwicklungsumgebung, keine neue Funktion.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Backend baut mit der SDK-Untergrenze“; bestehende Anforderungen bleiben gleich.

## Impact

`tests/Gainer.IntegrationTests/NutritionApiControllerTests.cs`, `.agents/instructions/backend.instructions.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
