# Tasks

## 1. Regel

- [x] 1.1 Punkt in `.agents/instructions/ios.instructions.md`, Abschnitt „HealthKit und Live Activities“, direkt nach „HealthKit lehnt Zeiträume ab, …“ einfügen. Prüfung: `git grep -c 'errorAuthorizationNotDetermined' -- .agents/instructions/ios.instructions.md` gibt `1` aus, und der Text stimmt mit dem Issue überein.
- [x] 1.2 Vorbild bestätigen. Prüfung: `git grep -n 'static func meansNoSamples' -- apps/mobile/ios/Runner/native/NativeHealthActivity.swift` findet eine Zeile.

## 2. Abschluss

- [x] 2.1 Scope und Specs prüfen. Prüfung: `tools/openspec/openspec.sh validate --all --strict` endet mit Exit 0, und `git diff --name-only origin/main` nennt keinen App-Code.
