# Design

## Context

Paketversionen stehen zentral in `Directory.Packages.props`, alle Projekte restoren mit Lock-Dateien. `CentralPackageTransitivePinningEnabled` ist an.

## Goals / Non-Goals

**Goals:**
- Kein NU1901–NU1904 beim Restore mit `--locked-mode`.

**Non-Goals:**
- Fachliche Änderungen, neue Aspire-Version, Release, Deployment.

## Decisions

- Ein zentraler `PackageVersion`-Eintrag hebt die transitive Version auf 18.1.2 an, wie heute schon bei `MessagePack`. Ein `PackageReference` ist nicht nötig.
- Verworfen: die Aspire-Pakete anheben (größerer Umfang als nötig) und die Warnung unterdrücken (lässt die Lücke offen).

## Risks / Trade-offs

- Der Eintrag hält YamlDotNet fest, auch wenn Aspire später eine neuere Version verlangt. Der Restore meldet das dann als Herabstufung (NU1109), und der Eintrag wird angehoben oder entfernt.
- Aspire erzeugt mit YamlDotNet das Compose-Modell. Abgesichert durch den CI-Job „Publish Aspire Docker Compose model“ und die Integrationstests.
