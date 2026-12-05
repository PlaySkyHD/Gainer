# Tasks

## 1. Spec und Kommentar

- [x] 1.1 Spec-Delta `offline-sync`: „Ein wartender Stand je Ressource“ nennt Profil, Pausenvorgaben, Körperziel, wiederverwendbare Mahlzeiten und Zielplan, mit Grund für die ersten vier (beim Zielplan sind Body und Arbeitskopie gleich); Szenario „Zwei Änderungen der Pausenvorgaben“. Prüfung: `openspec validate sync-waiting-exceptions --strict`.
- [x] 1.2 Kommentar über `forceableAggregateTypes` verweist auf die Spec-Anforderung als Ort der Ausnahmen und behauptet für Zielpläne keine fehlende Gleichheit mehr; Menge und Sendeverhalten unverändert (Diff).

## 2. Tests

- [x] 2.1 `local_sync_store_coalescing_test.dart`, Gruppe „one waiting state per resource (D1)“: für `training-rest-settings`, `body-goal`, `reusable-meal`, `nutrition-target-schedule` bleiben zwei `update`-Einträge derselben Ressource zwei Einträge in Reihenfolge.
- [x] 2.2 Wächtertest: jeder in `lib/` als `…Type`-Konstante deklarierte (auch mit Typangabe oder Zeilenumbruch) Aggregattyp außerhalb von `forceableAggregateTypes` steht in der Ausnahmeliste (fünf Typen inkl. `user-profile`). Nachweis: ein Typ aus der Liste entfernt ⇒ rot, danach zurückgenommen (beobachtet: ohne `body-goal` rot, „larger than expected“).
- [x] 2.3 `training_rest_settings_repository_test.dart`: Szenario „Zwei Änderungen der Pausenvorgaben“ (offline Aufwärmen 90, dann Normal 150 ⇒ zwei Einträge mit je einem Feld; je Sync-Lauf geht ein Eintrag hinaus, der Pull hebt die Basis des zweiten auf 1; danach hat der Server beide Werte, kein Konflikt).
- [x] 2.4 `flutter test test/data/sync/local_sync_store_coalescing_test.dart test/data/timer/training_rest_settings_repository_test.dart`, `flutter analyze`, `dart format --set-exit-if-changed` auf die geänderten Dateien grün.
