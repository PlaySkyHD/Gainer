# Proposal

## Why

Die lokale Prüfung der kognitiven Komplexität soll Verstöße gegen Sonar `dart:S3776` vor dem Push melden. In PR #1296 meldete sie keinen, danach wurde das Sonar-Gate rot (16 statt höchstens 15). Das Paket `cognitive_complexity` zählt `?:` in Bedingungen niedriger als Sonar und `when` höher (#1301).

## What Changes

- `tools/dart-complexity/check.dart` korrigiert den Wert des Pakets je Deklaration: `?:` in der Bedingung eines `if` oder eines anderen `?:` zählt je umschließender Bedingung einen Punkt mehr, `when` zählt nichts.

Non-Goals: nicht beobachtete Fälle (`?:` in Köpfen von Schleifen und `switch`, andere Konstrukte in Bedingungen), Rekursionszuschlag, Feld-Lambdas, ein Wechsel des Pakets. Keine Breaking Changes. Security: keine Daten, keine Eingaben von außen. Zuordnung: Agent-Workflow, kein Produktverhalten.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Zählweise der lokalen S3776-Prüfung.

## Impact

- `tools/dart-complexity/check.dart` und dessen Tests. App, Server, Verträge und Abhängigkeiten bleiben gleich.
