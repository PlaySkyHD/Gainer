# Proposal

## Why

`Directory.Build.props:7` setzt `TreatWarningsAsErrors`, und CI wie Dockerfiles restoren mit `--locked-mode`. Eine neu veröffentlichte NuGet-Advisory macht deshalb `dotnet restore` in „Backend build and test“ und „Container images“ jedes PRs rot, auch wenn der Diff kein Paket ändert (PR #879/#880, GHSA-47j5-f64q-w7xc, GHSA-jhxf-6qff-p2jg; behoben auf main durch #882). pr-delivery Schritt 5 kennt nur Simulator-Infrastrukturfehler mit Rerun; für diesen Fall fehlt ein Weg, der Agent blieb ohne Regel stehen (#881).

## What Changes

- `.agents/skills/pr-delivery/SKILL.md`, Schritt 5: direkt nach „Höchstens ein Rerun je Fehler …“ ein Satz zu NU1901–NU1904: Bedingung, dass der Diff weder `Directory.Packages.props` noch eine `packages.lock.json` ändert; nicht im Issue-PR anheben, nicht neu starten; hebt origin/main das Paket schon an, main integrieren (Schritt 6); sonst offenen Fix-PR suchen oder Advisory-ID, Paket und behobene Version als Blocker melden; nach dem Fix am neuen Head neu prüfen.
- Spec `agent-workflows`: ADDED „NuGet-Advisory-Fehler in pr-delivery“.

Non-Goals: keine Abschwächung der Advisory-Prüfung (`NuGetAudit`, `WarningsNotAsErrors`, `--locked-mode`), keine automatischen Fix-PRs, keine Änderung an `merge-gate.md`, `scripts/pr_wait.py`, `ci.yml` oder Dockerfiles. MCP-Skills unter `src/Gainer.Api/Mcp/Skills` bleiben unverändert, kein Produktverhalten ändert sich.

Security: Die Advisory-Sperre bleibt unverändert wirksam. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zum Umgang von pr-delivery mit NuGet-Advisory-Fehlern im Restore.

## Impact

Nur Skill-Text und Spec. Keine APIs, Datenmodelle, App- oder Backend-Komponenten betroffen; Phase: Agent-Workflow, keine Kernjourney.
