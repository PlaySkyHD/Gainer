# Proposal

## Why

Abgeschlossene Krafttrainings und Cardio-Einheiten landen heute nur nach einem Tipp in Apple Health (Krafttraining über „Mehr → Apple Health“, Cardio über die Detailansicht). Spätere Änderungen erreichen Apple Health nicht, und eine in Gainer gelöschte Einheit bleibt dort stehen (#787). Der Nutzer hat entschieden: automatisch sichern, Schalter standardmäßig an, Ändern und Löschen werden mitgezogen.

## What Changes

- Neuer Schalter „Trainings automatisch sichern“ in „Mehr → Apple Health“, je Installation, standardmäßig an. Er gilt für Krafttraining und Cardio.
- Neuer `HealthWorkoutAutoExporter`: exportiert eigene abgeschlossene Einheiten ohne Nutzeraktion. Krafttraining erst serverbestätigt (`serverVersion > 0`), Cardio nach dem Speichern. Abgleichslauf beim Öffnen, bei Rückkehr in die App, nach jedem Sync mit Änderungen und nach jeder lokalen Cardio-Änderung; berücksichtigt Einheiten der letzten 35 Tage. Ein Lauf zur Zeit.
- Ändern: Krafttraining mit höherer Server-Version als im Ledger, Cardio mit geänderten Export-Inhalten (Inhalts-Hash im Ledger, Version mindestens Ledger-Version + 1) wird neu exportiert und ersetzt den Health-Eintrag.
- Löschen: Eine in Gainer gelöschte, früher exportierte Einheit (gelöschtes Aggregat, Sync-Tombstone oder nie bestätigter, lokal entfernter Cardio-Export) wird in Apple Health gelöscht, nur Gainers eigenes Workout mit seinem Sync-Identifier samt zugeordneten Proben. Ledger-Status `deleted`, Fehler als `deleteFailed` wiederholbar.
- Berechtigung: keine Anfrage beim Öffnen. Ist der Workout-Schreibzugriff noch nicht bestimmt, fragt Gainer einmal direkt nach dem Beenden eines Trainings oder einer Cardio-Einheit (ein Systemdialog für Workout, Puls, Distanz, Energie). Dasselbe gilt, wenn das Workout schon erlaubt ist, Puls, Distanz oder Energie aber noch offen sind; bis dahin sichern automatische Läufe kein Cardio. Ohne Berechtigung oder mit ausgeschaltetem Schalter passiert nichts; die manuellen Export-Wege bleiben.
- Aus Apple Health importierte Cardio-Einheiten werden nie exportiert (bestehende Regel).
- Nativ: Pigeon-Methoden `workoutWriteAccess()`, `workoutSyncAuthorizationPending()` (ohne Dialog: ob der Cardio-Dialog noch etwas fragen würde) und `deleteExportedWorkout(syncIdentifier)`. Ein Cardio-Re-Export entfernt danach die Pulsproben, Distanz und Energie der ersetzten Version, damit nichts doppelt zählt.
- Fehler blockieren nie Speichern oder Beenden; die Cardio-Detailansicht zeigt weiter „In Apple Health gesichert“ bzw. den Fehler.

Non-Goals: Pulsdaten für Krafttraining, Import von Krafttrainings aus Apple Health, Hintergrundausführung bei geschlossener App, Server- oder MCP-Änderungen (der Export bleibt lokal auf dem Gerät). Security: keine neuen Endpunkte, keine Secrets, keine Fitnessdaten in Logs; HealthKit lässt die App nur eigene Objekte löschen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `body-tracking`: „Expliziter idempotenter Workout-Export“ lässt neben dem bestätigten manuellen Export den automatischen zu; neue Anforderung „Krafttrainings automatisch in Apple Health sichern“.
- `cardio`: „Export nach Apple Health“ wird automatisch, mit Ändern und Löschen.

## Impact

- `apps/mobile/lib/data/repositories/health/` (neuer Auto-Exporter, Einstellung, gemeinsame Ledger-Regel, Coordinator, Cardio-Exporter), `lib/data/repositories/sync/local_sync_store.dart` (Metadaten nach Präfix lesen)
- `apps/mobile/lib/data/services/platform/` (Port, Pigeon-Adapter, generierter Code), `apps/mobile/pigeons/mobile_platform_api.dart`
- `apps/mobile/ios/Runner/native/NativeHealthKit.swift`, `GainerMobilePlatform.swift`, `MobilePlatformApi.g.swift`, `ios/RunnerTests/RunnerTests.swift`
- `apps/mobile/lib/data/services/auth/mobile_auth_controller.dart` (Verdrahtung), `lib/ui/features/body/health/health_review_screen_cupertino.dart` (Schalter), `lib/ui/core/shell/mobile_shell.dart`, `lib/ui/features/training/active_workout_controller.dart`, `workout_view_model.dart`, `lib/ui/features/cardio/cardio_session_controller.dart` (Auslöser nach dem Beenden)
- Tests unter `apps/mobile/test/data/health`, `test/data/body`, `test/data/cardio`, `test/data/services/platform`, `test/ui/body`, `test/ui/cardio`, `test/ui/training/workout_view_model_test.dart`
- `apps/mobile/docs/parity-and-data-flows.md` (Zeile Workout-Export)
- `openspec/specs/body-tracking/spec.md`, `openspec/specs/cardio/spec.md` (beim Archivieren)
