# Proposal

## Why

Sonar (`playskyhd_gainer_app`) meldet dart:S1192 (ein String-Literal kommt in einer Datei dreimal oder öfter vor), aber kein lokaler Check kennt die Regel. In PR #912 fiel das Quality Gate erst nach der letzten Review-Runde an `'versuchen.'` in `share_link_sheet.dart`, weil Sonar jeden Teil benachbarter Literale einzeln zählt; der Fix kostete einen weiteren Push mit vollem CI- und Sonar-Lauf (Issue #923).

## What Changes

- `tools/dart-complexity/lints.dart` erhält die Regel `duplicate_literal` (Sonar S1192): Je Datei unter `lib` zählt sie die Werte aller einfachen String-Literale, jeden Teil benachbarter Literale einzeln, ohne URIs von Direktiven und ohne interpolierte Strings. Gemeldet wird ein Wert ab 5 Zeichen, der nicht nur aus Buchstaben, Ziffern, `_` und `-` besteht und mindestens dreimal vorkommt, einmal je Wert mit Zeile des ersten Vorkommens und Anzahl.
- Tests in `tools/dart-complexity/test/lints_test.dart`.
- `.agents/instructions/mobile.instructions.md` nennt S1192 in der Liste von `lints.dart`; der Kopfkommentar von `lints.dart` ebenso.
- Non-Goals: bestehende Literale umbauen (die Ausnahmen werden an Sonar kalibriert, nicht die Literale), Python-S1192 (#872), `check.dart` und das Sonar-Profil.
- Keine Security-Auswirkung, kein Breaking Change; betrifft keine API, kein Datenmodell und keine Backend-Komponente. Werkzeug der Entwicklungsumgebung, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „App-Konventionen als Prüfung“ nennt zusätzlich Sonar S1192 und erhält ein Szenario für doppelte Literale.

## Impact

`tools/dart-complexity/lints.dart`, `tools/dart-complexity/test/lints_test.dart`, `.agents/instructions/mobile.instructions.md`. `Verify-Mobile.ps1 -Phase FlutterChecks` ruft `lints.dart` schon auf und bleibt unverändert.
