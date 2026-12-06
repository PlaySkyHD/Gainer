# Proposal

## Why

Das Koffein-Sheet aus #709 zeigt die geschätzte Restmenge und die Toleranzlinie, sagt aber nicht, was das für den Schlaf bedeuten kann. Nutzer sollen unter dem Diagramm verstehen, ob ihr Koffein am Abend voraussichtlich ins Gewicht fällt und wie Koffein laut Studien im Mittel auf den Schlaf wirkt (Issue #716).

## What Changes

- Tageshinweis direkt unter dem Diagramm ersetzt „Zur Schlafenszeit voraussichtlich über deiner Toleranz“: genau ein Satz mit Restmenge R und Toleranz T (gerundet wie bisher), über (R > T, mit Symbol) oder unter (R ≤ T), für heute und künftige Tage „voraussichtlich“, für vergangene Tage „rechnerisch“ in der Vergangenheit. Reine, testbare Satzlogik.
- Einklappbarer Bereich „Wie wirkt Koffein auf den Schlaf?“ über dem Schätzungshinweis, bei jedem Öffnen eingeklappt: Studienwerte (Gardiner et al. 2023) als Liste, die Abstände Kaffee ≈ 9 h und Pre-Workout ≈ 13 h, „Durchschnittswerte aus Studien, nicht deine persönliche Wirkung.“ und die Quelle. Texte als Konstanten an einer Stelle.
- MCP `get_caffeine`: der Hinweis über der Toleranz heißt `hints.exceedsToleranceAtBedtime` (bisher `hints.overTolerance`, gleiche Bedeutung); die Tool-Beschreibung nennt die Studienwerte als Durchschnitt mit Quelle und verbietet persönliche Minutenangaben. Skill `fitness-data-principles` entsprechend ergänzt.

### Non-Goals

- Persönliche Schlafprognosen in Minuten, Hinweis „letzter Kaffee bis“, Verknüpfung mit gemessenen Schlafdaten, Benachrichtigungen.
- Änderungen an Kurve, Rundung, Einstellungen oder Fixture-Formel.

### Breaking Changes

- MCP: `get_caffeine` liefert `hints.exceedsToleranceAtBedtime` statt `hints.overTolerance`. Ein zweites gleichbedeutendes Feld würde den Assistenten nur verwirren; das Tool-Schema wird bei jeder Verbindung neu gelesen, ein anderer Konsument existiert nicht.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `meal-tracking`: Anforderung „Koffein-Hinweise“ geändert (Tageshinweis statt Toleranzhinweis), neue Anforderung „Koffein und Schlaf“ (Infobereich).
- `ai-connector`: neue Anforderung „Koffein-Schlafhinweis über MCP“.

## Impact

- App: `lib/domain/models/nutrition/caffeine_sleep.dart` (neu: Satzlogik und Texte), `lib/ui/features/nutrition/caffeine_sheet.dart`, `nutrition_view_model.dart` (vergangener Tag); Unit-, Widget- und Golden-Tests.
- Backend: `src/Gainer.Api/Mcp/GainerCaffeineTools.cs`, `src/Gainer.Api/Mcp/Skills/fitness-data-principles/SKILL.md`, `tests/Gainer.IntegrationTests/ConnectorFlowTests.Caffeine.cs`.
- Keine Migration, kein Sync-Vertrag, keine neuen Daten oder Empfänger; Datenschutzerklärung und Privacy Manifeste unverändert. Private Kernjourney (Ernährung).
