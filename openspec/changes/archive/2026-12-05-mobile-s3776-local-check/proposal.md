# Proposal

## Why

In PR #681 (#644) überschritt `MobileAuthController._openAccount` die Sonar-Grenze S3776: Wert 19 statt höchstens 15 am Commit `22f181c0`, obwohl `flutter analyze` und Formatierung grün waren. Erst das Sonar-Gate im PR meldete den Verstoß, mehrere Folgekorrekturen waren nötig (Issue #682). `Verify-Mobile.ps1` und `analysis_options.yaml` prüfen keine kognitive Komplexität; die Mobile-Instruction beschreibt S3776 nur als spät in der CI sichtbare Regel.

## What Changes

- Neues eigenständiges Dart-Werkzeugpaket `tools/dart-complexity` mit exakt gepinnten `cognitive_complexity 2.1.0`, `analyzer 13.3.0` und `test 1.33.0` samt Lockfile; Treiber `check.dart` parst jede Datei strikt, weist Suppression-Kommentare des Pakets ab und meldet Deklarationen über 15 als JSON.
- Neues Skript `scripts/check_dart_cognitive_complexity.py`: wählt geänderte, gestagte, ungestagte und neue Dart-Dateien unter `apps/mobile/lib` seit der Merge-Basis mit `--base` (Standard `origin/main`) oder mit `--all` das ganze `lib`; generierter Code ausgeschlossen wie in `sonar-app.yml`. Exit 0/1/2 für grün, Verstoß, Werkzeugfehler.
- `scripts/Verify-Mobile.ps1` (FlutterChecks): Tool-Lockfile auflösen, Tool-Tests und `--all`-Check mit dem gepinnten SDK; Mobile-CI-Pfadfilter um die neuen Dateien ergänzt.
- Mobile-Instruction und `apps/mobile/README.md` beschreiben Check, Setup und Grenzen; S3358 bleibt ausdrücklich nur in Sonar.
- Non-Goals: kein eigener Dart-Parser oder Sonar-Nachbau, keine Änderung am Sonar-Gate, kein Rekursionszuschlag, keine Feld-Lambda-Analyse, keine Threshold-Option oder Baseline, keine App-Abhängigkeiten, kein Produkt-Refactoring, keine S3358-Prüfung.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Sonar S3776 für Mobile-Dart lokal prüfen“.

## Impact

- Betroffen: Mobile-Verifikation (lokal und Mobile CI `flutter-checks`), Agent-Instruction, README, Sonar-Coverage-Liste der Skill-Skripte. Keine App-Laufzeit, APIs, Datenmodelle, Sync- oder Release-Verträge; Trigger, Rechte und Jobs der Workflows bleiben unverändert. Security: das Skript übergibt keine Nutzereingaben als Git-Argument und liest nur Dateien innerhalb `apps/mobile/lib`.
