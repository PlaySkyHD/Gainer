# Aufgaben

## 1. Zentraler Heartbeat-Vertrag

- [x] 1.1 Den zentralen Abschnitt und den kurzen Verweis nach dem Delivery-Modusabsatz anpassen; Einzel-Trigger, Wiederverwendung, Batch-Kind, aktiven Watch, belegten Stillstand, Pause und fehlenden Scheduler anhand der Spec-Szenarien manuell prüfen sowie geänderte Links und Hostneutralität prüfen.
- [x] 1.2 Im zentralen Abschnitt autorisierten Folgeschritt, dauerhaften Übergabestatus und Aufräumen präzisieren; Szenarien ohne Auftrag, nach Delivery, bei wiederholtem Tick, unklarem Launch und endgültiger Blockade einschließlich unveränderter Release-Zustimmung manuell abgleichen.

## 2. Zusammenhängende Prüfung

- [x] 2.1 Den vollständigen Dokumentationsdiff gegen Design und Spec prüfen; `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `tools/openspec/node_modules/.bin/openspec validate single-delivery-heartbeat --strict` erfolgreich ausführen. Keine produktiven Scheduler- oder Release-Aktionen zum Test starten.

## Workflow-Fortsetzung

- Umsetzung committen, den einen Change samt Hauptspec-Sync archivieren, `tools/openspec/node_modules/.bin/openspec validate --specs --strict` ausführen und Archivierung separat committen.
- Vollständigen Diff unabhängig durch Claude prüfen lassen und anschließend PR-CI, Issue-Link und Sonar-Betroffenheit am aktuellen Head belegen.
