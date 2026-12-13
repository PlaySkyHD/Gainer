# Proposal

## Why

Die Datumshelfer in `apps/mobile/lib/ui/core/german_date_time.dart` vergleichen ohne `today` mit `DateTime.now()`. Rund 30 Aufrufer in `lib` übergeben kein `today`, und ihre Golden-Tests können die echte Uhr nicht festsetzen. Eine Gegenprobe mit dem Bezugstag 2. Januar 2027 ließ Goldens in mindestens zehn Testdateien scheitern: Ab dem 1. Januar 2027 zeigen Datumsangaben aus 2026 die Jahreszahl, und jeder CI-Lauf mit Goldens scheitert ohne Codeänderung (#883). Die Regel „Golden-Tests rendern nie mit der echten Uhr“ in `.agents/instructions/mobile.instructions.md` erfasst bisher nur Bausteine mit Uhr-Parameter.

## What Changes

- `german_date_time.dart`: Der Fallback ohne `today` liest `clock.now()` aus `package:clock` statt `DateTime.now()`. `clock` steht als direkte Abhängigkeit in `apps/mobile/pubspec.yaml` (Version wie bisher im Lockfile, 1.1.3). In der App ändert sich nichts: Ohne Zone liefert `clock.now()` die Geräteuhr.
- Betroffene Golden-Testdateien: Jeder Golden-`testWidgets`-Körper läuft in `withClock(Clock.fixed(_goldenNow), () async { … })` (Form `(tester) => withClock(…)`), `_goldenNow` mittags am Erzeugungstag der Referenz-PNGs; eine vorhandene feste Mittagsuhr der Datei (`_now`) ersetzt ihn, wenn die PNGs gleich bleiben. Testdaten mit `DateTime.now()` leiten sich in diesen Dateien von `_goldenNow` ab. Die Referenz-PNGs bleiben unverändert.
- `.agents/instructions/mobile.instructions.md`, Golden-Uhr-Regel im Abschnitt „Prüfen“: Bausteine ohne Uhr-Parameter, die über `german_date_time.dart` ohne `today` formatieren, brauchen `withClock` im `testWidgets`-Körper; um die Deklarationen oder in `flutter_test_config.dart` wirkt `withClock` nicht.

Non-Goals: kein Ersatz von `DateTime.now()` außerhalb von `german_date_time.dart`, kein Durchreichen von `today` durch die Aufrufer, keine Regeneration von Goldens, keine Änderung an Nicht-Golden-Tests, die grün bleiben, keine Änderung an der Golden-Lauf-Regel (#811) oder der Zeitzonen-Regel (#898).

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle, Backend-Komponenten oder Privacy-Artefakte betroffen; `package:clock` ist reines Dart ohne Required-Reason-API. Oberfläche und Motion bleiben unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Mobile-Goldens ohne Uhr-Parameter“. Die bestehende Anforderung „Mobile-Goldens mit fester Uhr“ bleibt unverändert; ihr Text liegt nahe an der Längengrenze für Anforderungen, deshalb steht die neue Pflicht als eigene Anforderung.

## Impact

`apps/mobile/lib/ui/core/german_date_time.dart`, `apps/mobile/pubspec.yaml`, `apps/mobile/pubspec.lock` (nur Abhängigkeitsart), betroffene Golden-Testdateien unter `apps/mobile/test/ui/` und `.agents/instructions/mobile.instructions.md`. In `testWidgets` liefert `clock.now()` jetzt die Uhr von FakeAsync statt der echten Uhr; die Tests unter `test/ui` prüfen das.
