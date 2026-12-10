# Proposal

## Why

Die Advisory GHSA-47j5-f64q-w7xc (CVE-2026-136581, ASP.NET Core Denial of Service, veröffentlicht 2026-12-10) betrifft `Microsoft.AspNetCore.Identity.EntityFrameworkCore`, transitiv `Microsoft.Extensions.Identity.Core` 10.0.15 und die ASP.NET-Core-Laufzeit unter 10.0.16. Weil `Directory.Build.props` Warnungen als Fehler behandelt und die Dockerfiles mit `--locked-mode` restoren, scheitert der CI-Job „Container images“ mit NU1902 auf main und jedem PR (Lauf 48501704974). Das Laufzeit-Image `mcr.microsoft.com/dotnet/aspnet:10.0.15` ist ebenfalls betroffen.

Am selben Tag erschien GHSA-jhxf-6qff-p2jg (CVE-2026-128145, hoch). Sie betrifft `System.Formats.Cbor`, `System.Text.Json`, `Microsoft.Bcl.Cryptography` und die .NET-Laufzeit bis 10.0.15. `System.Formats.Cbor` 10.0.15 löst in `tests/Gainer.IntegrationTests` NU1903 aus und macht den CI-Job „Backend analysis“ rot (Lauf 48503942570). Beide Advisories sind in 10.0.16 behoben. Issue #882.

## What Changes

- `Directory.Packages.props`: die Patch-Reihe 10.0.15 (`Microsoft.AspNetCore.Identity.EntityFrameworkCore`, `Microsoft.AspNetCore.OpenApi`, `Microsoft.AspNetCore.TestHost`, `Microsoft.EntityFrameworkCore`, `Microsoft.EntityFrameworkCore.Design`, `Microsoft.Extensions.ApiDescription.Server`, `System.Formats.Cbor`) einheitlich auf 10.0.16.
- Alle `packages.lock.json` neu erzeugt.
- `deploy/Dockerfile.api` und `deploy/Dockerfile.migrator`: Laufzeit-Image `mcr.microsoft.com/dotnet/aspnet:10.0.16`, gepinnt per Digest.

Non-Goals: keine fachlichen Änderungen, kein SDK-Image-Wechsel (Restore und Build brauchen ihn nicht), keine Regel für den Umgang mit Advisory-Fehlern in pr-delivery (#881), kein Release und kein Deployment.

Security: schließt GHSA-47j5-f64q-w7xc (mittel) und GHSA-jhxf-6qff-p2jg (hoch) in Paketen und Laufzeit. Breaking Changes: keine; Patch-Update innerhalb von .NET 10.

## Capabilities

### New Capabilities

### Modified Capabilities

Keine. Reines Abhängigkeits-Update ohne geänderte Anforderung, daher `skip_specs: true` in `.openspec.yaml`.

## Impact

- `Directory.Packages.props`, alle `packages.lock.json`, `deploy/Dockerfile.api`, `deploy/Dockerfile.migrator`.
- Backend-Komponenten: API und Migrator laufen auf der gepatchten Laufzeit; keine APIs oder Datenmodelle ändern sich. Betrieb außerhalb der privaten Kernjourney.
