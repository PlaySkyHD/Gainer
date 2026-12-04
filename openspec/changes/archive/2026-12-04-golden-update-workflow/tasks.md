## 1. Comparator

- [x] 1.1 `apps/mobile/test/changed_only_golden_comparator.dart` mit `ChangedOnlyGoldenComparator` (Update nur bei fehlender oder abweichender Referenz, optionale Toleranz) und `apps/mobile/test/flutter_test_config.dart`; Prüfung: `flutter test test/changed_only_golden_comparator_test.dart` grün (fehlend → geschrieben, byte-gleich → mtime gleich, pixelgleich mit `tEXt`-Chunk → unverändert, abweichend → überschrieben, Toleranz innerhalb → unverändert, darüber → geschrieben)
- [x] 1.2 `_TolerantComparator` in `test/ui/training/muscle_map_golden_test.dart` erbt von `ChangedOnlyGoldenComparator` mit `maxDiffPercent: 0.01`; Prüfung: `flutter test test/ui/training/muscle_map_golden_test.dart --exclude-tags golden`, `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons` grün; volle Golden-Suite in `sonar-app.yml` am PR grün

## 2. Staging-Skript

- [x] 2.1 `scripts/stage_changed_goldens.py` und `tests/skills/test_stage_changed_goldens.py` (temporäres Git-Repository: neu/geändert kopiert, unverändert/gelöscht/ignoriert/Nicht-Golden weggelassen, leeres Ziel mit Exit 0); `.coveragerc-skills` ergänzen; Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün

## 3. Workflow

- [x] 3.1 `.github/workflows/goldens.yml` und `tests/skills/test_goldens_workflow.py` (nur `workflow_dispatch` ohne Inputs, `contents: read`, kein `secrets.`, alle `uses:` mit 40-stelliger SHA, Upload mit genau einem Pfad und Name `goldens`); Prüfung: Unittest grün, `python3 -m unittest tests/skills/test_sonar_backend_paths.py` grün

## 4. Dokumentation

- [x] 4.1 Abholweg gleichlautend in `.agents/instructions/mobile.instructions.md`, `apps/mobile/README.md` und `apps/mobile/dart_test.yaml`; Prüfung: `git grep -n -- --update-goldens -- . ':!openspec/changes/archive'` zeigt keine widersprechende Stelle
