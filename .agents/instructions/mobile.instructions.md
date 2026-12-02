---
description: 'Konventionen für die Flutter-iOS-App, ihren Swift-Code und ihre Tests.'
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
- Fachliche Änderungen laufen über `LocalSyncStore.commitMutation`, damit lokaler Stand und Outbox-Eintrag atomar gespeichert werden. Nie direkt in Tabellen schreiben.

## Oberfläche

- Bausteine aus `lib/ui/core/components` verwenden (`GainerGroupedSection`, `GainerListRow`, `showGainerSheet` …), bevor eigene entstehen. Maßstab ist der Trainings-Tab.
- Texte auf Deutsch, Zahlen deutsch formatiert und immer beschriftet.
- Bei Textgröße 2 und knapp unter der Stapel-Schwelle darf nichts überlaufen; ab der Schwelle Beschriftung über die Eingabe stapeln. Wie Überlauf-Tests scrollen und welche Textgrößen sie prüfen, steht in `docs/agent-lessons-learned.md` im Abschnitt „Tests und visuelle Kontrolle“.
- Von außen geöffnete Vollbilder über `pushSingleInstance`.
- Nichts anbieten, was im aktuellen Zustand nicht funktionieren kann.
- Jede Aktion gibt sichtbares Feedback: Tippbares reagiert beim Aufsetzen (`GainerListRow`, `GainerPressable`, `CupertinoButton`), Ergebnisse bestätigt `showGainerConfirmation`, Fehler zeigt `GainerErrorText`. Kopieren läuft nur über `copyWithFeedback` bzw. `GainerCopyRow`, Haptik nur über `GainerHaptics`.
- Die Animations-Skills (`animate`, `review-animations`, `emil-design-eng` …) zeigen CSS und Framer Motion. In Flutter: `Curves.easeOut` statt `ease-out`, implizite Animationen (`AnimatedContainer`, `AnimatedOpacity`) statt CSS-Transitions, `SpringSimulation` für Federn, `MediaQuery.disableAnimationsOf(context)` statt `prefers-reduced-motion`.

## MCP-Connector

- Jede neue Ansicht, Karte, Grafik oder Kennzahl muss auch über den MCP-Server abfragbar sein. Liegen die Daten nur auf dem Gerät, gehören sie zuerst in den Sync; rechnet die App etwas Neues, zieht der Server die Berechnung mit derselben Fixture nach (siehe `backend.instructions.md`, Abschnitt „MCP-Connector“). Eine neue Eingabe der App braucht ein Schreib-Tool (siehe dort); ausgenommen sind Cardio und laufende Trainings, die nur das Gerät erfasst.

## Prüfen

- In einem frischen Worktree zuerst `flutter pub get`. Ohne läuft der Analyzer mit einer langen Warnliste voll.
- `flutter analyze`, `flutter test --reporter failures-only <ordner>`, `dart format --set-exit-if-changed lib test pigeons`.
- Ein Bugfix-Test schlägt ohne den Fix fehl; den roten Lauf im Bericht nennen.
- Sonar (`playskyhd_gainer_app`) meldet Regeln, die `flutter analyze` nicht kennt, erst in der CI (PRs #454, #463):
  - S3776: kognitive Komplexität je Methode höchstens 15, auch in `build` und `ListenableBuilder`-Buildern. Zweige mit eigenem Inhalt (Fehler, leer, Inhalt) in eigene Methoden oder Widgets auslagern; eine Methode an der Grenze kippt schon durch ein zusätzliches `?:`.
  - S3358: keine verschachtelten Bedingungsausdrücke (`a ? b : c ? d : e`), stattdessen `switch` oder `if`.
- Lokal nur die betroffenen Ordner testen. Die gesamte Suite dauert 13–19 Minuten, die CI prüft sie.
  - `test/ui/training` (49 Dateien) läuft länger als 10 Minuten: die betroffenen Testdateien einzeln angeben (`flutter test --reporter failures-only test/ui/training/<datei>_test.dart …`); den ganzen Ordner nur mit `run_in_background` (#274, PR #295).
  - Betroffen sind die Ordner aller Nutzer eines geänderten Bausteins, nicht nur seiner eigenen Tests. Die Nutzer listet `grep -rl <Baustein> lib test`.
  - Änderungen in `lib/ui/core/` wirken auf alle Screens: `test/ui`, `test/mobile_shell_test.dart` und `test/data/services/mobile_auth_controller_test.dart` testen. Das dauert länger als 10 Minuten, also mit `run_in_background` starten.
- Ausgaben nicht ungefiltert zurückgeben: Sie bleiben für alle folgenden Turns im Kontext.
- Lesbare Golden-Vorschau: `tool/preview_goldens.sh test/ui/<bereich>`, danach `rm -rf test/zz_preview`.
- Nach Änderungen an `pigeons/mobile_platform_api.dart` neu generieren und die generierte Datei formatieren.
- Swift kompiliert nur in der CI: Änderungen zeilenweise prüfen, neue Dateien in `Runner.xcodeproj/project.pbxproj` eintragen.
