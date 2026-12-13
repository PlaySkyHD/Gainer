# Design

## Context

Seit #938 prüft `tools/dart-complexity/lints.dart` die Sonar-Regeln S3358 und S107 auf dem geparsten Syntaxbaum (ohne Auflösung); `check.dart` misst nur S3776. `Verify-Mobile.ps1 -Phase FlutterChecks` ruft `dart lints.dart apps/mobile` für das ganze `lib` auf. Sonar liefert für dart:S1192 in beiden aktiven Profilen nur den Parameter `threshold` 3; die Ausnahmen der Regel nennt die API nicht.

## Goals / Non-Goals

**Goals:**
- S1192 lokal vor dem PR-Gate melden, mit derselben Zählweise wie Sonar (jeder Teil benachbarter Literale einzeln).
- Kein Fund am heutigen `lib`, solange Sonar dort kein S1192 meldet.

**Non-Goals:**
- Bestehende Literale umbauen, Python-S1192 (#872), `check.dart`, Sonar-Profil.

## Decisions

- **Ort `lints.dart`, nicht `check.dart`:** Die Sonar-Konventionen liegen seit #938 dort; `check.dart` und `check_dart_cognitive_complexity.py` messen nur S3776.
- **Zählung im `_RuleVisitor`:** `visitSimpleStringLiteral` zählt den Wert je Datei; jeder Teil von `AdjacentStrings` ist ein eigenes `SimpleStringLiteral`, `StringInterpolation` zählt nicht. URIs von `import`, `export`, `part` und Konfigurationen bedingter Importe werden übersprungen. Nach dem Besuch der Datei ein Befund je Wert, an der Stelle des ersten Vorkommens.
- **Ausnahmen empirisch kalibriert:** Werte aus nur `[_\-a-zA-Z0-9]` und Werte unter 5 Zeichen meldet das Werkzeug nicht. Grundlage: Am Stand des Refinements kommen 317 reine Wort-Literale ab 5 Zeichen in ihrer Datei mindestens dreimal vor, Sonar meldet keines; der Gate-Fall `versuchen.` (10 Zeichen) wurde gemeldet. Die Grenze 5 entspricht SonarPython und ist gewählt, nicht aus der Quelle belegt. Benannte Konstanten `minLiteralLength = 5` und `literalThreshold = 3` neben `maxParameters`.
- **Abweichung von Sonar:** Meldet das Werkzeug am PR-Head etwas, das Sonar nicht meldet, wird die Ausnahme im Werkzeug angepasst, nicht das Literal.

## Risks / Trade-offs

- Die Ausnahmen sind kalibriert, nicht spezifiziert: Ein späteres Literal kann Sonar melden, das Werkzeug aber nicht (oder umgekehrt). Dann die Ausnahme mit Beleg anpassen.
- Rohstrings und unterschiedliche Anführungszeichen werden nach Wert verglichen; das entspricht der Bedeutung des Literals.
