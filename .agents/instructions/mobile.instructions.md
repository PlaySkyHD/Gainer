---
description: 'Konventionen für die Flutter-iOS-App und ihre Tests.'
applyTo: 'apps/mobile/**'
paths:
  - "apps/mobile/**"
---

# Mobile-App

Stack: Flutter nur mit Cupertino-Widgets, `provider`, Drift als lokale Datenbank, Pigeon für Swift (HealthKit, Kamera, Live Activities, Passkeys).

## Aufbau

- `lib/domain/models` enthält reine Modelle und Regeln. `lib/data/repositories` und `lib/data/services` enthalten lokale Speicherung, Sync und native Dienste. `lib/ui/features/<bereich>` enthält Screens und ViewModels.
- ViewModels erweitern `ChangeNotifier`; Screens hören mit `ListenableBuilder` zu.
- Neue persönliche Angaben (Daten über den Nutzer, keine Ziele oder Geräte-Einstellungen) gehören in `UserProfile` und die Seite „Persönliche Daten“, nie in Bereichs-Einstellungen.
- Abgeleitete Zuordnungen bei neuen Features prüfen: Vorwerte gelten je Position innerhalb des Satztyps, sonst verrutschen sie mit Aufwärmsätzen.
- Fachliche Änderungen laufen über `LocalSyncStore.commitMutation`, damit lokaler Stand und Outbox-Eintrag atomar gespeichert werden. Nie direkt in Tabellen schreiben.

## Oberfläche

- Bausteine aus `lib/ui/core/components` verwenden (`GainerGroupedSection`, `GainerListRow`, `showGainerSheet` …), bevor eigene entstehen. Maßstab ist der Trainings-Tab: großer Titel ohne Untertitel, Aktionen in der Toolbar, gruppierte Karten, Wischen zum Löschen, Kontext-Sheet per langem Drücken, Sheets mit Griff und passender Höhe, wenig Text, jede Karte mit einer Aufgabe. Der Nutzer bewertet auf dem Gerät, nicht anhand von Goldens.
- Texte auf Deutsch, Zahlen deutsch formatiert (Komma, Tausenderpunkt, keine überflüssigen Nachkommastellen) und immer beschriftet („1RM 101,3 kg“).
- Bei Textgröße 2 und knapp unter der Stapel-Schwelle darf nichts überlaufen; ab der Schwelle Beschriftung über die Eingabe stapeln. Texte in einer `Row` stehen in `Flexible` ohne `maxLines: 1`.
- Sheets mit Textfeldern brauchen den Tastaturabstand (`GainerKeyboardInset` bzw. `showGainerSheet`).
- Von außen (Live Activity, Widget) oder nach einer Wartezeit geöffnete Vollbilder über `pushSingleInstance`, sonst überschreibt eine alte Instanz darunter neuere Werte.
- Nichts anbieten, was im aktuellen Zustand nicht funktionieren kann: deaktivieren oder ausblenden und den Grund erklären.
- Prüfen-dann-Anlegen serialisieren (z. B. „kein aktives Training → anlegen“) mit Warteschlange oder gemeinsamem laufenden Future; ein Doppeltipp startet asynchrone Abläufe sonst zweimal.
- Jede Aktion gibt sichtbares Feedback: Tippbares reagiert beim Aufsetzen (`GainerListRow`, `GainerPressable`, `CupertinoButton`), Ergebnisse bestätigt `showGainerConfirmation`, Fehler zeigt `GainerErrorText`. Kopieren läuft nur über `copyWithFeedback` bzw. `GainerCopyRow`, Haptik nur über `GainerHaptics`.
- Die Animations-Skills (`animate`, `review-animations`, `emil-design-eng` …) zeigen CSS und Framer Motion. In Flutter: `Curves.easeOut` statt `ease-out`, implizite Animationen (`AnimatedContainer`, `AnimatedOpacity`) statt CSS-Transitions, `SpringSimulation` für Federn, `MediaQuery.disableAnimationsOf(context)` statt `prefers-reduced-motion`.

## MCP-Connector

- Jede neue Ansicht, Karte, Grafik oder Kennzahl muss auch über den MCP-Server abfragbar sein. Liegen die Daten nur auf dem Gerät, gehören sie zuerst in den Sync; rechnet die App etwas Neues, zieht der Server die Berechnung mit derselben Fixture nach (siehe `backend.instructions.md`, Abschnitt „MCP-Connector“). Jede Eingabe der App braucht ein Schreib-Tool; Parität und die einzigen Ausnahmen stehen in `backend.instructions.md`, Abschnitt „MCP-Connector“.

## Prüfen

- In einem frischen Worktree zuerst `flutter pub get`. Ohne läuft der Analyzer mit einer langen Warnliste voll.
- `flutter analyze`, `flutter test --reporter failures-only <ordner>`, `dart format --set-exit-if-changed lib test pigeons`.
- Ein Bugfix-Test schlägt ohne den Fix fehl; den roten Lauf im Bericht nennen.
- Prüft ein Test, dass die Tastatur offen bleibt (Fokus über einen Neuaufbau, Pausenstart, Zuklappen), erwartet er `tester.testTextInput.isVisible`, nicht nur `focusNode.hasFocus`: Ein neu aufgebautes `EditableText` behält den Fokus, schließt aber die Eingabeverbindung (#816, Beispiel `_expectKeyboardOpen` in `test/ui/training/set_input_focus_test.dart`).
- Pausentimer und „Timer automatisch starten“ wirken im Trainingsscreen nur mit `activeWorkoutWithTimers(harness, fixture)` aus `test/ui/training/rest_timer_test_support.dart`; `ActiveWorkoutController(harness.repository)` hat keinen `restTimer`.
- Tests, die eine Zeile einer Lazy-Liste prüfen, antippen oder als Golden zeigen, scrollen sie zuerst mit `scrollUntilVisible` ins Bild; `ensureVisible` allein findet noch nicht gebaute Zeilen nicht. Bei mehreren Scrollables den passenden vertikalen `scrollable:`-Finder übergeben. Vor der Prüfung muss die Zielzeile existieren (`findsOneWidget`). Neben 2,0 einen Wert knapp unter der Stapel-Schwelle des Widgets testen (bei `> 1.5` etwa 1,3 und 1,5).
- Vor einem `tap` auf eine Listenzeile in einem Tab-Screen mit schwebender Tab-Leiste zuerst sicherstellen, dass die Zeile gebaut ist, und sie mit `await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5); await tester.pumpAndSettle();` mittig ausrichten. `scrollUntilVisible` allein kann am überlagerten unteren Rand enden; die Warnung „would not hit test“ zeigt einen solchen Fehltreffer. `tester.ensureVisible` ohne Alignment ersetzt die Zentrierung nicht (Beispiel `test/ui/core/shell/more_screen_privacy_policy_test.dart`).
- Code mit `AppLifecycleListener` braucht in reinen `test()`-Tests `TestWidgetsFlutterBinding.ensureInitialized()`.
- Widget-Tests gegen `GainerMobileApp` mit `configuration` setzen `authControllerFactory` auf einen `MobileAuthController` mit `LocalDatabase(NativeDatabase.memory())` für Konto- und Installationsdatenbank und einem Ersatz für `SecureSessionPlatform`. Sonst öffnet die App die echte lokale Datenbank, und `pumpAndSettle` läuft unter der Fake-Uhr in den Timeout (Beispiel `test/ui/core/invitation_deep_link_test.dart`).
- `tester.runAsync(f)` pumpt keine Frames. Wartet `f` auf Arbeit aus der Fake-Uhr, die einen Fake-Timer braucht oder zwischendurch in echter Zeit weiterläuft (etwa hinter der Sperre von Drift, während eine Datenbankoperation aus `runAsync` sie hält), hängt der Test bis zum Timeout von 10 Minuten, oft nur sporadisch (#917). Dann `f` ohne `await` starten, in einer begrenzten Schleife `tester.runAsync(() => Future<void>.delayed(…))` und `pump()` aufrufen, bis `f` fertig ist, danach einen Fehler von `f` weitergeben und mit Grund prüfen. Beispiele: `_settleLogout` in `test/ui/access/invitation_link_prompt_test.dart` (wartet, bis `MobileAuthController.logout()` die Datenbanken außerhalb der Fake-Uhr geschlossen hat und `state == MobileAuthState.signedOut` gilt) und `_runWithFrames` in `test/ui/training/workout_watch_test.dart` (`settle`, `drainCommands` und `dispose` des Uhr-Koordinators).
  - Testdaten nicht über `runAsync` in die Warteschlange einer Instanz schreiben, die der Screen schon nutzt; eine eigene Instanz über denselben Store nehmen (Beispiel `test/ui/cardio/cardio_template_ui_test.dart`, „Limit beim Sichern erreicht“).
  - Hängt ein Lauf ohne Ausgabe, die Datei einzeln mit `--reporter expanded` starten; der zuletzt gestartete Test hängt.
- Widget-Tests messen mit der Testschrift (jedes Zeichen ein Quadrat, breiter als Geist). Hängt ein Layout von gemessener Textbreite ab (Beschriftung neben oder über dem Inhalt, Kürzen), prüft ein Test beide Pfade mit echter Schrift: `loadGainerFonts()` aus `test/ui/core/real_fonts.dart` in `setUpAll`, kein eigener `FontLoader`. Die Schrift gilt dann für die ganze Datei; Tests, die die Testschrift erwarten, liegen in einer anderen Datei.
- Sonar (`playskyhd_gainer_app`) prüft Regeln, die `flutter analyze` nicht kennt (PRs #454, #463):
  - S3776: kognitive Komplexität je Methode höchstens 15, auch in `build` und `ListenableBuilder`-Buildern. Zweige mit eigenem Inhalt (Fehler, leer, Inhalt) in eigene Methoden oder Widgets auslagern; eine Methode an der Grenze kippt schon durch ein zusätzliches `?:`. Lokal vor dem Push: `python3 scripts/check_dart_cognitive_complexity.py` prüft die gegenüber `origin/main` geänderten, neuen und ungetrackten Dateien unter `lib`, `--all` das ganze `lib` (so in `Verify-Mobile.ps1 -Phase FlutterChecks`); Grenze fest 15, Exit 1 bei Verstoß, 2 bei Werkzeugfehler. Einmalig `dart pub get --enforce-lockfile` in `tools/dart-complexity`, `dart` aus dem gepinnten SDK im PATH. Der Check misst wie Sonar, kennt aber keinen Rekursionszuschlag und keine eigenständigen Feld-Lambdas; Sonar bleibt verbindlich.
  - S3358: keine verschachtelten Bedingungsausdrücke (`a ? b : c ? d : e`), stattdessen `switch` oder `if`. Nur Sonar meldet das, erst in der CI.
  - S107: Bei neuen oder erweiterten, von Sonar geprüften Funktionen, Methoden und Konstruktoren höchstens 7 Parameter vorsehen; benannte und optionale Argumente an den beobachteten Deklarationen nicht übersehen. Zusammengehörige Werte als Record oder kleines Parameterobjekt bündeln, z. B. `({double? grams, double? count}) pieces` (PR #713). Der lokale S3776-Check prüft keine Parameterzahl; Sonar bleibt verbindlich.
- Lokal nur die betroffenen Ordner testen. Die gesamte Suite dauert 13–19 Minuten, die CI prüft sie.
  - `test/ui/training` (49 Dateien) läuft länger als 10 Minuten: die betroffenen Testdateien einzeln angeben (`flutter test --reporter failures-only test/ui/training/<datei>_test.dart …`); den ganzen Ordner nur mit `run_in_background` (#274, PR #295).
  - Betroffen sind die Ordner aller Nutzer eines geänderten Bausteins, nicht nur seiner eigenen Tests. Die Nutzer listet `grep -rl <Baustein> lib test`.
  - Änderungen in `lib/ui/core/` wirken auf alle Screens: `test/ui`, `test/mobile_shell_test.dart` und `test/data/services/mobile_auth_controller_test.dart` testen. Das dauert länger als 10 Minuten, also mit `run_in_background` starten.
- Goldens passen zu x86-64-Linux (`ubuntu-latest`, wie in der CI). Auf macOS oder ARM-Linux scheitern sie um Bruchteile eines Prozents; dort `flutter test --exclude-tags golden <ordner>`, die CI prüft die Goldens. `--update-goldens` nur auf x86-64-Linux, sonst die Referenz-PNGs nicht anfassen. Vor dem Push oder dem Start von `goldens.yml` neue oder geänderte Golden-Testdateien lokal einmal mit `flutter test --tags golden <datei>` aus `apps/mobile` ausführen und den gesamten Output prüfen: Laufzeit-, Finder-, Layout- und sonstige Assertion-Fehler beheben. Auf macOS oder ARM-Linux sind darin nur die erwarteten Bildvergleichsabweichungen zulässig (bei einer neuen Referenz das fehlende PNG); sie ersetzen den späteren Vergleich auf x86-64-Linux nicht. Ohne x86-64-Linux: Branch pushen, `gh workflow run goldens.yml --ref <branch>`, nach dem Lauf `gh run download <run-id> -n goldens -D <leeres-verzeichnis>` (gh überschreibt keine vorhandenen Dateien), Inhalt nach `apps/mobile/` kopieren, nur die erwarteten PNGs committen.
- Golden-Tests rendern nie mit der echten Uhr: Jeder Baustein mit Uhr-Parameter (`clock`, `now`, `today`; Screen, ViewModel, Repository, Coordinator) bekommt im Golden-Test denselben festen Zeitpunkt, mittags (Beispiel `_goldenNow` in `test/ui/body/health_review_screen_test.dart`). Sonst ändern relative Datumsbeschriftungen („Heute“, „1. Dez.“) täglich ihre Länge, und das Golden kippt ohne Codeänderung (PR #731).
- Ausgaben nicht ungefiltert zurückgeben: Sie bleiben für alle folgenden Turns im Kontext.
- Goldens zeigen Blockschrift. Lesbare Vorschau: `tool/preview_goldens.sh test/ui/<bereich>`, danach `rm -rf test/zz_preview`. Nach `--update-goldens` prüfen, dass nur echte Goldens im Diff sind.
- Swift, Xcode-Projekt und Pigeon: `ios.instructions.md`.
