# Tasks

## 1. Regel aktivieren

- [x] 1.1 `prefer_const_declarations: true` in `apps/mobile/analysis_options.yaml` nach `prefer_const_constructors` ergänzen; Gegenprobe mit temporärer Datei `lib/zz_probe.dart`: `final x = 1;` in einer Funktion lässt `flutter analyze --fatal-infos` mit `prefer_const_declarations` ungleich 0 enden, `const x = 1;` endet mit Exit 0; Datei danach löschen.

## 2. Bestand bereinigen

- [x] 2.1 In `apps/mobile` `dart fix --dry-run --code=prefer_const_declarations`, dann `--apply` mit gleichem Code ausführen; Stellen ohne automatischen Fix von Hand umstellen, keine Änderung an `pubspec.yaml`; Nachweis: `git diff --stat` enthält nur Dart-Dateien und `analysis_options.yaml`, erneuter Dry-Run meldet „Nothing to fix!“.
- [x] 2.2 `flutter analyze --fatal-infos` endet mit Exit 0 und `dart format --output=none --set-exit-if-changed lib test pigeons integration_test test_driver` meldet keine Änderungen.
- [x] 2.3 Betroffene Testdateien lokal mit `flutter test` ausführen, ohne Golden-Dateien (`*_golden_test.dart` prüft die CI unter x86-64-Linux); unter `test/**/goldens/` bleibt nichts geändert.
