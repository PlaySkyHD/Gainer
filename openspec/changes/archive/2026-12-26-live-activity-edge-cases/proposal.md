# Proposal

## Why

Beim Abhaken von Sätzen über Sperrbildschirm, Uhr und App gibt es Randfälle, in denen die Karte veraltet ist, eine Pause ohne gespeicherten Satz läuft, ein beendetes Training wieder aufgeht oder ein Satz mit alten Vorwerten gespeichert wird (#1208, gefunden im Review zu #1188).

## What Changes

- Eine Pause mit erreichter Zielzeit geht als abgelaufen an die Live Activity; ein deshalb abgelehntes Update wird sofort statt nach 30 Sekunden neu gesendet.
- Der Pausentimer übernimmt einen Satz erst nach dessen Speichern. Scheitert es, startet keine Pause; „Erneut versuchen“ holt keine nach.
- „Timer automatisch starten“ und die Pausenvorgaben gelten auch für den ersten Satz nach einem App-Start.
- „−“ und „+“ der Live-Aktivität ändern einen Satz nicht, solange „Satz erledigt“ für ihn läuft.
- Während das iPhone ein Training beendet, warten Befehle von Uhr und Live-Aktivität; das Training bleibt beendet.
- Nach dem Zusammenführen von Übungen im laufenden Training zeigen Screen, Uhr und Karte Training und Vorwerte zum neuen Stand.
- Der Start bei gesperrtem iPhone geht spätestens mit der Rückkehr in den Vordergrund weiter.
- Ein überholter Kommentar zur Detailfreigabe beschreibt wieder, was die Karte zeigt.

Non-Goals: neue Funktionen auf Karte oder Uhr, Nachholen einer Pause, Tippen am iPhone im selben Moment wie „Beenden“, Protokoll, Server. Keine Breaking Changes. Security: keine Auswirkung; alle Zugriffe bleiben auf das lokale Konto der aktiven Sitzung begrenzt, Datenkategorien und Empfänger bleiben gleich. Zuordnung: private Kernjourney Training. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `rest-timer`: neue Anforderung „Pause erst nach gespeichertem Satz“.
- `training-session`: neue Anforderungen „Gleichzeitige Befehle von Uhr und Karte“, „Übungen im laufenden Training zusammenführen“ und „Start nach dem Entsperren fortsetzen“.

## Impact

- `apps/mobile/lib/ui/features/training/`: `workout_view_model.dart`, `active_workout_controller.dart`, `rest_timer_controller.dart`, `workout_block_card.dart`, `exercise_editor_screen.dart`, `exercise_merge_sheet.dart`, `exercise_library_screen.dart`, `muscle_map_screen.dart`
- `apps/mobile/lib/data/`: `training_preferences.dart`, `training_live_activity_coordinator.dart`, `watch_session_coordinator.dart`, gemeinsamer Verlaufs-Cache
- `apps/mobile/ios/`: `GainerLiveSetCommandCenter.swift`, `GainerLiveSetActions.swift`, `GainerMobilePlatform.swift`
