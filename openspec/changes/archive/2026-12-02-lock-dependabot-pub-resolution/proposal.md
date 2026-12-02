## Why

Das Sonar-Gate von `playskyhd_gainer_backend` ist auf `main` rot (Issue #506): Regel `githubactions:S8550` meldet das ungesperrte `flutter pub get` in der gemeinsamen Action `setup-flutter-linux`, das PR #489 für den Dependabot-Lock-Workflow eingeführt hat. Das ungesperrte Auflösen ist nur dort nötig, wo eine veraltete `pubspec.lock` neu geschrieben wird.

## What Changes

- Die gemeinsame Action löst immer mit `--enforce-lockfile` auf oder überspringt das Auflösen (`resolve-packages: 'false'`).
- Der Job `update-pub` in `dependabot-lockfiles.yml` löst in einem eigenen, begründeten Schritt ohne Lock-Datei auf.
- Sonar ignoriert S8550 nur für `dependabot-lockfiles.yml` (Ausnahme `e8` mit Begründung).

## Impact

- CI: `.github/actions/setup-flutter-linux/action.yml`, `.github/workflows/dependabot-lockfiles.yml`, `.github/workflows/sonar-backend.yml`.
- Spec: ios-app (ADDED „Gesperrte Dart-Abhängigkeiten in der CI“).
