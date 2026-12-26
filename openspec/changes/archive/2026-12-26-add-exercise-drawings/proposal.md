## Why

Der Katalog hat 1.176 Übungen, aber nur Namen und kurze Texte (#1190). Wer eine Übung nicht am Namen erkennt, muss außerhalb der App nachsehen.

## What Changes

- 77 Katalogübungen zeigen in der Übungsansicht eine animierte Strichzeichnung und in der Übungsauswahl ein kleines Standbild, offline und in den Farben der Farbwelt.
- 63 Zeichnungen aus dem Workout Guide (Commit `aac599224bb9780305239607ef98540b7e0ce389`), nur solche, deren beide Phasen als Everkinetic-Zeichnung belegt sind; CC BY-SA 4.0.
- Eine geprüfte, durch Tests gesicherte Zuordnung über die dauerhafte Katalog-UUID.
- „Lizenzen“, `THIRD_PARTY_NOTICES.md` und die Drittanbieter-Regeln nennen Urheber, Lizenz, Quelle und Änderungen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: Zeichnung in Übungsansicht und Übungsauswahl, geprüfte Zuordnung, Herkunft und Lizenz.

## Non-Goals

Zeichnungen in Übungsverwaltung, Statistik, laufendem Training, Mobilitätskatalog, Uhr oder geteilten Seiten; Videos, eigene Fotos; die 226 Übungen der Quelle ohne belegte Herkunft; Änderungen an Server, API oder Sync.

## Impact

- App: `lib/domain/models/training/exercise_drawings.dart`, `lib/ui/features/training/`, `lib/ui/features/licenses/`, `assets/exercises/`, `tool/extract_exercise_drawings.py`.
- Abhängigkeit: `path_parsing` 1.1.0 (MIT, reines Dart).
- `pubspec.yaml` und `pubspec.lock` ändern sich, deshalb läuft der native CI-Job mit. Kein Swift.
