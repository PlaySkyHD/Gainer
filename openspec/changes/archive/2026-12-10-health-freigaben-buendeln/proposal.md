# Proposal

## Why

Gainer fragt Apple-Health-Freigaben heute in sieben getrennten Typmengen an. iOS zeigt das Freigabe-Blatt erneut, sobald eine Anfrage einen noch nicht entschiedenen Typ enthält, deshalb sieht der Nutzer bei jeder neu genutzten Health-Funktion wieder ein Blatt. Wunsch des Nutzers (#815): „einmal und dann fertig“.

## What Changes

- Neuer Typvertrag `apps/mobile/ios/Shared/GainerHealthTypes.swift`, kompiliert von Runner und Watch-Target, mit genau vier Mengen (`phoneRead`, `phoneShare`, `watchRead`, `watchShare`). Die Mengen sind die Vereinigung der heutigen Einzelmengen; es kommt kein Typ hinzu. Teilmengen einzelner Funktionen (Cardio-Status, Aktivitätsimport, HRV) leiten sich daraus ab.
- Eine native Anfrage auf dem iPhone: `requestHealthAuthorization()` fragt `phoneShare`/`phoneRead` in einem Aufruf an, `healthAuthorizationPending()` meldet ohne Dialog, ob die Anfrage noch etwas fragen würde. **BREAKING (intern):** Die bisherigen Anfragemethoden der Pigeon-Schnittstellen (`requestBodyMassReadAuthorization`, `requestCheckInAuthorization`, `requestWorkoutWriteAuthorization`, `requestCardioWriteAuthorization`, `requestHeartRateVariabilityAuthorization`, `requestActivityImportAuthorization`) entfallen. App und nativer Code werden gemeinsam ausgeliefert; kein Server- oder Sync-Vertrag ändert sich.
- Ein Dart-Dienst `HealthAuthorization` bündelt `request()` und `pending()`, teilt ein laufendes Future zwischen gleichzeitigen Auslösern und fragt nicht, wenn nichts offen ist. Alle bisherigen Auslöser (Check-in, manueller Gewichtsimport, Workout-Export, Schalter der Gewichtsübernahme, „Zugriff erlauben und übernehmen“, Beenden von Training und Cardio, manueller Cardio-Export, Start der Ruhemessung) nutzen ihn.
- Nach der Anfrage setzt `HealthAuthorization` beide Installationsmerker (Aktivitätsimport, Gewicht gelesen); automatischer Aktivitätsimport und Gewichtsübernahme laufen danach bei Start und Rückkehr, sofern ihre Schalter an sind.
- Die Watch-App fragt beim ersten Sitzungsstart `watchShare`/`watchRead` aus derselben Vertragsdatei an.
- Neuer Abschnitt „Verbindung“ ganz oben in „Mehr → Apple Health“ mit drei Zuständen („Apple Health verbinden“, „Status · Verbunden“, „Status · Neue Daten“ mit „Freigaben ergänzen“); ohne Apple Health entfällt er.

Non-Goals: neue Health-Typen (kommen mit ihren Issues, etwa #831), die Gainer-eigene Gesundheits-Einwilligung aus #644, ein eigener Schritt nach Anmeldung oder Update, ein Deep-Link in die Health-App, Änderungen an Schaltern und Importlogik, Sync oder Server.

Security und Datenschutz: keine neue Datenkategorie, kein neuer Empfänger, kein neuer Zweck. Es ändert sich nur, wann die bestehenden Typen angefragt werden. Datenschutzerklärung (`deploy/Caddyfile`) und Privacy-Manifeste (Runner, WidgetExtension, GainerWatch) bleiben unverändert; der Dialog erscheint weiter nur nach einer Nutzeraktion.

Phase: private Kernjourney (Körper-Tracking, Training, Cardio mit Apple Health).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: „Freiwillige Health-Berechtigungen nach Nutzeraktion“ (eine gemeinsame Anfrage statt getrennter), „Gemeinsamer Health-Dialog im Check-in-Formular“ (alle Typen der App), „Krafttrainings automatisch in Apple Health sichern“ (Szenarien zur Anfrage nach dem Beenden), „Automatische Gewichtsübernahme aus Apple Health“ (Freischaltung durch jede gemeinsame Anfrage), „Tagesaktivität aus Apple Health“ (Freigabe = gemeinsame Anfrage), neue Anforderung „Verbindung zu Apple Health“.
- `cardio`: „Ruhemessung mit der Apple Watch“ (beim Start die gemeinsame Anfrage stellen, falls sie noch etwas fragen würde).

## Impact

- iOS: `ios/Shared/GainerHealthTypes.swift` (neu), `Runner.xcodeproj/project.pbxproj`, `Runner/native/NativeHealthKit.swift`, `NativeHealthActivity.swift`, `NativeHeartRateVariability.swift`, `GainerMobilePlatform.swift`, `GainerMobilePlatform+Watch.swift`, `GainerWatch/WatchWorkoutManager.swift`, generierte `*.g.swift`, `RunnerTests`.
- Pigeon: `pigeons/mobile_platform_api.dart`, `pigeons/health_activity_api.dart` und die generierten Dart-Dateien.
- Dart: `platform_ports.dart`, `health_activity_platform.dart`, `watch_platform.dart`, Pigeon-Adapter, neuer Dienst `lib/data/repositories/health/health_authorization.dart`, die Koordinatoren und Importer unter `lib/data/repositories/health/`, `watch_session_coordinator.dart`, `mobile_auth_controller.dart`, `health_review_screen_cupertino.dart`, `mobile_shell.dart`.
- Keine Backend-, API-, Datenbank- oder Sync-Änderung; keine neue Abhängigkeit.
