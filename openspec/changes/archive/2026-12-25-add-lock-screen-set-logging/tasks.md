## 1. Gemeinsame Prüfregeln

- [x] 1.1 `WorkoutSetCommands` aus `WatchSessionCoordinator` ziehen, Uhr umstellen, Befehle nacheinander ausführen (`live_set_command_runner_test.dart`, vorhandene Uhr-Tests)
- [x] 1.2 Pausentimer: erreichten Ablauf vor dem Pausenstart übernehmen (`rest_timer_auto_start_test.dart`, zuerst rot)

## 2. Live-Aktivität in Dart

- [x] 2.1 Zustand mit Satzeingabe und „alle erledigt“ für alle Übungsarten (`training_live_activity_coordinator_test.dart`)
- [x] 2.2 Befehle abholen, ausführen und Ergebnis melden (`live_set_command_runner_test.dart`), Anbindung an das Konto (`mobile_auth_controller_test.dart`)
- [x] 2.3 Pigeon-Vertrag und Abbildung (`pigeon_native_features_platform_test.dart`)

## 3. iOS

- [x] 3.1 Schritte, Übernahmeregel und Doppeltipp-Schutz in `ios/Shared` (`LiveSetEntryTests`, `scripts/check_shared_swift.sh`)
- [x] 3.2 Intents, Befehlsschlange und Warten auf Dart (`LiveSetCommandTests` im CI-Job `iOS Simulator XCTest`)
- [x] 3.3 Sitzung bei gesperrtem Gerät erst nach dem Entsperren lesen (CI-Job `iOS Simulator build`, zeilenweises Review; Nachweis am Gerät in #1188)
- [x] 3.4 Bedienzeile auf Karte und Dynamic Island, große Schrift, VoiceOver (CI-Job `iOS Simulator build`, Review gegen den Entwurf)

## 4. App-Oberfläche

- [x] 4.1 Fußzeile im Trainingsmenü (`workout_menu_meta_test.dart`; kein Golden zeigt das Menü)
