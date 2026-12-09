# Tasks

## 1. Repository-Regel

- [x] 1.1 `BodyRepository.autoImportHealthWeight` (über `commitMutation` und das Ledger `health-ledger:body-mass`): Tag ohne Check-in legt einen Check-in nur mit Gewicht an; ein gespeichertes Gewicht wird nur ersetzt, wenn es ein Health-Wert des Tages ist (fremde Messung des Tages oder Ledger-Eintrag desselben Tages mit diesem Gewicht); gleiche Werte schreiben nichts; bekannte Proben sind Duplikate. Der manuelle Import vermerkt das Gewicht im Ledger. Prüfung: `test/data/health/health_weight_sync_test.dart` (Kriterien 1, 3, 4, 8).

## 2. Automatische Übernahme

- [x] 2.1 `HealthWeightSync` in `lib/data/repositories/health/health_weight_sync.dart`: 90 Tage einschließlich heute, je Tag jüngste fremde Messung, eigene Proben nie, ein Lauf zur Zeit, Start und Rückkehr über `AppLifecycleListener`, still bei Fehlern, Änderungsmeldung als `Listenable`. Prüfung: `health_weight_sync_test.dart` (Kriterien 1, 2, 5, 8).
- [x] 2.2 Installationsmerker für die Gewichts-Leseanfrage und Schalter „Gewicht automatisch übernehmen“ (Standard an) in den Installationsmetadaten; Check-in-Dialog (`CheckInHealthCoordinator.load`) und manueller Import (`HealthReviewCoordinator.prepareWeightReview`) setzen den Merker. Prüfung: `health_weight_sync_test.dart` (Kriterien 6, 7) (Tests „der Health-Dialog im Check-in setzt den Merker“, „der manuelle Gewichtsimport setzt den Merker“).

## 3. Verdrahtung und Oberfläche

- [x] 3.1 `MobileAuthController`/`AccountScope` erzeugen die Übernahme neben dem Aktivitätsimport und aktivieren sie nach dem ersten Sync-Versuch; `BodyViewModel` und `CalendarScreen` lösen sie beim Laden aus und laden nach einer Übernahme neu. Prüfung: `test/ui/body/body_view_model_weight_sync_test.dart`, `test/ui/calendar/calendar_weight_sync_test.dart`.
- [x] 3.2 Schalter in „Mehr → Apple Health“ mit Fußzeile zum Server-Sync; Einschalten fragt den Gewicht-Lesezugriff an und übernimmt danach. Prüfung: `test/ui/body/health_review_weight_auto_import_test.dart`.

## 4. MCP-Hinweise

- [x] 4.1 `GainerMcpGuidance.Instructions` und Skill `fitness-data-principles` nennen das Gewicht unter den Werten, die beim Öffnen der App aus Apple Health ankommen. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests`.

## 5. Nacharbeit aus dem Review

- [x] 5.1 Übernahme nur nach einem vollständigen Pull der aktuellen Vordergrundphase: `HealthWeightSync.onPullCompleted` aus `AccountScope` nach `pullCompleted`, Rücksetzen beim Verlassen der App, `run` ohne Pull wirkungslos. Prüfung: `test/data/health/health_weight_server_pull_test.dart` (Server-Eingabe bleibt), `health_weight_sync_test.dart` Gruppe „Erst nach vollständigem Pull“, `test/data/services/mobile_auth_controller_test.dart` Gruppe „Gewicht aus Apple Health“ (ohne Pull, nach Pull, nach Abmeldung).
- [x] 5.2 Ausschalten beendet einen laufenden Lauf: Schalter vor jedem Tag und im Commit-Guard prüfen. Prüfung: `health_weight_sync_test.dart` „Ausschalten während eines Laufs schreibt keinen weiteren Tag“.
