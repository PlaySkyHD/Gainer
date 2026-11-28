# Proposal

## Why

Übungen wie die Außenrotation am Kabelzug trainieren vor allem die Rotatorenmanschette. Die feste Muskelliste kennt sie nicht. Solche Übungen lassen sich deshalb nur falsch (hintere Schulter) oder gar nicht zuordnen, und die Muskelkarte zeigt ihr Volumen nicht.

## What Changes

- Neuer Muskelschlüssel `rotatorCuff` („Rotatorenmanschette“) als 18. Region, in `MuscleKeys` (Backend) und im Dart-Enum `Muscle` direkt nach `rearDelts`.
- Validierung, KI-Muskelvorschlag (JSON-Schema aus `MuscleKeys.Known`), Muskelvolumen und das MCP-Tool `get_muscle_volume` übernehmen den Schlüssel automatisch; die Tool-Beschreibung nennt 18 Muskeln.
- Muskelauswahl: Gruppe „Rücken“ mit der Rotatorenmanschette direkt nach der hinteren Schulter.
- Körperkarte: neue Fläche auf dem Schulterblatt in der Rückansicht (siehe Design). Ein Tipp trifft die oben gemalte Fläche.
- Vorwärtskompatibilität: Die App behält unbekannte Muskelschlüssel einer neueren Version und schickt sie beim Speichern unverändert zurück.
- KI-Vorschlag: Unbekannte Schlüssel sind kein Formatfehler; ohne bekannten Muskel zeigt das Sheet einen Hinweis.
- Gemeinsame Fixture `contracts/fixtures/muscle-volume.json` mit 18 Muskeln und einem Gleichstand zwischen Rotatorenmanschette und Bauch.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: „Muskeln einer Übung“ nennt 18 Regionen, die Reihenfolge und Szenarien für die Rotatorenmanschette und unbekannte Schlüssel; „Muskeln im Dialog mit der KI ermitteln“ nennt 18 Schlüssel und den Fall nur unbekannter Muskeln.
- `ai-connector`: Szenario „Muskelvolumen“ nennt 18 Muskeln.

## Impact

`Gainer.Core/Training/MuscleKeys.cs`, `Gainer.Api/Mcp/GainerStatisticsTools.cs`, `apps/mobile/lib/domain/models/training/muscles.dart`, `apps/mobile/lib/ui/features/training/body_map.dart`, `exercise_catalog_model.dart`, Editor, Validierung, KI-Sheet und `muscle_suggestion_service.dart`, Fixture und Tests auf beiden Seiten. Keine Migration (Muskeln liegen als Textlisten vor), keine neue Sync-Ressource, kein neuer HTTP-Vertrag. Der Katalog bekommt keine neue Übung.
