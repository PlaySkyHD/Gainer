# Tasks

## 1. Analyzer-Konfiguration und Testordner

- [x] 1.1 Rot belegen: an der Basis hängt `flutter pub get` in `apps/mobile` die Zeile `ios/**` an `analysis_options.yaml` an, und ein Typfehler unter `test/ios` bleibt bei `flutter analyze --no-pub test/ios` unbemerkt
- [x] 1.2 `ios/**` unter `analyzer.exclude` aufnehmen, `ios/.symlinks/**` und `ios/Pods/**` streichen, Kommentar neu fassen; Prüfung: `git checkout -- apps/mobile/analysis_options.yaml && flutter pub get` lässt `git status --short apps/mobile` leer
- [x] 1.3 `git mv apps/mobile/test/ios apps/mobile/test/ios_privacy`; Prüfung: `find apps/mobile/test -type d -name ios` leer, Probe `test/ios_privacy/zz_probe.dart` mit `int x = 'a';` ergibt bei `flutter analyze --no-pub test/ios_privacy` mindestens ein Issue (Probe danach gelöscht)

## 2. Prüfungen

- [x] 2.1 `flutter analyze` in `apps/mobile` grün, `flutter test test/ios_privacy` grün, `dart format --set-exit-if-changed lib test pigeons` ohne Änderung
- [x] 2.2 `openspec validate analysis-options-ios-exclude --strict` grün; Job `mobile` der PR-CI belegt die Analyse nach `pub get --enforce-lockfile`
