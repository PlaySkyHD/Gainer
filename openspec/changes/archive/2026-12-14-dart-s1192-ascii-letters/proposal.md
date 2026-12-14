# Proposal

## Why

`.agents/instructions/mobile.instructions.md` beschreibt im S1192-Teil von `Verify-Mobile.ps1 -Phase FlutterChecks` die Ausnahme als „Literale nur aus Buchstaben, Ziffern, `_` und `-`“. `tools/dart-complexity/lints.dart` nimmt aber nur `^[_\-a-zA-Z0-9]+$` aus, also ASCII-Buchstaben. Deutsche UI-Texte wie `'Übungen'` dreimal in einer Datei meldet der Check als `duplicate_literal`, die Instruction nimmt sie aus (#1030, gefunden im Review von PR #1028). Die Python-Zeile in `agent-config.instructions.md` nennt seit PR #1028 bereits „ASCII-Buchstaben“.

## What Changes

- `.agents/instructions/mobile.instructions.md`: im S1192-Teil „Literale nur aus Buchstaben, Ziffern, `_` und `-`“ durch „Literale nur aus ASCII-Buchstaben, Ziffern, `_` und `-`“ ersetzen.
- Spec `agent-workflows`: neue Anforderung „Dart-S1192-Ausnahme in der Mobile-Instruction“.

Non-Goals: keine Änderung an `lints.dart`, dessen Tests oder `agent-config.instructions.md`; kein Test auf den Wortlaut. Das Verhalten des Checks bleibt gleich.

Security: keine Auswirkung. Breaking Changes: keine.

## Capabilities

### New Capabilities

- keine

### Modified Capabilities

- `agent-workflows`: neue Anforderung zur Dart-S1192-Ausnahme in der Mobile-Instruction.

## Impact

Nur Agent-Instruction und Spec. Keine APIs, Datenmodelle, App- oder Backend-Komponenten betroffen.
