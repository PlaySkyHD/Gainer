# Design

## Pulsquelle „Apple Watch“

Die Uhr ist eine Pseudo-Quelle mit der festen ID `apple-watch` im bestehenden Vertrag `connectHeartRateSensor` / `readHeartRateStatus`. So bleiben Entwurf (`sensorId`, `sensorName`), Wiederverbinden nach dem Neustart und die Dart-Pipeline unverändert. `NativeHeartRateMonitor` behandelt diese ID ohne Bluetooth: kein Central, kein Scan; `connectionState` ist `connected`, solange der letzte Watch-Wert höchstens 10 s alt ist, mit laufender Überwachung sonst `connecting` (noch kein Wert) bzw. `reconnecting`, ohne Überwachung `idle`. Watch-Werte laufen durch denselben `handle(_:at:)` wie Gurtwerte: Sequenz, Zeit, bpm, leere RR-Liste, Zonenalarm, Sprachansage und Live Activity wirken gleich.

Verfügbarkeit liefert `readWatchAvailability` aus `WCSession.isPaired` und `isWatchAppInstalled` (nur iOS, erst nach Aktivierung gültig). Die Sensorwahl zeigt die Zeile „Apple Watch“ nur bei beiden Werten, sonst eine kurze Erklärung im Footer.

## Verbindung iPhone ↔ Uhr

- `ios/Shared/GainerWatchContracts.swift` gehört zu Runner und GainerWatch: `GainerWatchState` (Codable) und `GainerWatchMessage` (Puls, Befehl). Übertragen wird JSON als `Data` unter einem festen Schlüssel; beide Seiten dekodieren defensiv und verwerfen Unbekanntes.
- iPhone → Uhr: Zustand per `updateApplicationContext` (kommt auch an, wenn die Uhr gerade nicht erreichbar ist) und zusätzlich per `sendMessage`, wenn sie erreichbar ist.
- Uhr → iPhone: Puls und Befehle per `sendMessage`. Das weckt die iOS-App im Hintergrund. Puls wird nicht gepuffert: ein verlorener Wert ist eine Lücke wie beim Gurt.
- Befehle tragen die Session-ID der Einheit. Das iPhone führt einen Befehl nur aus, wenn die ID zur laufenden Einheit passt (Cardio-Entwurf bzw. aktives Training); alles andere wird verworfen. Den Nutzer leitet Dart wie immer aus der aktiven Kontositzung ab.
- Start: Dart ruft `startWatchWorkout(kind, activityType)`, Swift baut eine `HKWorkoutConfiguration` (Cardio je Sportart, Krafttraining `traditionalStrengthTraining`, Ruhemessung `mindAndBody`, immer `indoor`, damit die Uhr kein GPS nutzt) und ruft `startWatchApp(toHandle:)`. Der Zustand wird vorher gesendet, damit die Uhr beim Start schon weiß, was läuft.
- Ende: Zustand `idle` beendet auf der Uhr die Sitzung (`end()`), danach `discardWorkout()`. Ohne passende iPhone-Einheit zeigt die Uhr „Keine Einheit auf dem iPhone“ und „Schließen“, das die eigene Sitzung lokal beendet.

## Dart

- Port `WatchPlatform` in `watch_platform.dart` (eigene Datei, damit bestehende Fakes von `HealthPlatform` und `HeartRatePlatform` unverändert bleiben): Verfügbarkeit, Start, Zustand, Befehle als Stream, SDNN-Berechtigung und -Lesen.
- `WatchSessionCoordinator` (kontobezogen, wie `TrainingLiveActivityCoordinator`): beobachtet Cardio-Controller, aktives Training mit Pausentimer und die Ruhemessung, baut den Zustand, sendet ihn nur bei Änderung und startet die Watch-App einmal je neuer Einheit, wenn die gemerkte Quelle `apple-watch` ist. Er führt die Befehle aus.
- Krafttraining „Satz erledigt“ = Tipp auf den Satzstatus: Vorwerte in die leeren Felder des nächsten offenen Satzes. Der Coordinator nutzt das `WorkoutViewModel` des offenen Trainingsscreens (am `ActiveWorkoutController` angemeldet), sonst ein kurzlebiges eigenes. Die Uhr bietet den Knopf nur an, wenn die Vorwerte den Satz vollständig machen; sonst steht dort „Werte am iPhone eintragen“.
- Krafttraining „Beenden“: Ist der Trainingsscreen offen, läuft sein Ablauf (Fehlwerte-Dialog, Zusammenfassung). Sonst: ohne Fehlwerte direkt beenden, mit Fehlwerten das Training öffnen und dort den Dialog zeigen.
- Cardio „Beenden“: ab 60 s `finish()` direkt (funktioniert auch im Hintergrund); die Live-Ansicht übernimmt eine anderswo gestartete Erholung und zeigt danach die Einheit. Unter 60 s merkt der Controller die Anfrage, die Shell öffnet die Live-Ansicht, und diese stellt die übliche Frage.
- Während der Erholung (60 s nach dem Speichern) bleibt die Uhr aktiv und zeigt „Erholung“, damit der Erholungspuls Werte hat.

## Ruhemessung mit der Uhr

`RestingMeasurement` bekommt die Methode (`rmssd` | `sdnn`) und `sdnnMs`. Mit Watch-Quelle fragt die Messung beim Start die Leseberechtigung für `heartRateVariabilitySDNN` an, startet die Watch-App (`mindAndBody`) und wertet am Ende den Ruhepuls (Median) aus den Live-Werten aus. Danach liest sie den jüngsten SDNN-Wert der letzten 24 h (alle Quellen, absteigend nach Ende, Limit 1), begrenzt auf 1–300 ms. Speicherbar ist das Ergebnis mit gültigem Ruhepuls; ohne SDNN bleibt die HRV des Check-ins unverändert (`recordRestingMeasurement` nimmt `int?`, null heißt „nicht überschreiben“). Die Frage „Messung unruhig“ entfällt, weil es keine RR-Werte gibt.

## Pulsanzeige im Krafttraining

Der Trainingsscreen fragt im Vordergrund jede Sekunde `readStatus` mit einer Sequenz jenseits aller Werte ab (keine Messwerte im Ergebnis) und zeigt neben der Laufzeit „♥ 128“, solange die Quelle verbunden ist und der Wert höchstens 10 s alt ist. Gespeichert wird nichts. Das Lesen verbindet einen gemerkten Gurt wie bisher.

## Import

`NativeHealthActivity.describe` setzt `fromThisApp` auch für die Bundle-ID `<App-ID>.watchkitapp`. Dart überspringt solche Workouts bereits über `isFromGainer`.

## Build und Signierung

- Target `GainerWatch`: `productType` `com.apple.product-type.application`, `SDKROOT = watchos`, `WATCHOS_DEPLOYMENT_TARGET = 10.0`, `TARGETED_DEVICE_FAMILY = 4`, `SKIP_INSTALL = YES`, eigene `Info.plist` mit `WKApplication`, `WKCompanionAppBundleIdentifier = $(IOS_BUNDLE_ID)`, `WKRunsIndependentlyOfCompanionApp = NO`, `WKBackgroundModes = workout-processing`. Runner bekommt eine Abhängigkeit und die Kopierphase „Embed Watch Content“ nach `$(CONTENTS_FOLDER_PATH)/Watch`.
- Flutter erkennt die Watch-App an `WKCompanionAppBundleIdentifier` und lässt dann `-sdk` weg; für Simulator-Builds verlangt es eine Geräte-ID. `Verify-Mobile.ps1 -Phase IosBuild` baut deshalb mit `flutter -d <UDID> build ios --simulator` gegen den vorher gebooteten CI-Simulator und prüft, dass `Runner.app/Watch/GainerWatch.app` mit `WKApplication` gebaut ist.
- Signier-Job: drittes Profil `IOS_WATCH_PROVISIONING_PROFILE_BASE64`, Bundle-ID aus `IOS_WATCH_BUNDLE_ID` oder abgeleitet `${IOS_BUNDLE_ID}.watchkitapp` (gesetzt MUST sie gleich sein), Prüfung Team, Bundle-ID und HealthKit; `IOS_WATCH_PROFILE_NAME` an `xcodebuild`, Eintrag in den Export-Optionen, Identitätsprüfung der Watch-App im IPA und Aufräumen.
