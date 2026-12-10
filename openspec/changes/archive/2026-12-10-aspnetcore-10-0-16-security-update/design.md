# Design

## Context

Die Versionen der Microsoft-Pakete stehen zentral in `Directory.Packages.props`; alle Projekte restoren mit Lock-Dateien. Die Dockerfiles bauen mit dem SDK-Image `sdk:10.0.404` und laufen auf `aspnet:<patch>`, beide per Digest gepinnt.

## Goals / Non-Goals

**Goals:**
- Kein NU1901–NU1904 beim Restore mit `--locked-mode`.
- Pakete und Laufzeit-Image auf derselben gepatchten Version 10.0.16.

**Non-Goals:**
- Fachliche Änderungen, SDK-Wechsel, Release, Deployment.

## Decisions

- Die ganze Patch-Reihe 10.0.15 zieht auf 10.0.16 mit. Pflicht sind `Microsoft.AspNetCore.Identity.EntityFrameworkCore` (GHSA-47j5-f64q-w7xc) und `System.Formats.Cbor` (GHSA-jhxf-6qff-p2jg); ohne sie scheitert der Restore mit NU1902 beziehungsweise NU1903. Die übrigen fünf Pakete ziehen mit, damit die Reihe einheitlich bleibt und keine gemischten transitiven Versionen entstehen. Alle sieben liegen in 10.0.16 auf NuGet. Verworfen: nur die beiden betroffenen Pakete anheben.
- `System.Text.Json` und `Microsoft.Bcl.Cryptography` aus GHSA-jhxf-6qff-p2jg stehen in keiner Lock-Datei; sie kommen aus dem Shared Framework, das mit dem Laufzeit-Image auf 10.0.16 steht.
- Ausnahme: das lokale Werkzeug `dotnet-ef` in `.config/dotnet-tools.json` bleibt auf 10.0.15. Es steht in keiner Advisory, CI und Deploy nutzen es nicht, und Dependabot hebt es wie bisher zusammen mit den EF-Paketen an. Bis dahin meldet `dotnet ef` nur eine Versionswarnung.
- Das Laufzeit-Image wird mit dem Digest der Manifestliste gepinnt (`sha256:e4f02c02…`), wie bisher bei 10.0.15. Damit bleibt das Image für alle Architekturen reproduzierbar. Das Image enthält ASP.NET Core und .NET 10.0.16 und schließt so die Laufzeitteile beider Advisories.
- Das SDK-Image bleibt `10.0.404`: Restore und Build brauchen kein neueres SDK, die Advisory betrifft nur Pakete und Laufzeit.

## Risks / Trade-offs

- Ein Patch-Update kann Verhalten im Detail ändern. Abgesichert durch Build, die betroffenen Backend-Tests und die vollständige CI am PR.
