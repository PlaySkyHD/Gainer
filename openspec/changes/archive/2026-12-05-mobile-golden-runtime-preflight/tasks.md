# Tasks

## 1. Regeltexte

- [x] 1.1 Lazy-Listenabsatz in `.agents/instructions/mobile.instructions.md` ersetzen; #640-Absatz unverändert lassen. Prüfung: Textreview gegen `access_screens_golden_test.dart` (ungebaute Zeile) und `more_screen_privacy_policy_test.dart` (gebaut, unter Overlay).
- [x] 1.2 Smoke-Lauf im Golden-Absatz der Instructions, in `apps/mobile/README.md` („Golden tests“) und in der Tag-Beschreibung von `apps/mobile/dart_test.yaml` konsistent ergänzen. Prüfung: Textreview der Fälle reine Bildabweichung, Laufzeitfehler, fehlende neue Referenz; `dart_test.yaml` bleibt gültiges YAML (`python3 -c "import yaml…"`).

## 2. Prüfung

- [x] 2.1 `python3 -m unittest discover -s tests/skills -p test_goldens_workflow.py` und `python3 scripts/check_skill_layers.py` grün.
- [x] 2.2 `openspec validate mobile-golden-runtime-preflight --strict` grün; nach Archivierung `openspec validate --specs --strict` grün.
