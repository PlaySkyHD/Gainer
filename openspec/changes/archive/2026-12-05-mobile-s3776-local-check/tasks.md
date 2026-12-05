# Tasks

## 1. Werkzeugpaket

- [x] 1.1 `tools/dart-complexity`: `pubspec.yaml` mit exakt `cognitive_complexity 2.1.0`, `analyzer 13.3.0`, `test 1.33.0`, Lockfile, `.gitignore`. Prüfung: `dart pub get --enforce-lockfile` mit Dart 3.13.5.
- [x] 1.2 Tests zuerst: Grenze 15/16, Kalibrierung (verschachtelte `if` 3, verschachteltes `?:` 3, Boolean-Folge 3, `if` in Closure 2, Kontrollwörter in Strings/Kommentaren 0), Regression `_openAccount` 19 (`22f181c0`) und 13 (`f453af80`) als Auszug mit Herkunft, Syntaxfehler, Suppression-Kommentare, Direktive im String, fehlerhafte Eingabe. Prüfung: `dart test` in `tools/dart-complexity`.
- [x] 1.3 `check.dart`: striktes Parsen, Suppression-Prüfung über Kommentar-Tokens, öffentliche `ComplexityAnalyzer`-API, JSON-Antwort. Prüfung: `dart test` grün, `dart analyze` ohne Befund.

## 2. Orchestrierung

- [x] 2.1 `tests/skills/test_dart_cognitive_complexity.py` mit echten temporären Git-Repos und Fake-Treiber (Commits, Index, Arbeitsbaum, ungetrackt, Rename, Löschung, Leerzeichen, generiert, Symlink, leere Auswahl, Standardbasis, ungültige und optionsartige Basis, `--all` ohne Git, Sortierung, Fehlerdominanz, Treiberfehler, fehlendes Dart/Setup, Timeout). Prüfung: zuerst rot ohne Skript, dann `python3 -m unittest discover -s tests/skills -p test_dart_cognitive_complexity.py` grün.
- [x] 2.2 `scripts/check_dart_cognitive_complexity.py` gemäß Vertrag (Exit 0/1/2). Prüfung: Python-Tests grün; echter Lauf `--all` auf aktuellem `lib` 0 Verstöße; temporäre Probe mit 16 ergibt Exit 1, Syntaxfehler Exit 2.
- [x] 2.3 `.coveragerc-skills` um das Skript ergänzen. Prüfung: Coverage des Skripts über 80 %.

## 3. Integration und Beschreibung

- [x] 3.1 `scripts/Verify-Mobile.ps1`: `Invoke-DartComplexityCheck` am Ende von FlutterChecks (pub get mit Lockfile, `dart test`, `--all`, SDK-bin temporär vorn im PATH). Prüfung: Mobile CI `flutter-checks` im PR (lokal kein `pwsh`).
- [x] 3.2 `.github/workflows/mobile.yml`: Pfadfilter für Push und PR um Skript, Python-Test und `tools/dart-complexity/**`; keine neuen Jobs, Trigger, Rechte. Prüfung: Mobile CI läuft im PR.
- [x] 3.3 Mobile-Instruction und `apps/mobile/README.md`: Check, Setup, Standard/`--all`, Grenzen; S3358 nur Sonar. Prüfung: `python3 scripts/check_skill_layers.py` grün.
