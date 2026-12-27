# Proposal

## Why

Die Reviews zu PR #1196 (#1187) fanden zwei Testlücken und einen unvollständigen Kommentar. Das Verhalten der App stimmt, ein späterer Fehler an diesen Stellen fiele aber nicht auf: ein zusätzlicher Übernahmelauf nach einer Health-Anfrage ohne Dialog und ein Tageshinweis, der nach neuen Erholungswerten auf der alten Analyse stehen bleibt.

## What Changes

- Der Test „übernimmt sofort nach dem beantworteten Dialog“ wartet das Ende des ersten Laufs ab, bevor er prüft, dass eine Anfrage ohne Dialog keinen weiteren Lauf startet. Bisher schloss sich ein falsch gestarteter Lauf dem laufenden an.
- Ein neuer Test belegt, dass der Tageshinweis nach geänderten Erholungswerten neu rechnet.
- Der Doc-Kommentar zu `SyncProtocol.CurrentVersion` nennt auch die Protokolle 21, 23 und 24.
- Die Spec hält das vorhandene Verhalten nach dem beantworteten Health-Dialog als Szenario fest.

Non-Goals: Produktcode, Protokollerhöhung und Umbau der übrigen Tests. Keine Breaking Changes. Security und Datenschutz: keine Auswirkung, weil sich nur Tests, ein Kommentar und ein Szenario ändern. Zuordnung: Erholungswerte aus Apple Health und Tageshinweis im Kalender; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `body-tracking`: Die Anforderung „Erholungswerte aus Apple Health“ bekommt das Szenario „Dialog beantwortet“; Text und bisherige Szenarien bleiben unverändert.

## Impact

- `apps/mobile/test/data/health/health_activity_importer_test.dart`
- `apps/mobile/test/ui/calendar/day_hint_view_model_test.dart`
- `src/Gainer.Contracts/Sync/SyncContracts.cs` (nur Kommentar)
- `openspec/specs/body-tracking/spec.md` (beim Archivieren)
