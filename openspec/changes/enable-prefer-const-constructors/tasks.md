# Tasks

## 1. Regel aktivieren

- [x] 1.1 `prefer_const_constructors: true` in `apps/mobile/analysis_options.yaml` ergänzen; Gegenprobe mit temporärer Datei `lib/zz_probe.dart`: `Probe value = Probe();` lässt `flutter analyze --fatal-infos` mit `prefer_const_constructors` ungleich 0 enden, `const Probe()` und ein innerer Aufruf in `const Probe value = Probe(Probe(null));` bleiben ohne Befund; Datei danach löschen.

## 2. Bestand bereinigen

- [x] 2.1 In `apps/mobile` `dart fix --dry-run --code=prefer_const_constructors`, dann `--apply` mit gleichem Code ausführen; Nebenänderung an `pubspec.yaml` verwerfen, redundante innere `const` entfernen; Nachweis: `git diff --stat` enthält nur Dart-Dateien und `analysis_options.yaml`, erneuter Dry-Run meldet „Nothing to fix!“.
- [x] 2.2 `flutter analyze --fatal-infos` grün und `dart format --output=none --set-exit-if-changed lib test pigeons integration_test test_driver` ohne Änderungen.
- [x] 2.3 Betroffene Testdateien lokal mit `flutter test` ausführen, ohne Golden-Dateien (`*_golden_test.dart` prüft die CI unter x86-64-Linux); Goldens werden nicht neu erzeugt.
