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

- Die ganze Patch-Reihe 10.0.15 zieht auf 10.0.16 mit, nicht nur das betroffene Identity-Paket. Alle sieben Pakete liegen in 10.0.16 auf NuGet; eine einheitliche Reihe vermeidet gemischte transitive Versionen. Verworfen: nur `Microsoft.AspNetCore.Identity.EntityFrameworkCore` anheben.
- Das Laufzeit-Image wird mit dem Digest der Manifestliste gepinnt (`sha256:e4f02c02…`), wie bisher bei 10.0.15. Damit bleibt das Image für alle Architekturen reproduzierbar.
- Das SDK-Image bleibt `10.0.404`: Restore und Build brauchen kein neueres SDK, die Advisory betrifft nur Pakete und Laufzeit.

## Risks / Trade-offs

- Ein Patch-Update kann Verhalten im Detail ändern. Abgesichert durch Build, die betroffenen Backend-Tests und die vollständige CI am PR.
