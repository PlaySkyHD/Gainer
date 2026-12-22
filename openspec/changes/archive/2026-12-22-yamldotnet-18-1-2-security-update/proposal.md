# Proposal

## Why

Die Advisory GHSA-r5w3-c3gf-w53h (CVE-2026-142212, hoch) betrifft YamlDotNet unter 18.1.2: Das Hashen rekursiver Knoten kann den Stack erschöpfen. `src/Gainer.AppHost` und `tests/Gainer.IntegrationTests` ziehen YamlDotNet 18.1.0 transitiv über die Aspire-Pakete 17.0.2. Weil `Directory.Build.props` Warnungen als Fehler behandelt, scheitert `dotnet restore Gainer.slnx --locked-mode` in der CI mit NU1903 (Lauf 51057233284 in PR #1155), und kein PR mit Backend-CI kann mergen. Issue #1156.

## What Changes

- `Directory.Packages.props`: zentraler Eintrag `YamlDotNet` 18.1.2 mit Kommentar zur Advisory.
- `src/Gainer.AppHost/packages.lock.json` und `tests/Gainer.IntegrationTests/packages.lock.json` neu erzeugt.

Non-Goals: keine fachlichen Änderungen, kein Anheben der Aspire-Pakete, kein Unterdrücken der Warnung, kein Release und kein Deployment.

Security: schließt GHSA-r5w3-c3gf-w53h (hoch) im AppHost und in den Integrationstests. API und Migrator enthalten das Paket nicht. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities

Keine. Reines Abhängigkeits-Update im Bereich `operations` ohne geänderte Anforderung, daher `skip_specs: true` in `.openspec.yaml`.

## Impact

- `Directory.Packages.props` und die beiden genannten Lock-Dateien.
- Komponenten: AppHost (lokale Entwicklung, Erzeugen des Compose-Modells) und Integrationstests; keine APIs oder Datenmodelle. Betrieb außerhalb der privaten Kernjourney.
