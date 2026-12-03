## 1. Regeln

- [x] 1.1 `apps/mobile/dart_test.yaml`: Beschreibung des Tags `golden` auf Referenzplattform x86-64-Linux und `--exclude-tags golden` für andere Plattformen ändern.
- [x] 1.2 `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: gleichlautende Regel nach „Lokal nur die betroffenen Ordner testen …“ ergänzen.
- [x] 1.3 `apps/mobile/README.md`, Abschnitt „Golden tests“, an dieselbe Aussage angleichen; in allen drei Stellen `--update-goldens` nur auf x86-64-Linux.

## 2. Prüfung

- [x] 2.1 Auf aarch64-Linux `flutter test --reporter failures-only --exclude-tags golden test/ui/nutrition` grün; der Lauf mit Goldens zeigt die Abweichung (Beleg für die Regel).
- [x] 2.2 `python3 scripts/check_skill_layers.py` grün; Change archivieren, `openspec validate --specs --strict` grün.
