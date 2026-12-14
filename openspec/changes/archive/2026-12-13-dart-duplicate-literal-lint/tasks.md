# Tasks

## 1. Regel duplicate_literal

- [x] 1.1 Tests in `tools/dart-complexity/test/lints_test.dart`, Gruppe `duplicate_literal`: drei Teile `'versuchen.'` in benachbarten Strings werden mit Anzahl 3 gemeldet, zwei nicht; dreimal `'style'` (Wort-Literal) und dreimal `' · '` (unter 5 Zeichen) nicht; ein interpolierter String und dieselbe Import-URI dreimal nicht. Zuerst rot beobachten (`dart test` in `tools/dart-complexity`).
- [x] 1.2 Regel `duplicate_literal` mit `minLiteralLength` und `literalThreshold` in `tools/dart-complexity/lints.dart` umsetzen, Kopfkommentar ergänzen; `dart test` grün, `dart format` und `dart analyze` in `tools/dart-complexity` sauber.
- [x] 1.3 `dart tools/dart-complexity/lints.dart apps/mobile` meldet kein `duplicate_literal` (Sonar meldet am Stand kein S1192); weicht es ab, Ausnahme im Werkzeug mit Beleg anpassen.
- [x] 1.4 Gegenprobe, nicht committet: in `share_link_sheet.dart` `_retrySoon` durch die drei Literale ersetzen; `lints.dart` meldet `versuchen.` mit Anzahl 3. Ausgabe für den PR festhalten, Datei zurücksetzen.

## 2. Dokumentation

- [x] 2.1 `.agents/instructions/mobile.instructions.md`: S1192 in der Liste von `lints.dart` nennen; Prüfung: `git grep -n S1192 .agents/instructions/mobile.instructions.md`.
- [x] 2.2 `openspec validate dart-duplicate-literal-lint --strict` mit der gepinnten CLI grün.
