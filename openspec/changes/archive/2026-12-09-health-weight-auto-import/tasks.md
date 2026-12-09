# Tasks

## 1. Repository-Regel

- [x] 1.1 `BodyRepository.autoImportHealthWeights` (über `commitMutation` und das Ledger `health-ledger:body-mass`): Tag ohne Check-in legt einen Check-in nur mit Gewicht an; ein gespeichertes Gewicht wird nur ersetzt, wenn es ein Health-Wert des Tages ist (fremde Messung des Tages oder Ledger-Eintrag desselben Tages mit diesem Gewicht); gleiche Werte schreiben nichts; bekannte Proben sind Duplikate. Der manuelle Import vermerkt das Gewicht im Ledger. Prüfung: `test/data/health/health_weight_sync_test.dart` (Kriterien 1, 3, 4, 8).

## 2. Automatische Übernahme

- [x] 2.1 `HealthWeightSync` in `lib/data/repositories/health/health_weight_sync.dart`: 90 Tage einschließlich heute, je Tag jüngste fremde Messung, eigene Proben nie, ein Lauf zur Zeit, Ende der Vordergrundphase über `AppLifecycleListener.onHide` (Start nach dem Pull siehe 5.1), still bei Fehlern, Änderungsmeldung als `Listenable`. Prüfung: `health_weight_sync_test.dart` (Kriterien 1, 2, 5, 8).
- [x] 2.2 Installationsmerker für die Gewichts-Leseanfrage und Schalter „Gewicht automatisch übernehmen“ (Standard an) in den Installationsmetadaten; Check-in-Dialog (`CheckInHealthCoordinator.load`) und manueller Import (`HealthReviewCoordinator.prepareWeightReview`) setzen den Merker. Prüfung: `health_weight_sync_test.dart` (Kriterien 6, 7) (Tests „der Health-Dialog im Check-in setzt den Merker“, „der manuelle Gewichtsimport setzt den Merker“).

## 3. Verdrahtung und Oberfläche

- [x] 3.1 `MobileAuthController`/`AccountScope` erzeugen die Übernahme neben dem Aktivitätsimport und aktivieren die Phasenzählung beim Öffnen des Kontos (siehe 5.10); `BodyViewModel` und `CalendarScreen` lösen sie beim Laden aus und laden nach einer Übernahme neu. Prüfung: `test/ui/body/body_view_model_weight_sync_test.dart`, `test/ui/calendar/calendar_weight_sync_test.dart`.
- [x] 3.2 Schalter in „Mehr → Apple Health“ mit Fußzeile zum Server-Sync; Einschalten fragt den Gewicht-Lesezugriff an und übernimmt danach. Prüfung: `test/ui/body/health_review_weight_auto_import_test.dart`.

## 4. MCP-Hinweise

- [x] 4.1 `GainerMcpGuidance.Instructions` und Skill `fitness-data-principles` nennen das Gewicht unter den Werten, die beim Öffnen der App aus Apple Health ankommen. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests`.

## 5. Nacharbeit aus dem Review

- [x] 5.1 Übernahme nur nach einem vollständigen Pull der aktuellen Vordergrundphase: `HealthWeightSync.onPullCompleted` aus `AccountScope` nach `pullCompleted`, Rücksetzen beim Verlassen der App, `run` ohne Pull wirkungslos. Prüfung: `test/data/health/health_weight_server_pull_test.dart` (Server-Eingabe bleibt), `health_weight_sync_test.dart` Gruppe „Erst nach vollständigem Pull“, `test/data/services/mobile_auth_controller_test.dart` Gruppe „Gewicht aus Apple Health“ (ohne Pull, nach Pull, nach Abmeldung).
- [x] 5.2 Ausschalten beendet einen laufenden Lauf: Schalter vor jedem Tag und im Commit-Guard prüfen. Prüfung: `health_weight_sync_test.dart` „Ausschalten während eines Laufs schreibt keinen weiteren Tag“.
- [x] 5.3 Check-ins einmal je Lauf lesen statt je Tag; beibehaltene Tage nicht ins Ledger, damit ein später zum Health-Wert gewordener Tag noch übernommen wird. Prüfung: `health_weight_sync_test.dart` Gruppe „Aufwand je Lauf“.
- [x] 5.4 Vordergrundphase zählen: `AccountScope` merkt sich beim Start eines Syncs `foregroundPhase` und übergibt sie an `onPullCompleted`; ein vor dem Verlassen begonnener Pull zählt nicht. Prüfung: `health_weight_sync_test.dart` „ein Pull, der vor dem Verlassen der App begann, zählt nach der Rückkehr nicht“.
- [x] 5.5 Ein Lauf merkt sich seine Phase und prüft sie vor dem Schreiben und vor jedem Tag; der erste Pull einer neuen Phase startet nach einem alten Lauf einen eigenen. Prüfung: `health_weight_sync_test.dart` „ein Lauf, der vor dem Verlassen der App begann, schreibt nach der Rückkehr nichts“, „der Pull der neuen Phase bekommt nach einem alten Lauf einen eigenen“.
- [x] 5.6 Schließt sich der Konto-Sync einem laufenden Repository-Lauf an (etwa vom Sync-Bildschirm), ist dessen Startphase unbekannt: `SyncRepository.joinsRunningSync`, sein Pull zählt nicht. Prüfung: `mobile_auth_controller_test.dart` „ein Sync, der vor dem Verlassen der App begann, zählt auch mitgenutzt nicht“.
- [x] 5.7 Scheitert das Speichern beim Ausschalten, gilt der gespeicherte Wert weiter und Läufe bleiben möglich. Prüfung: `health_weight_sync_test.dart` „scheitert das Speichern beim Ausschalten, bleibt die Übernahme an“.
- [x] 5.8 Ein automatischer Lauf je Vordergrundphase: Kalender und Körper-Tab laden über `runIfDue`, das nach einem Lauf mit gelesenem Apple Health nichts mehr liest. Prüfung: `health_weight_sync_test.dart` „der erste Pull beim Öffnen übernimmt, weitere Pulls lesen nicht erneut“, „ein Lauf ohne Freigabe zählt nicht: das nächste Laden holt ihn nach“; `mobile_auth_controller_test.dart` „weitere Syncs derselben Vordergrundphase lesen Apple Health nicht erneut“.
- [x] 5.9 Ganzzahlige Kalorien-, Makro-, Schritt- und Schlafwerte gezogener Server-Check-ins (JSON ohne Nachkommastellen) beim Ersetzen des Gewichts als `num` lesen; vorher fiel der Tag still aus, auch beim manuellen Import. Prüfung: `test/data/health/health_weight_server_pull_test.dart` „ganzzahlige Server-Werte des Tages bleiben beim Ersetzen erhalten“.
- [x] 5.10 Die Phasenzählung beginnt beim Öffnen des Kontos, nicht erst nach dem ersten Sync-Versuch: Verlässt der Nutzer die App während des ersten Pulls, gibt dieser nichts frei. Prüfung: `mobile_auth_controller_test.dart` „ein erster Pull, während dessen der Nutzer die App verlässt, gibt die Übernahme nicht frei“.
