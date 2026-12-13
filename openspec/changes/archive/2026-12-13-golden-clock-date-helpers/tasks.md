# Tasks

## 1. Uhr der Datumshelfer

- [x] 1.1 In `apps/mobile/lib/ui/core/german_date_time.dart` den Fallback `DateTime.now()` in `_yearSuffix` und `_dayOffset` durch `clock.now()` ersetzen und den Kommentarkopf anpassen; `clock: 1.1.3` unter `dependencies` in `apps/mobile/pubspec.yaml` (exakt gepinnt wie die übrigen Abhängigkeiten). Prüfung: `git grep -n "DateTime.now" -- apps/mobile/lib/ui/core/german_date_time.dart` leer; `git diff origin/main -- apps/mobile/pubspec.lock` ändert nur `dependency: "direct main"`; `flutter analyze` grün.

## 2. Feste Uhr in den betroffenen Goldens

- [x] 2.1 Betroffene Golden-Testdateien per Gegenprobe ermitteln: Wegwerf-Branches `tmp/883-probe-year` (`_yearSuffix` mit Bezugstag 2. Januar 2027) und `tmp/883-probe-day` (`_dayOffset` mit `clock.now()` plus einen Tag), je ein `goldens.yml`-Lauf. Eine Uhr auf exakt 12:00:00.000 gilt in den Proben als festgesetzte Golden-Uhr und bleibt unverschoben. Prüfung: Artefakt `goldens` beider Läufe nennt die betroffenen PNGs. Ergebnis: Jahr-Variante 18 PNGs in zehn Dateien (`cardio_golden_test`, `cardio_progress_golden_test`, `cardio_track_golden_test`, `energy_calculator_sheet_test`, `sync_screen_golden_test`, `exercise_context_golden_test`, `training_statistics_golden_test`, `training_repeat_golden_test`, `training_schedule_golden_test`, `training_analysis_golden_test`), Tag-Variante keine.
- [x] 2.2 In jeder betroffenen Datei `_goldenNow` (mittags am Erzeugungstag der Referenz-PNGs) anlegen, wo die Datei noch keinen festen Mittagszeitpunkt für Uhr-Parameter hat (sonst diesen verwenden, z. B. `_now` in `cardio_progress_golden_test.dart` und `energy_calculator_sheet_test.dart`), und jeden Golden-`testWidgets`-Körper in `withClock(Clock.fixed(_goldenNow), …)` ausführen; Testdaten mit `DateTime.now()` von `_goldenNow` ableiten. Prüfung: `flutter test --tags golden <datei>` auf ARM ohne Laufzeit-, Finder- oder Layoutfehler (nur erwartete Bildabweichungen).
- [x] 2.3 Gegenprobe erneut mit beiden Varianten auf dem Stand mit festen Uhren. Prüfung: beide `goldens.yml`-Läufe melden „Keine neuen oder geänderten Goldens“; die Referenz-PNGs sind unverändert (`git diff --stat origin/main -- '*.png'` leer).

## 3. Regel

- [x] 3.1 In `.agents/instructions/mobile.instructions.md` unter der Regel „Golden-Tests rendern nie mit der echten Uhr“ den `withClock`-Weg im `testWidgets`-Körper, den Hinweis auf die Wirkungslosigkeit in `flutter_test_config.dart` bzw. um die Deklarationen und die Ableitung von Testdaten aus `_goldenNow` ergänzen. Prüfung: `git grep -n "withClock" -- .agents/instructions/mobile.instructions.md` zeigt den Unterpunkt direkt unter der Golden-Uhr-Regel.

## 4. Abgleich

- [x] 4.1 `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_dart_cognitive_complexity.py` und `flutter test --exclude-tags golden test/ui test/mobile_shell_test.dart test/data/services/mobile_auth_controller_test.dart` grün; `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; CI-Job „Mobile / Flutter tests“ prüft die Goldens am PR-Head.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
