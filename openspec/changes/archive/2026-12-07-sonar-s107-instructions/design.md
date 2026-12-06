# Design

## Context

Backend- und Mobile-Instructions listen die Sonar-Regeln, die in diesem Projekt bereits Gates rot gemacht haben (Backend: S3776, S3218; Mobile: S3776, S3358). S107 (Sonar-Standard `max = 7` laut Regelmetadaten von `csharpsquid:S107` und `dart:S107`, abgerufen am 06.12.2026) fehlt, obwohl PR #713 zwei Runden daran verlor. `.github/workflows/sonar-backend.yml` nimmt S107 für `src/Gainer.Api/Mcp/**` (flache MCP-Tool-Schemas) und `OAuthController.cs` (standardisierte OAuth-Queryparameter) aus. Der lokale Dart-Check (`scripts/check_dart_cognitive_complexity.py`, `tools/dart-complexity`) prüft ausschließlich S3776.

## Goals / Non-Goals

**Goals:**
- S107, Grenze 7 und fachliche Bündelung als Abhilfe in beiden Instructions knapp nennen.
- Bestehende Ausnahmen (MCP, OAuth) als maßgeblich ausweisen.
- Lokalen S3776-Check klar von S107 abgrenzen.

**Non-Goals:**
- Kein lokaler S107-Scanner (ursprünglicher Punkt 3 des Issues).
- Kein Refactoring bestehender langer Signaturen, keine Änderung an Scanner-Konfiguration oder Quality-Profilen.
- Keine neue Regeldatei und keine Kopie unter `.claude`.

## Decisions

- **Ergänzung der vorhandenen Stellen statt neuer Regeldatei.** Backend: im bestehenden Sonar-Gate-Punkt nach S3218; Mobile: eigener Unterpunkt in der Sonar-Liste nach S3358. So bleiben die Regeln dort, wo Agenten sie bereits lesen.
- **Kein lokaler S107-Scanner.** Der heutige Treiber liefert kognitive Scores, sein Python-Vertrag validiert ausschließlich `score > 15`. Ein Parameterzähler wäre neues Regelverhalten mit Deklarations-, Konstruktor- und Ausnahmebehandlung und beträfe Treiber, JSON-Vertrag, Tests, CLI-Dokumentation und bestehende Nutzer. Er würde zudem keine Backend-Abdeckung liefern und keine Sonar-Parität belegen. S3776-CLI und Exitcodes bleiben unverändert. Alternative verworfen: Erweiterung von `tools/dart-complexity` um S107.
- **Keine Tests, die einen Instruktionssatz spiegeln.** Prüfung per Diff, `git grep -n S107` und `python3 scripts/check_skill_layers.py`.

## Risks / Trade-offs

- Ohne lokalen Check bleibt S107 erst in der CI sichtbar → die Anleitung macht die Grenze vor dem Schreiben bekannt; Sonar bleibt verbindlich.
- Längere Instructions → Formulierungen knapp halten.
